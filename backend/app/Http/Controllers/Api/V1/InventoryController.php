<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class InventoryController extends Controller
{
    public function inventory(): JsonResponse
    {
        $rows = DB::table('inventory_items')->where('active', true)->orderBy('name')->get();

        return $this->envelope($rows->map(fn ($row) => (array) $row));
    }

    public function saveInventory(Request $request, ?string $id = null): JsonResponse
    {
        $this->requireAdmin($request);
        $values = $request->validate([
            'emoji' => ['nullable', 'string', 'max:32'],
            'name' => ['required', 'string', 'max:180'],
            'code' => ['required', 'string', 'max:80', Rule::unique('inventory_items', 'code')->ignore($id)],
            'category' => ['nullable', 'string', 'max:100'],
            'condition_status' => ['required', 'string', Rule::in(['baik', 'perlu_diperiksa', 'perlu_perbaikan'])],
            'total' => ['required', 'integer', 'min:1', 'max:100000'],
            'duration_minutes' => ['required', 'integer', 'between:5,1440'],
            'return_note' => ['nullable', 'string', 'max:1000'],
            'image_url' => ['nullable', 'string', 'max:2048'],
        ]);
        $values['name'] = trim($values['name']);
        $values['code'] = trim($values['code']);
        abort_if($values['name'] === '' || $values['code'] === '', 422, 'Nama dan kode barang wajib diisi.');
        $values['category'] = trim($values['category'] ?? '') ?: 'Umum';
        $values['condition_status'] = $values['condition_status'] ?? 'baik';
        $values['emoji'] = trim($values['emoji'] ?? '') ?: '📦';
        $values['return_note'] = $values['return_note'] ?? '';
        $values['image_url'] = trim($values['image_url'] ?? '');

        $savedId = DB::transaction(function () use ($id, $values): string {
            if ($id === null) {
                $newId = (string) Str::uuid();
                DB::table('inventory_items')->insert([
                    ...$values, 'id' => $newId, 'available' => $values['total'],
                    'active' => true, 'created_at' => now(), 'updated_at' => now(),
                ]);

                return $newId;
            }

            $item = DB::table('inventory_items')->where('id', $id)->lockForUpdate()->first();
            abort_if($item === null, 404, 'Barang inventaris tidak ditemukan.');
            $borrowed = $item->total - $item->available;
            abort_if($values['total'] < $borrowed, 422, 'Jumlah total tidak boleh lebih kecil dari barang yang sedang dipinjam.');
            DB::table('inventory_items')->where('id', $id)->update([
                ...$values, 'available' => $values['total'] - $borrowed, 'updated_at' => now(),
            ]);

            return $id;
        });

        return $this->envelope(DB::table('inventory_items')->where('id', $savedId)->first(), $id === null ? 201 : 200);
    }

    public function deactivateInventory(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        DB::transaction(function () use ($id): void {
            $item = DB::table('inventory_items')->where('id', $id)->lockForUpdate()->first();
            abort_if($item === null, 404, 'Barang inventaris tidak ditemukan.');
            $hasOpenLoan = DB::table('loans')->where('item_id', $id)->whereIn('status', ['pending', 'approved', 'active'])->exists();
            abort_if($hasOpenLoan, 422, 'Barang masih dipinjam dan tidak dapat dinonaktifkan.');
            DB::table('inventory_items')->where('id', $id)->update(['active' => false, 'updated_at' => now()]);
        });

        return $this->envelope(true);
    }

    public function inventoryQr(Request $request, string $id): JsonResponse
    {
        $this->requireAdmin($request);
        $token = DB::table('inventory_qr_tokens')->join('inventory_items', 'inventory_items.id', '=', 'inventory_qr_tokens.item_id')
            ->where('inventory_qr_tokens.item_id', $id)->where('inventory_items.active', true)->value('inventory_qr_tokens.token');
        abort_if($token === null, 404, 'QR barang tidak ditemukan atau barang tidak aktif.');

        return $this->envelope((string) $token);
    }
}
