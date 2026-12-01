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

    public function test_student_cannot_write_lecturer_identifiers_to_their_profile(): void
    {
        Schema::create('audit_logs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('actor_id');
            $table->string('actor_role');
            $table->string('method');
            $table->string('route');
            $table->uuid('resource_id')->nullable();
            $table->string('outcome');
            $table->unsignedSmallInteger('status_code');
            $table->timestampTz('created_at');
        });
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Test Student',
            'role' => 'mhs',
            'is_active' => true,
        ]);

        $this->withToken($this->supabaseToken())
            ->putJson('/api/v1/profiles/'.self::USER_ID, [
                'nidn' => '01234567',
                'nip' => '198001012010011001',
            ])
            ->assertForbidden()
            ->assertJson(['message' => 'NIDN dan NIP hanya dapat diubah pada profil Dosen.']);
    }

    public function test_lecturer_can_request_a_loan_without_student_documents(): void
    {
        Schema::table('profiles', function (Blueprint $table): void {
            $table->string('alamat')->default('');
            $table->string('photo_path')->default('');
            $table->string('nidn')->default('');
            $table->string('nip')->default('');
            $table->string('nim')->default('');
            $table->string('prodi')->default('');
            $table->string('angkatan')->default('');
            $table->string('kelas')->default('');
            $table->string('ktm_path')->default('');
        });
        Schema::create('inventory_items', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name');
            $table->string('code');
            $table->unsignedInteger('available');
            $table->boolean('active');
            $table->string('return_note')->default('');
            $table->unsignedInteger('duration_minutes')->default(60);
            $table->timestamp('updated_at')->nullable();
        });
        Schema::create('inventory_qr_tokens', function (Blueprint $table): void {
            $table->uuid('item_id');
            $table->uuid('token');
        });
        Schema::create('loans', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('user_id');
            $table->uuid('item_id');
            $table->string('item_name');
            $table->string('item_code');
            $table->string('borrower_name');
            $table->string('borrower_role');
            $table->string('nim')->default('');
            $table->string('prodi')->default('');
            $table->string('nidn')->default('');
            $table->string('nip')->default('');
            $table->date('requested_use_date');
            $table->date('requested_return_date');
            $table->string('status');
            $table->timestamp('started_at')->nullable();
            $table->timestamp('due_at')->nullable();
            $table->timestamp('returned_at')->nullable();
            $table->uuid('returned_by')->nullable();
            $table->string('note')->default('');
            $table->timestamp('created_at');
        });
        Schema::create('audit_logs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('actor_id');
            $table->string('actor_role');
            $table->string('method');
            $table->string('route');
            $table->uuid('resource_id')->nullable();
            $table->string('outcome');
            $table->unsignedSmallInteger('status_code');
            $table->timestampTz('created_at');
        });

        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Dosen FTI',
            'role' => 'dosen',
            'is_active' => true,
            'alamat' => 'Jombang',
            'photo_path' => 'lecturer/photo.jpg',
            'nidn' => '01234567',
            'nip' => '198001012010011001',
        ]);
        Schema::getConnection()->table('inventory_items')->insert([
            'id' => '123e4567-e89b-12d3-a456-426614174001',
            'name' => 'Kamera',
            'code' => 'CAM-01',
            'available' => 1,
            'active' => true,
            'return_note' => '',
            'duration_minutes' => 60,
        ]);
        Schema::getConnection()->table('inventory_qr_tokens')->insert([
            'item_id' => '123e4567-e89b-12d3-a456-426614174001',
            'token' => '123e4567-e89b-12d3-a456-426614174002',
        ]);

        $this->withToken($this->supabaseToken())
            ->postJson('/api/v1/loans', [
                'item_id' => '123e4567-e89b-12d3-a456-426614174001',
                'qr_token' => '123e4567-e89b-12d3-a456-426614174002',
                'use_date' => now()->addDay()->toDateString(),
                'return_date' => now()->addDay()->toDateString(),
            ])
            ->assertCreated();

        $this->assertDatabaseHas('loans', [
            'user_id' => self::USER_ID,
            'borrower_role' => 'dosen',
            'borrower_name' => 'Dosen FTI',
            'nidn' => '01234567',
        ]);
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
