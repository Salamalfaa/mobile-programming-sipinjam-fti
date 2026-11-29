<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class AuditLogController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $this->requireAdmin($request);
        abort_unless(
            config('services.api_activity_audit.enabled'),
            503,
            'Audit log belum diaktifkan. Terapkan migrasi Supabase lalu aktifkan API_ACTIVITY_AUDIT_ENABLED.',
        );

        $filters = $request->validate([
            'actor_id' => ['sometimes', 'uuid'],
            'route' => ['sometimes', 'string', 'max:191'],
            'outcome' => ['sometimes', Rule::in(['success', 'failure'])],
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'between:1,100'],
        ]);

        $perPage = (int) ($filters['per_page'] ?? 25);
        $query = DB::table('audit_logs')
            ->select([
                'id',
                'actor_id',
                'actor_role',
                'method',
                'route',
                'resource_id',
                'outcome',
                'status_code',
                'created_at',
            ])
            ->orderByDesc('created_at');

        foreach (['actor_id', 'route', 'outcome'] as $filter) {
            if (isset($filters[$filter])) {
                $query->where($filter, $filters[$filter]);
            }
        }

        $logs = $query->paginate($perPage)->appends($request->query());

        return response()->json([
            'data' => $logs->items(),
            'meta' => [
                'current_page' => $logs->currentPage(),
                'last_page' => $logs->lastPage(),
                'per_page' => $logs->perPage(),
                'total' => $logs->total(),
            ],
        ]);
    }
}
