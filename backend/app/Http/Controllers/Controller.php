<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

abstract class Controller
{
    protected function currentProfile(Request $request): object
    {
        return $request->attributes->get('api_profile');
    }

    protected function requireAdmin(Request $request): object
    {
        $profile = $this->currentProfile($request);
        abort_unless($profile->role === 'admin', 403, 'Fitur ini hanya untuk administrator.');

        return $profile;
    }

    protected function envelope(mixed $data, int $status = 200): JsonResponse
    {
        return response()->json(['data' => $data], $status);
    }

    protected function profileData(object $profile): array
    {
        $data = (array) $profile;
        if (is_string($data['display_preferences'] ?? null)) {
            $preferences = json_decode($data['display_preferences'], true);
            $data['display_preferences'] = is_array($preferences) ? $preferences : [];
        }

        return $data;
    }
}
