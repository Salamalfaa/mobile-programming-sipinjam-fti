<?php

namespace Tests\Feature;

// use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ExampleTest extends TestCase
{
    /**
     * A basic test example.
     */
    public function test_the_application_returns_a_successful_response(): void
    {
        $response = $this->get('/');

        $response->assertStatus(200);
    }

    public function test_api_health_check_confirms_database_connectivity(): void
    {
        $this->getJson('/api/health')
            ->assertOk()
            ->assertJson(['status' => 'ok']);
    }

    public function test_production_health_check_requires_postgresql(): void
    {
        config([
            'app.env' => 'production',
            'database.default' => 'sqlite',
        ]);

        $this->getJson('/api/health')
            ->assertServiceUnavailable()
            ->assertJson([
                'status' => 'error',
                'message' => 'PostgreSQL database connection is required.',
            ]);
    }

    public function test_local_health_check_rejects_sqlite_database(): void
    {
        config([
            'app.env' => 'local',
            'database.default' => 'sqlite',
        ]);

        $this->getJson('/api/health')
            ->assertServiceUnavailable()
            ->assertJson([
                'status' => 'error',
                'message' => 'PostgreSQL database connection is required.',
            ]);
    }
}
