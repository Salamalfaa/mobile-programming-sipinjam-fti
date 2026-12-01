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
use Illuminate\Support\Facades\Log;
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
            JWT::$leeway = (int) config('services.supabase.jwt_leeway', 60);
            $claims = (array) JWT::decode($token, $this->verificationKeys($token));
        } catch (Throwable $exception) {
            Log::warning('Supabase access-token verification failed.', [
                'exception' => $exception::class,
            ]);

            $response = ['message' => 'Sesi tidak valid atau sudah kedaluwarsa. Silakan masuk kembali.'];
            if (app()->isLocal()) {
                $response['reason'] = $exception::class;
            }

            return response()->json($response, 401);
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
        if ($profile === null) {
            return response()->json(['message' => 'Akun tidak ditemukan atau sedang dinonaktifkan.'], 403);
        }
        if (! ($profile->is_active ?? true) && ! $request->routeIs('profiles.active-status')) {
            return response()->json(['message' => 'Akun tidak ditemukan atau sedang dinonaktifkan.'], 403);
        }

        $request->attributes->set('api_profile', $profile);
        $request->attributes->set('api_claims', $claims);

        return $next($request);
    }

    private function verificationKeys(string $token): mixed
    {
        $algorithm = $this->tokenAlgorithm($token);
        $secret = (string) config('services.supabase.jwt_secret');
        if ($algorithm === 'HS256') {
            if ($secret === '') {
                throw new \UnexpectedValueException('SUPABASE_JWT_SECRET is required for HS256 tokens.');
            }

            return new Key($secret, $algorithm);
        }

        $jwksUrl = (string) config('services.supabase.jwks_url');
        if ($jwksUrl === '') {
            $jwksUrl = rtrim((string) config('services.supabase.url'), '/').'/auth/v1/.well-known/jwks.json';
        }

        $cacheKey = 'supabase.jwt.jwks.'.hash('sha256', $jwksUrl);
        $keySet = Cache::store('file')->remember($cacheKey, 3600, function () use ($jwksUrl): array {
            $response = Http::acceptJson()->connectTimeout(3)->timeout(8)->get($jwksUrl)->throw()->json();
            if (! is_array($response) || ! is_array($response['keys'] ?? null)) {
                throw new \UnexpectedValueException('Supabase JWKS response is invalid.');
            }

            return $response;
        });

        return JWK::parseKeySet($keySet);
    }

    private function tokenAlgorithm(string $token): ?string
    {
        $segments = explode('.', $token);
        if (count($segments) !== 3) {
            return null;
        }

        $header = json_decode(
            JWT::urlsafeB64Decode($segments[0]),
            false,
            512,
            JSON_THROW_ON_ERROR,
        );

        return is_object($header) && is_string($header->alg ?? null)
            ? $header->alg
            : null;
    }
}
