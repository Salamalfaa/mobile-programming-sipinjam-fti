<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class LoanController extends Controller
{
    public function loans(Request $request): JsonResponse
    {
        $actor = $this->currentProfile($request);
        $query = DB::table('loans');
        if ($actor->role !== 'admin') {
            $query->where('user_id', $actor->id);
        }

        return $this->envelope($query->orderByDesc('started_at')->orderByDesc('created_at')->get()->map(fn ($row) => (array) $row));
    }

    public function requestLoan(Request $request): JsonResponse
    {
        $borrower = $this->currentProfile($request);
        abort_unless(in_array($borrower->role, ['mhs', 'dosen'], true) && $borrower->is_active, 403, 'Peminjaman hanya untuk akun mahasiswa atau dosen aktif.');
        $values = $request->validate([
            'item_id' => ['required', 'uuid'],
            'qr_token' => ['required', 'uuid'],
            'use_date' => ['required', 'date_format:Y-m-d', 'after_or_equal:today'],
            'return_date' => ['required', 'date_format:Y-m-d', 'after_or_equal:use_date'],
        ]);

        $loanId = DB::transaction(function () use ($borrower, $values): string {
            $profile = DB::table('profiles')->where('id', $borrower->id)->lockForUpdate()->first();
            abort_if($profile === null || $profile->name === '' || $profile->alamat === '' || $profile->photo_path === '',
                422, 'Lengkapi nama, alamat, dan foto profil sebelum meminjam.');
            if ($profile->role === 'mhs') {
                abort_if($profile->nim === '' || $profile->prodi === '' || $profile->angkatan === ''
                    || $profile->kelas === '' || $profile->ktm_path === '',
                    422, 'Lengkapi data akademik mahasiswa dan unggah foto KTM sebelum meminjam.');
                abort_unless($profile->school_email_verified && preg_match('/@([a-z0-9-]+\.)*unhasy\.ac\.id$/i', (string) $profile->school_email),
                    422, 'Verifikasi email mahasiswa resmi @unhasy.ac.id sebelum meminjam.');
                foreach (['prodi' => $profile->prodi, 'angkatan' => $profile->angkatan, 'kelas' => $profile->kelas] as $kind => $value) {
                    abort_unless(DB::table('student_profile_options')->where('kind', $kind)->where('value', $value)->where('is_active', true)->exists(),
                        422, 'Perbarui data akademik menggunakan pilihan terbaru dari Administrator.');
                }
            }

            $item = DB::table('inventory_items')->where('id', $values['item_id'])->lockForUpdate()->first();
            abort_if($item === null || ! $item->active || $item->available < 1, 422, 'Barang tidak tersedia.');
            $validQr = DB::table('inventory_qr_tokens')->where('item_id', $item->id)->where('token', $values['qr_token'])->exists();
            abort_unless($validQr, 422, 'QR barang tidak valid.');

            DB::table('inventory_items')->where('id', $item->id)->update([
                'available' => $item->available - 1, 'updated_at' => now(),
            ]);
            $id = (string) Str::uuid();
            DB::table('loans')->insert([
                'id' => $id, 'user_id' => $borrower->id, 'item_id' => $item->id,
                'item_name' => $item->name, 'item_code' => $item->code,
                'borrower_name' => $profile->name, 'borrower_role' => $profile->role,
                'nim' => $profile->nim, 'prodi' => $profile->prodi,
                'nidn' => $profile->nidn, 'nip' => $profile->nip,
                'requested_use_date' => $values['use_date'],
                'requested_return_date' => $values['return_date'],
                'status' => 'pending', 'started_at' => null, 'due_at' => null,
                'returned_at' => null, 'returned_by' => null, 'note' => $item->return_note, 'created_at' => now(),
            ]);

            return $id;
        });

        return $this->envelope(['id' => $loanId], 201);
    }

    public function markLoanReturned(Request $request, string $id): JsonResponse
    {
        $admin = $this->requireAdmin($request);
        $inspection = $request->validate([
            'condition_status' => ['required', 'string', 'in:baik,perlu_diperiksa,perlu_perbaikan'],
            'inspection_note' => ['nullable', 'string', 'max:1000'],
        ]);
        DB::transaction(function () use ($admin, $id, $inspection): void {
            $loan = DB::table('loans')->where('id', $id)->lockForUpdate()->first();
            abort_if($loan === null || $loan->status !== 'active', 422, 'Peminjaman aktif tidak ditemukan.');
            $item = DB::table('inventory_items')->where('id', $loan->item_id)->lockForUpdate()->first();
            abort_if($item === null || $item->available >= $item->total, 422, 'Kuota inventaris tidak konsisten.');
            DB::table('loans')->where('id', $id)->update([
                'status' => 'returned',
                'returned_at' => now(),
                'returned_by' => $admin->id,
                'returned_condition_status' => $inspection['condition_status'],
                'return_inspection_note' => trim($inspection['inspection_note'] ?? ''),
            ]);
            DB::table('inventory_items')->where('id', $item->id)->update([
                'available' => $item->available + 1,
                'condition_status' => $inspection['condition_status'],
                'updated_at' => now(),
            ]);
        });

        return $this->envelope(true);
    }

    public function deleteLoan(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        DB::transaction(function () use ($id): void {
            $loan = DB::table('loans')->where('id', $id)->lockForUpdate()->first();
            abort_if($loan === null, 404, 'Riwayat peminjaman tidak ditemukan.');
            abort_unless(in_array($loan->status, ['returned', 'rejected'], true), 422, 'Hanya riwayat yang dikembalikan atau ditolak yang dapat dihapus.');
            DB::table('loans')->where('id', $id)->delete();
        });

        return $this->envelope(true);
    }

    public function updateLoanNote(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        $note = (string) $request->validate(['note' => ['required', 'string', 'max:1000']])['note'];
        abort_unless(DB::table('loans')->where('id', $id)->exists(), 404, 'Data peminjaman tidak ditemukan.');
        DB::table('loans')->where('id', $id)->update(['note' => trim($note)]);

        return $this->envelope(true);
    }

    public function approveLoan(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        $token = DB::transaction(function () use ($id): string {
            $loan = DB::table('loans')->where('id', $id)->lockForUpdate()->first();
            abort_if($loan === null || ! in_array($loan->status, ['pending', 'approved'], true), 422, 'Pengajuan peminjaman tidak ditemukan.');
            if ($loan->status === 'pending') {
                DB::table('loans')->where('id', $id)->update(['status' => 'approved']);
            }
            $token = (string) Str::uuid();
            DB::table('loan_qr_tokens')->updateOrInsert(['loan_id' => $id], [
                'token' => $token, 'expires_at' => now()->addMinutes(15), 'created_at' => now(),
            ]);

            return $token;
        });

        return $this->envelope($token);
    }

    public function loanQr(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        $token = DB::table('loan_qr_tokens')->where('loan_id', $id)->where('expires_at', '>', now())->value('token');
        abort_if($token === null, 404, 'QR kedaluwarsa. Buat QR konfirmasi baru.');

        return $this->envelope((string) $token);
    }

    public function confirmLoanQr(Request $request): JsonResponse
    {
        $borrower = $this->currentProfile($request);
        abort_unless(in_array($borrower->role, ['mhs', 'dosen'], true) && $borrower->is_active, 403, 'Konfirmasi QR hanya untuk akun mahasiswa atau dosen aktif.');
        $token = (string) $request->validate(['token' => ['required', 'uuid']])['token'];

        DB::transaction(function () use ($borrower, $token): void {
            $row = DB::table('loan_qr_tokens')->join('loans', 'loans.id', '=', 'loan_qr_tokens.loan_id')
                ->where('loan_qr_tokens.token', $token)->where('loan_qr_tokens.expires_at', '>', now())
                ->where('loans.user_id', $borrower->id)->where('loans.status', 'approved')
                ->lockForUpdate()->first(['loans.id', 'loans.item_id']);
            abort_if($row === null, 422, 'QR tidak valid, kedaluwarsa, atau bukan milik akun Anda.');
            $item = DB::table('inventory_items')->where('id', $row->item_id)->lockForUpdate()->first();
            abort_if($item === null || ! $item->active, 422, 'Barang tidak lagi tersedia.');
            DB::table('loans')->where('id', $row->id)->update([
                'status' => 'active', 'started_at' => now(),
                'due_at' => now()->addMinutes($item->duration_minutes),
            ]);
            DB::table('loan_qr_tokens')->where('loan_id', $row->id)->delete();
        });

        return $this->envelope(true);
    }

    public function rejectLoan(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        DB::transaction(function () use ($id): void {
            $loan = DB::table('loans')->where('id', $id)->lockForUpdate()->first();
            abort_if($loan === null || ! in_array($loan->status, ['pending', 'approved'], true), 422, 'Pengajuan peminjaman tidak ditemukan.');
            DB::table('loans')->where('id', $id)->update(['status' => 'rejected']);
            DB::table('inventory_items')->where('id', $loan->item_id)->increment('available', 1, ['updated_at' => now()]);
            DB::table('loan_qr_tokens')->where('loan_id', $id)->delete();
        });

        return $this->envelope(true);
    }
}
