<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Carbon\CarbonImmutable;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class ProfileController extends Controller
{
    public function me(Request $request): JsonResponse
    {
        return $this->envelope($this->profileData($this->currentProfile($request)));
    }

    public function profiles(Request $request): JsonResponse
    {
        $this->requireAdmin($request);

        return $this->envelope(DB::table('profiles')->orderBy('name')->get()->map(fn ($row) => (array) $row));
    }

    public function profile(Request $request, string $uid): JsonResponse
    {
        $actor = $this->currentProfile($request);
        abort_unless($actor->id === $uid || $actor->role === 'admin', 403, 'Profil tersebut tidak dapat diakses.');
        $profile = DB::table('profiles')->where('id', $uid)->first();
        abort_if($profile === null, 404, 'Profil akun tidak ditemukan.');

        return $this->envelope($this->profileData($profile));
    }

    public function updateProfile(Request $request, string $uid): JsonResponse
    {
        $actor = $this->currentProfile($request);
        abort_unless($actor->id === $uid, 403, 'Profil hanya dapat diubah oleh pemilik akun.');
        $fields = $request->validate([
            'name' => ['sometimes', 'string', 'max:150'],
            'nim' => ['sometimes', 'string', 'max:40'],
            'nidn' => ['sometimes', 'string', 'max:40'],
            'nip' => ['sometimes', 'string', 'max:40'],
            'prodi' => ['sometimes', 'string', 'max:100'],
            'angkatan' => ['sometimes', 'string', 'max:40'],
            'kelas' => ['sometimes', 'string', 'max:40'],
            'alamat' => ['sometimes', 'string', 'max:500'],
            'photo_path' => ['sometimes', 'string', 'max:2048'],
            'ktm_path' => ['sometimes', 'string', 'max:2048'],
        ]);
        abort_if(
            $actor->role !== 'dosen' && (array_key_exists('nidn', $fields) || array_key_exists('nip', $fields)),
            403,
            'NIDN dan NIP hanya dapat diubah pada profil Dosen.',
        );

        if ($fields !== []) {
            $fields['updated_at'] = now();
            DB::table('profiles')->where('id', $uid)->update($fields);
        }

        return $this->profile($request, $uid);
    }

    public function updateLecturerIdentifiers(Request $request, string $uid): JsonResponse
    {
        $this->requireAdmin($request);
        $values = $request->validate([
            'nidn' => ['required', 'string', 'max:40'],
            'nip' => ['required', 'string', 'max:40'],
        ]);
        $updated = DB::table('profiles')->where('id', $uid)->where('role', 'dosen')
            ->update([
                'nidn' => trim($values['nidn']),
                'nip' => trim($values['nip']),
                'updated_at' => now(),
            ]);
        abort_if($updated === 0 && ! DB::table('profiles')->where('id', $uid)->where('role', 'dosen')->exists(), 404, 'Akun dosen tidak ditemukan.');

        return $this->envelope(true);
    }

    public function savePreferences(Request $request, string $uid): JsonResponse
    {
        abort_unless($this->currentProfile($request)->id === $uid, 403, 'Preferensi hanya dapat disimpan oleh pemilik akun.');
        $validated = $request->validate([
            'preferences' => ['required', 'array'],
        ]);
        abort_if(strlen(json_encode($validated['preferences'], JSON_THROW_ON_ERROR)) > 8192, 422, 'Preferensi tampilan terlalu besar.');

        DB::table('profiles')->where('id', $uid)->update([
            'display_preferences' => json_encode($validated['preferences'], JSON_THROW_ON_ERROR),
            'updated_at' => now(),
        ]);

        return $this->envelope(true);
    }

    public function recordPresence(Request $request): JsonResponse
    {
        DB::table('profiles')->where('id', $this->currentProfile($request)->id)->update([
            'last_seen_at' => now(),
            'updated_at' => now(),
        ]);

        return $this->envelope(true);
    }

    public function setAccountActive(Request $request, string $uid): JsonResponse
    {
        $admin = $this->requireAdmin($request);
        $values = $request->validate([
            'active' => ['required', 'boolean'],
            'reason' => ['nullable', 'string', 'max:500'],
        ]);
        $reason = trim((string) ($values['reason'] ?? ''));
        abort_if(! $values['active'] && $reason === '', 422, 'Alasan penonaktifan wajib diisi.');
        abort_if($uid === $admin->id, 422, 'Akun administrator yang sedang digunakan tidak dapat diubah.');

        DB::transaction(function () use ($uid, $values, $reason): void {
            $managedAccount = DB::table('profiles')->where('id', $uid)->lockForUpdate()->first();
            abort_if($managedAccount === null || ! in_array($managedAccount->role, ['mhs', 'dosen'], true), 404, 'Akun mahasiswa atau dosen tidak ditemukan.');
            if (! $values['active']) {
                $hasOpenLoan = DB::table('loans')->where('user_id', $uid)
                    ->whereIn('status', ['pending', 'approved', 'active'])->exists();
                abort_if($hasOpenLoan, 422, 'Akun masih memiliki peminjaman yang belum selesai.');
            }

            DB::table('profiles')->where('id', $uid)->update([
                'is_active' => $values['active'],
                'deactivation_reason' => $values['active'] ? '' : $reason,
                'activation_notice_pending' => $values['active'] && ! $managedAccount->is_active,
                'updated_at' => now(),
            ]);
        });

        return $this->envelope(true);
    }

    public function accountActive(Request $request, string $uid): JsonResponse
    {
        $actor = $this->currentProfile($request);
        abort_unless($actor->id === $uid || $actor->role === 'admin', 403, 'Status akun tidak dapat diakses.');
        $profile = DB::table('profiles')->where('id', $uid)->first([
            'is_active',
            'deactivation_reason',
        ]);
        abort_if($profile === null, 404, 'Profil akun tidak ditemukan.');

        return $this->envelope([
            'active' => (bool) $profile->is_active,
            'deactivation_reason' => $profile->deactivation_reason ?? '',
        ]);
    }

    public function consumeActivationNotice(Request $request): JsonResponse
    {
        $id = $this->currentProfile($request)->id;
        $pending = DB::transaction(function () use ($id): bool {
            $row = DB::table('profiles')->where('id', $id)->whereIn('role', ['mhs', 'dosen'])->where('is_active', true)
                ->lockForUpdate()->first(['activation_notice_pending']);
            if ($row === null) {
                return false;
            }
            if ($row->activation_notice_pending) {
                DB::table('profiles')->where('id', $id)->update([
                    'activation_notice_pending' => false,
                    'updated_at' => now(),
                ]);
            }

            return (bool) $row->activation_notice_pending;
        });

        return $this->envelope($pending);
    }

    public function profileOptions(Request $request): JsonResponse
    {
        $actor = $this->currentProfile($request);
        $query = DB::table('student_profile_options');
        if ($actor->role !== 'admin') {
            $query->where('is_active', true);
        }

        return $this->envelope($query->orderBy('kind')->orderBy('value')->get()->map(fn ($row) => (array) $row));
    }

    public function saveProfileOption(Request $request): JsonResponse
    {
        $this->requireAdmin($request);
        $values = $request->validate([
            'id' => ['nullable', 'uuid'],
            'kind' => ['required', Rule::in(['prodi', 'angkatan', 'kelas'])],
            'value' => ['required', 'string', 'min:1', 'max:100'],
        ]);
        $value = trim($values['value']);
        $duplicate = DB::table('student_profile_options')->where('kind', $values['kind'])->where('value', $value)
            ->when($values['id'] ?? null, fn (Builder $query, string $id) => $query->where('id', '<>', $id))->exists();
        if ($duplicate) {
            throw ValidationException::withMessages(['value' => 'Pilihan tersebut sudah tersedia.']);
        }

        $now = now();
        if (! empty($values['id'])) {
            $updated = DB::table('student_profile_options')->where('id', $values['id'])->update([
                'kind' => $values['kind'], 'value' => $value, 'is_active' => true,
            ]);
            abort_if($updated === 0 && ! DB::table('student_profile_options')->where('id', $values['id'])->exists(), 404, 'Pilihan tidak ditemukan.');
            $id = $values['id'];
        } else {
            $id = (string) Str::uuid();
            DB::table('student_profile_options')->insert([
                'id' => $id, 'kind' => $values['kind'], 'value' => $value,
                'is_active' => true, 'created_at' => $now,
            ]);
        }

        return $this->envelope(DB::table('student_profile_options')->where('id', $id)->first(), 201);
    }

    public function deactivateProfileOption(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        $updated = DB::table('student_profile_options')->where('id', $id)->update(['is_active' => false]);
        abort_if($updated === 0, 404, 'Pilihan tidak ditemukan.');

        return $this->envelope(true);
    }

    public function updateStudentAcademics(Request $request, string $uid): JsonResponse
    {
        $this->requireAdmin($request);
        $values = $request->validate([
            'prodi' => ['required', 'string', 'max:100'],
            'angkatan' => ['required', 'string', 'max:40'],
            'kelas' => ['required', 'string', 'max:40'],
        ]);
        $student = DB::table('profiles')->where('id', $uid)->where('role', 'mhs')->first();
        abort_if($student === null, 404, 'Akun mahasiswa tidak ditemukan.');
        foreach ($values as $kind => $value) {
            $optionKind = $kind === 'prodi' ? 'prodi' : $kind;
            abort_unless(DB::table('student_profile_options')->where('kind', $optionKind)->where('value', trim($value))->where('is_active', true)->exists(), 422, 'Pilih data akademik dari daftar yang sudah disusun.');
        }
        DB::table('profiles')->where('id', $uid)->update([...$values, 'updated_at' => now()]);

        return $this->envelope(true);
    }

    public function requestSchoolEmailVerification(Request $request): JsonResponse
    {
        $email = strtolower(trim((string) $request->validate([
            'email' => ['required', 'email:rfc', 'max:254', 'regex:/^[^@\\s]+@mhs\\.unhasy\\.ac\\.id$/i'],
        ])['email']));
        $actor = $this->currentProfile($request);
        abort_unless($actor->role === 'mhs' && $actor->is_active, 403, 'Fitur ini hanya untuk akun mahasiswa aktif.');

        DB::transaction(function () use ($email, $actor): void {
            $emailInAuth = DB::table('auth.users')->whereRaw('lower(email) = ?', [$email])->where('id', '<>', $actor->id)->exists();
            $emailInProfiles = DB::table('profiles')->where('school_email', $email)->where('school_email_verified', true)->where('id', '<>', $actor->id)->exists();
            abort_if($emailInAuth || $emailInProfiles, 422, 'Email mahasiswa sudah digunakan oleh akun lain.');

            $existing = DB::table('school_email_verifications')->where('email', $email)->lockForUpdate()->first();
            abort_if($existing !== null && $existing->owner_id !== $actor->id && CarbonImmutable::parse($existing->expires_at)->isFuture(), 422, 'Email mahasiswa sedang diverifikasi oleh akun lain.');

            DB::table('school_email_verifications')->where('owner_id', $actor->id)->where('email', '<>', $email)->delete();
            if ($existing === null) {
                DB::table('school_email_verifications')->insert([
                    'email' => $email, 'owner_id' => $actor->id,
                    'expires_at' => now()->addHour(), 'created_at' => now(),
                ]);
            } else {
                DB::table('school_email_verifications')->where('email', $email)->update([
                    'owner_id' => $actor->id, 'expires_at' => now()->addHour(), 'created_at' => now(),
                ]);
            }
            DB::table('profiles')->where('id', $actor->id)->update([
                'pending_school_email' => $email, 'updated_at' => now(),
            ]);
        });

        return $this->envelope(true);
    }

    public function cancelSchoolEmailVerification(Request $request): JsonResponse
    {
        $id = $this->currentProfile($request)->id;
        DB::transaction(function () use ($id): void {
            DB::table('school_email_verifications')->where('owner_id', $id)->delete();
            DB::table('profiles')->where('id', $id)->update(['pending_school_email' => null, 'updated_at' => now()]);
        });

        return $this->envelope(true);
    }
}
