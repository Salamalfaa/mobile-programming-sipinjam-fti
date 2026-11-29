<?php

namespace Tests\Feature;

use Firebase\JWT\JWT;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class AuditBusinessActivityTest extends TestCase
{
    private const JWT_SECRET = 'test-supabase-jwt-secret-for-testing';

    private const ADMIN_ID = '123e4567-e89b-12d3-a456-426614174000';

    private const STUDENT_ID = '123e4567-e89b-12d3-a456-426614174001';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.api_activity_audit.enabled' => true,
            'services.supabase.url' => 'https://project.supabase.co',
            'services.supabase.jwt_secret' => self::JWT_SECRET,
            'services.supabase.jwks_url' => '',
        ]);

        Schema::create('profiles', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name');
            $table->string('email')->nullable();
            $table->string('role');
            $table->boolean('is_active')->default(true);
            $table->timestamp('last_seen_at')->nullable();
            $table->timestamp('updated_at')->nullable();
        });

        Schema::create('student_profile_options', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('kind');
            $table->string('value');
            $table->boolean('is_active');
            $table->timestamp('created_at')->nullable();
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

        $this->insertProfile(self::ADMIN_ID, 'admin');
        $this->insertProfile(self::STUDENT_ID, 'mhs');
    }

    public function test_admin_business_mutation_is_audited_without_request_payload(): void
    {
        $this->withToken($this->supabaseToken(self::ADMIN_ID))
            ->postJson('/api/v1/profile-options', [
                'kind' => 'prodi',
                'value' => 'Informatika',
            ])
            ->assertCreated();

        $this->assertDatabaseHas('audit_logs', [
            'actor_id' => self::ADMIN_ID,
            'actor_role' => 'admin',
            'method' => 'POST',
            'route' => 'api/v1/profile-options',
            'outcome' => 'success',
            'status_code' => 201,
        ]);
        $this->assertDatabaseCount('audit_logs', 1);
    }

    public function test_rejected_business_mutation_is_audited_with_failure_status(): void
    {
        $this->withToken($this->supabaseToken(self::STUDENT_ID))
            ->postJson('/api/v1/profile-options', [
                'kind' => 'prodi',
                'value' => 'Informatika',
            ])
            ->assertForbidden();

        $this->assertDatabaseHas('audit_logs', [
            'actor_id' => self::STUDENT_ID,
            'actor_role' => 'mhs',
            'method' => 'POST',
            'route' => 'api/v1/profile-options',
            'outcome' => 'failure',
            'status_code' => 403,
        ]);
    }

    public function test_presence_polling_is_not_audited(): void
    {
        $this->withToken($this->supabaseToken(self::STUDENT_ID))
            ->postJson('/api/v1/presence')
            ->assertOk();

        $this->assertDatabaseCount('audit_logs', 0);
    }

    public function test_audit_log_endpoint_is_admin_only_and_paginates_results(): void
    {
        $this->withToken($this->supabaseToken(self::ADMIN_ID))
            ->postJson('/api/v1/profile-options', [
                'kind' => 'prodi',
                'value' => 'Informatika',
            ])
            ->assertCreated();

        $this->withToken($this->supabaseToken(self::STUDENT_ID))
            ->getJson('/api/v1/audit-logs')
            ->assertForbidden();

        $this->withToken($this->supabaseToken(self::ADMIN_ID))
            ->getJson('/api/v1/audit-logs?per_page=1')
            ->assertOk()
            ->assertJsonPath('meta.per_page', 1)
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.actor_id', self::ADMIN_ID)
            ->assertJsonPath('data.0.route', 'api/v1/profile-options');
    }

    private function insertProfile(string $id, string $role): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => $id,
            'name' => 'Test User',
            'email' => 'test@example.com',
            'role' => $role,
            'is_active' => true,
        ]);
    }

    private function supabaseToken(string $userId): string
    {
        $now = time();

        return JWT::encode([
            'iss' => 'https://project.supabase.co/auth/v1',
            'aud' => 'authenticated',
            'role' => 'authenticated',
            'sub' => $userId,
            'iat' => $now,
            'exp' => $now + 3600,
        ], self::JWT_SECRET, 'HS256');
    }
}
