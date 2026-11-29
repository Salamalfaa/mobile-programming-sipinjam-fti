<?php

namespace Tests\Feature;

use Firebase\JWT\JWT;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class SupabaseTokenAuthenticationTest extends TestCase
{
    private const JWT_SECRET = 'test-supabase-jwt-secret-for-testing';

    private const USER_ID = '123e4567-e89b-12d3-a456-426614174000';

    private const ES256_TEST_PRIVATE_KEY = <<<'PEM'
-----BEGIN EC PRIVATE KEY-----
MHcCAQEEIJ5hX6kjvVAsFdHKHC9a6c5TICsxOGY23Tm4PxBlur2WoAoGCCqGSM49
AwEHoUQDQgAEEIAHcD95Q7VexpdfbH0nj5+bDNXVYThtYThfra3QUDiABU5UcG0T
cZZHt1gKbPJ6y/IiU2cczhoIvMgidp7zTA==
-----END EC PRIVATE KEY-----
PEM;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.supabase.url' => 'https://project.supabase.co',
            'services.supabase.jwt_secret' => self::JWT_SECRET,
            'services.supabase.jwks_url' => '',
        ]);

        Schema::create('profiles', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name');
            $table->string('role');
            $table->boolean('is_active')->default(true);
        });
    }

    public function test_api_requires_a_supabase_bearer_token(): void
    {
        $this->getJson('/api/v1/me')
            ->assertUnauthorized()
            ->assertJson(['message' => 'Token autentikasi diperlukan.']);
    }

    public function test_valid_supabase_token_loads_profile_from_database(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Test Student',
            'role' => 'mhs',
            'is_active' => true,
        ]);

        $this->withToken($this->supabaseToken())
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('data.id', self::USER_ID)
            ->assertJsonPath('data.name', 'Test Student')
            ->assertJsonPath('data.role', 'mhs');
    }

    public function test_supabase_token_tolerates_small_clock_skew(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Test Student',
            'role' => 'mhs',
            'is_active' => true,
        ]);

        $this->withToken($this->supabaseToken(30))
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('data.id', self::USER_ID);
    }

    public function test_valid_token_cannot_access_api_for_inactive_profile(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Inactive Student',
            'role' => 'mhs',
            'is_active' => false,
        ]);

        $this->withToken($this->supabaseToken())
            ->getJson('/api/v1/me')
            ->assertForbidden()
            ->assertJson(['message' => 'Akun tidak ditemukan atau sedang dinonaktifkan.']);
    }

    public function test_valid_es256_token_is_verified_with_the_project_jwks(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Test Student',
            'role' => 'mhs',
            'is_active' => true,
        ]);

        $privateKey = openssl_pkey_get_private(self::ES256_TEST_PRIVATE_KEY);
        $this->assertNotFalse($privateKey);
        $coordinates = openssl_pkey_get_details($privateKey)['ec'];
        $encodeCoordinate = static fn (string $coordinate): string => rtrim(
            strtr(base64_encode($coordinate), '+/', '-_'),
            '=',
        );

        $jwksUrl = 'https://jwks-test-project.supabase.co/auth/v1/.well-known/jwks.json';
        config([
            'services.supabase.url' => 'https://jwks-test-project.supabase.co',
            'services.supabase.jwks_url' => $jwksUrl,
            'services.supabase.jwt_secret' => '',
        ]);
        Http::fake([
            $jwksUrl => Http::response([
                'keys' => [[
                    'kty' => 'EC',
                    'crv' => 'P-256',
                    'alg' => 'ES256',
                    'use' => 'sig',
                    'kid' => 'test-es256-key',
                    'x' => $encodeCoordinate($coordinates['x']),
                    'y' => $encodeCoordinate($coordinates['y']),
                ]],
            ]),
        ]);

        $now = time();
        $token = JWT::encode([
            'iss' => 'https://jwks-test-project.supabase.co/auth/v1',
            'aud' => 'authenticated',
            'role' => 'authenticated',
            'sub' => self::USER_ID,
            'iat' => $now,
            'exp' => $now + 3600,
        ], self::ES256_TEST_PRIVATE_KEY, 'ES256', 'test-es256-key');

        $this->withToken($token)
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('data.id', self::USER_ID);
    }

    private function supabaseToken(int $issuedAtOffset = 0): string
    {
        $now = time();

        return JWT::encode([
            'iss' => 'https://project.supabase.co/auth/v1',
            'aud' => 'authenticated',
            'role' => 'authenticated',
            'sub' => self::USER_ID,
            'iat' => $now + $issuedAtOffset,
            'exp' => $now + 3600,
        ], self::JWT_SECRET, 'HS256');
    }
}
