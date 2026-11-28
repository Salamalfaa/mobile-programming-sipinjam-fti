<?php

namespace App\Http\Middleware;

use Closure;
use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

class AuthenticateSupabaseToken
{
    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->bearerToken();

        if (! is_string($token) || $token === '') {
            return response()->json(['message' => 'Token autentikasi diperlukan.'], 401);
        }

        try {
            $claims = (array) JWT::decode($token, $this->verificationKeys());
        } catch (Throwable) {
            return response()->json(['message' => 'Sesi tidak valid atau sudah kedaluwarsa. Silakan masuk kembali.'], 401);
        }

        $expectedIssuer = rtrim((string) config('services.supabase.url'), '/').'/auth/v1';
        $audiences = (array) ($claims['aud'] ?? []);
        if (($claims['iss'] ?? null) !== $expectedIssuer
            || ! in_array('authenticated', $audiences, true)
            || ($claims['role'] ?? null) !== 'authenticated'
            || ! is_string($claims['sub'] ?? null)) {
            return response()->json(['message' => 'Token autentikasi tidak valid.'], 401);
        }

        $profile = DB::table('profiles')->where('id', $claims['sub'])->first();
        if ($profile === null || ! ($profile->is_active ?? true)) {
            return response()->json(['message' => 'Akun tidak ditemukan atau sedang dinonaktifkan.'], 403);
        }

        $request->attributes->set('api_profile', $profile);
        $request->attributes->set('api_claims', $claims);

        return $next($request);
    }

    private function verificationKeys(): mixed
    {
        $secret = (string) config('services.supabase.jwt_secret');
        if ($secret !== '') {
            return new Key($secret, 'HS256');
        }

        $jwksUrl = (string) config('services.supabase.jwks_url');
        if ($jwksUrl === '') {
            $jwksUrl = rtrim((string) config('services.supabase.url'), '/').'/auth/v1/.well-known/jwks.json';
        }

        $keySet = Cache::store('file')->remember('supabase.jwt.jwks', 3600, function () use ($jwksUrl): array {
            $response = Http::acceptJson()->connectTimeout(3)->timeout(8)->get($jwksUrl)->throw()->json();
            if (! is_array($response) || ! is_array($response['keys'] ?? null)) {
                throw new \UnexpectedValueException('Supabase JWKS response is invalid.');
            }

            return $response;
        });

        return JWK::parseKeySet($keySet);
    }
}
