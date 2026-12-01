<?php

namespace Tests\Feature;

use Firebase\JWT\JWT;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class ApiDocumentationTest extends TestCase
{
    private const JWT_SECRET = 'test-supabase-jwt-secret-for-testing';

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
            $table->string('email');
            $table->string('role');
            $table->boolean('is_active')->default(true);
        });
    }

    public function test_swagger_page_starts_with_an_admin_login_form(): void
    {
        $this->get('/api/docs')
            ->assertOk()
            ->assertSee('admin-login-form')
            ->assertSee('Masuk dengan akun administrator')
            ->assertSee('swagger-ui')
            ->assertSee('hidden');
    }

    public function test_openapi_specification_requires_a_bearer_token(): void
    {
        $this->getJson('/api/openapi.json')
            ->assertUnauthorized()
            ->assertJson(['message' => 'Token autentikasi diperlukan.']);
    }

    public function test_student_cannot_read_the_openapi_specification(): void
    {
        $this->insertProfile('mhs');

        $this->withToken($this->supabaseToken())
            ->getJson('/api/openapi.json')
            ->assertForbidden()
            ->assertJson(['message' => 'Dokumentasi API hanya tersedia untuk administrator.']);
    }

    public function test_admin_can_read_the_complete_openapi_specification(): void
    {
        $this->insertProfile('admin');

        $response = $this->withToken($this->supabaseToken())
            ->getJson('/api/openapi.json')
            ->assertOk();
        $specification = $response->json();

        $this->assertSame('SiPinjamFTI REST API', $specification['info']['title']);
        $this->assertArrayHasKey('/v1/me', $specification['paths']);
        $this->assertArrayHasKey('/v1/audit-logs', $specification['paths']);
        $this->assertArrayHasKey('/v1/inventory', $specification['paths']);
        $this->assertArrayHasKey('/v1/loans', $specification['paths']);
        $this->assertArrayHasKey('/v1/profiles/{uid}/lecturer-identifiers', $specification['paths']);
        $lecturerIdentifiers = $specification['components']['schemas']['LecturerIdentifiers'];
        $this->assertSame(['nidn', 'nip'], $lecturerIdentifiers['required']);
        $this->assertSame(
            '#/components/requestBodies/LecturerIdentifiers',
            $specification['paths']['/v1/profiles/{uid}/lecturer-identifiers']['put']['requestBody']['$ref'],
        );
        $inventoryInput = $specification['components']['schemas']['InventoryInput'];
        $this->assertContains('condition_status', $inventoryInput['required']);
        $this->assertSame(
            ['baik', 'perlu_diperiksa', 'perlu_perbaikan'],
            $inventoryInput['properties']['condition_status']['enum'],
        );
        $loanInput = $specification['components']['schemas']['LoanRequest'];
        $this->assertContains('use_date', $loanInput['required']);
        $this->assertContains('return_date', $loanInput['required']);
        $this->assertSame('date', $loanInput['properties']['use_date']['format']);
        $this->assertSame('date', $loanInput['properties']['return_date']['format']);
        $returnInspection = $specification['components']['schemas']['LoanReturnInspection'];
        $this->assertContains('condition_status', $returnInspection['required']);
        $this->assertSame(
            ['baik', 'perlu_diperiksa', 'perlu_perbaikan'],
            $returnInspection['properties']['condition_status']['enum'],
        );
        $this->assertSame(
            '#/components/requestBodies/LoanReturnInspection',
            $specification['paths']['/v1/loans/{id}/returned']['patch']['requestBody']['$ref'],
        );
        $this->assertSame(
            1000,
            $returnInspection['properties']['inspection_note']['maxLength'],
        );
        $accountActive = $specification['components']['schemas']['AccountActive'];
        $this->assertContains('active', $accountActive['required']);
        $this->assertSame(
            500,
            $accountActive['properties']['reason']['maxLength'],
        );
        $this->assertSame(
            '#/components/requestBodies/LoanReturnInspection',
            $specification['paths']['/v1/loans/{id}/returned']['patch']['requestBody']['$ref'],
        );

        $documentedOperations = collect($specification['paths'])
            ->sum(fn (array $path): int => count(array_intersect_key(
                $path,
                array_flip(['get', 'post', 'put', 'patch', 'delete']),
            )));
        $this->assertSame(32, $documentedOperations);

        foreach (app('router')->getRoutes() as $route) {
            $uri = $route->uri();
            if (! str_starts_with($uri, 'api/')
                || in_array($uri, ['api/docs', 'api/openapi.json'], true)) {
                continue;
            }

            $path = '/'.substr($uri, strlen('api/'));
            foreach ($route->methods() as $method) {
                $method = strtolower($method);
                if (! in_array($method, ['get', 'post', 'put', 'patch', 'delete'], true)) {
                    continue;
                }

                $this->assertArrayHasKey($path, $specification['paths']);
                $this->assertArrayHasKey($method, $specification['paths'][$path]);
            }
        }
    }

    private function insertProfile(string $role): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => '123e4567-e89b-12d3-a456-426614174000',
            'name' => 'Test User',
            'email' => 'test@example.com',
            'role' => $role,
            'is_active' => true,
        ]);
    }

    private function supabaseToken(): string
    {
        $now = time();

        return JWT::encode([
            'iss' => 'https://project.supabase.co/auth/v1',
            'aud' => 'authenticated',
            'role' => 'authenticated',
            'sub' => '123e4567-e89b-12d3-a456-426614174000',
            'iat' => $now,
            'exp' => $now + 3600,
        ], self::JWT_SECRET, 'HS256');
    }
}
