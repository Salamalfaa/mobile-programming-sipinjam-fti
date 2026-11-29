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
            ->assertSee('REST API');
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

    private function supabaseToken(): string
    {
        $now = time();

        return JWT::encode([
            'iss' => 'https://project.supabase.co/auth/v1',
            'aud' => 'authenticated',
            'role' => 'authenticated',
            'sub' => self::USER_ID,
            'iat' => $now,
            'exp' => $now + 3600,
        ], self::JWT_SECRET, 'HS256');
    }
}
