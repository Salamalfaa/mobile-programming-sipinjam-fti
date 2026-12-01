<?php

namespace Tests\Feature;

use Firebase\JWT\JWT;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class AdminPanelTest extends TestCase
{
    private const JWT_SECRET = 'test-supabase-jwt-secret-for-testing';

    private const USER_ID = '123e4567-e89b-12d3-a456-426614174000';

    private const STUDENT_ID = '123e4567-e89b-12d3-a456-426614174001';

    private const LECTURER_ID = '123e4567-e89b-12d3-a456-426614174002';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.supabase.url' => 'https://project.supabase.co',
            'services.supabase.jwt_secret' => self::JWT_SECRET,
            'services.supabase.jwks_url' => '',
            'services.api_activity_audit.enabled' => false,
        ]);

        Schema::create('profiles', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name');
            $table->string('email');
            $table->string('role');
            $table->boolean('is_active')->default(true);
            $table->string('deactivation_reason', 500)->default('');
            $table->boolean('activation_notice_pending')->default(false);
            $table->timestamp('updated_at')->nullable();
        });

        Schema::create('loans', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('user_id');
            $table->string('status');
        });
    }

    public function test_admin_panel_only_serves_the_login_shell_before_authentication(): void
    {
        $this->get('/admin')
            ->assertOk()
            ->assertSee('Portal Administrator')
            ->assertSee('login-form')
            ->assertSee('Kelola Barang')
            ->assertSee('Pinjaman')
            ->assertSee('Akun')
            ->assertSee('Profil')
            ->assertSee('REST API')
            ->assertSee('account-reason-dialog')
            ->assertSee('href="/css/admin-panel.css"', false)
            ->assertSee('src="/js/admin-panel.js"', false);
    }

    public function test_student_cannot_use_admin_profile_listing_api(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            'id' => self::USER_ID,
            'name' => 'Test Student',
            'email' => 'student@example.com',
            'role' => 'mhs',
            'is_active' => true,
        ]);

        $this->withToken($this->supabaseToken())
            ->getJson('/api/v1/profiles')
            ->assertForbidden()
            ->assertJson(['message' => 'Fitur ini hanya untuk administrator.']);
    }

    public function test_admin_can_monitor_profiles_for_all_roles(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            [
                'id' => self::USER_ID,
                'name' => 'Test Admin',
                'email' => 'admin@example.com',
                'role' => 'admin',
                'is_active' => true,
            ],
            [
                'id' => self::STUDENT_ID,
                'name' => 'Test Student',
                'email' => 'student@example.com',
                'role' => 'mhs',
                'is_active' => true,
            ],
            [
                'id' => self::LECTURER_ID,
                'name' => 'Test Lecturer',
                'email' => 'lecturer@example.com',
                'role' => 'dosen',
                'is_active' => true,
            ],
        ]);

        $this->withToken($this->supabaseToken())
            ->getJson('/api/v1/profiles')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonFragment(['role' => 'admin'])
            ->assertJsonFragment(['role' => 'mhs'])
            ->assertJsonFragment(['role' => 'dosen']);
    }

    public function test_deactivation_reason_is_visible_and_cleared_on_reactivation(): void
    {
        Schema::getConnection()->table('profiles')->insert([
            [
                'id' => self::USER_ID,
                'name' => 'Test Admin',
                'email' => 'admin@example.com',
                'role' => 'admin',
                'is_active' => true,
            ],
            [
                'id' => self::STUDENT_ID,
                'name' => 'Test Student',
                'email' => 'student@example.com',
                'role' => 'mhs',
                'is_active' => true,
            ],
        ]);

        $reason = 'Akun perlu diverifikasi oleh bagian akademik.';
        $this->withToken($this->supabaseToken())
            ->putJson('/api/v1/accounts/'.self::STUDENT_ID.'/active', [
                'active' => false,
                'reason' => ' ',
            ])
            ->assertUnprocessable();

        $this->withToken($this->supabaseToken())
            ->putJson('/api/v1/accounts/'.self::STUDENT_ID.'/active', [
                'active' => false,
                'reason' => $reason,
            ])
            ->assertOk();

        $this->withToken($this->supabaseToken(self::STUDENT_ID))
            ->getJson('/api/v1/profiles/'.self::STUDENT_ID.'/active')
            ->assertOk()
            ->assertJsonPath('data.active', false)
            ->assertJsonPath('data.deactivation_reason', $reason);

        $this->withToken($this->supabaseToken())
            ->putJson('/api/v1/accounts/'.self::STUDENT_ID.'/active', [
                'active' => true,
                'reason' => '',
            ])
            ->assertOk();

        $this->assertDatabaseHas('profiles', [
            'id' => self::STUDENT_ID,
            'is_active' => true,
            'deactivation_reason' => '',
            'activation_notice_pending' => true,
        ]);

        $this->withToken($this->supabaseToken(self::STUDENT_ID))
            ->getJson('/api/v1/profiles/'.self::STUDENT_ID.'/active')
            ->assertOk()
            ->assertJsonPath('data.active', true)
            ->assertJsonPath('data.deactivation_reason', '');
    }

    private function supabaseToken(string $userId = self::USER_ID): string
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
