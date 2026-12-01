<?php

use App\Http\Controllers\Api\V1\AuditLogController;
use App\Http\Controllers\Api\V1\InventoryController;
use App\Http\Controllers\Api\V1\LoanController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Middleware\AuditBusinessActivity;
use App\Http\Middleware\AuthenticateSupabaseToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::get('/health', static function (): JsonResponse {
    if (config('app.env') === 'testing') {
        DB::select('select 1');
    } else {
        $connection = DB::connection();
        if ($connection->getDriverName() !== 'pgsql') {
            return response()->json([
                'status' => 'error',
                'message' => 'PostgreSQL database connection is required.',
            ], 503);
        }

        $readiness = $connection->selectOne(<<<'SQL'
            select (
                (select count(distinct column_name) = 7
                 from information_schema.columns
                 where table_schema = 'public'
                   and table_name = 'profiles'
                   and column_name in (
                       'role', 'is_active', 'school_email_verified', 'nidn', 'nip',
                       'deactivation_reason', 'activation_notice_pending'
                   ))
                and
                (select count(distinct column_name) = 3
                 from information_schema.columns
                 where table_schema = 'public'
                   and table_name = 'inventory_items'
                   and column_name in ('available', 'active', 'condition_status'))
                and
                (select count(distinct column_name) = 7
                 from information_schema.columns
                 where table_schema = 'public'
                   and table_name = 'loans'
                   and column_name in (
                       'requested_use_date',
                       'requested_return_date',
                       'returned_condition_status',
                       'return_inspection_note',
                       'borrower_role',
                       'nidn',
                       'nip'
                   ))
                and to_regprocedure('public.request_loan(uuid,text,date,date)') is not null
                and to_regprocedure('public.admin_update_lecturer_identifiers(uuid,text,text)') is not null
                and to_regprocedure('public.set_profile_active(uuid,boolean,text)') is not null
                and to_regprocedure('public.consume_activation_notice()') is not null
                and to_regprocedure('public.mark_loan_returned(uuid,text,text)') is not null
                and to_regprocedure('public.save_inventory_item(uuid,text,text,text,text,integer,integer,text,text,text)') is not null
                and (select count(*) = 2
                     from storage.buckets
                     where id in ('inventory-images', 'student-documents'))
            ) as ready
            SQL);
        if (! $readiness->ready) {
            return response()->json([
                'status' => 'error',
                'message' => 'Skema Supabase belum lengkap. Terapkan migrasi terbaru dari supabase/migrations.',
            ], 503);
        }
    }

    return response()->json(['status' => 'ok']);
});

Route::get('/openapi.json', static function (Request $request): JsonResponse {
    $profile = $request->attributes->get('api_profile');
    abort_unless($profile !== null && $profile->role === 'admin', 403, 'Dokumentasi API hanya tersedia untuk administrator.');

    $specification = json_decode(
        (string) file_get_contents(resource_path('api/openapi.json')),
        true,
        512,
        JSON_THROW_ON_ERROR,
    );

    return response()->json($specification);
})->middleware(AuthenticateSupabaseToken::class);

Route::prefix('v1')->middleware([
    AuthenticateSupabaseToken::class,
    'throttle:api',
    AuditBusinessActivity::class,
])->group(function (): void {
    Route::get('/me', [ProfileController::class, 'me']);
    Route::get('/audit-logs', [AuditLogController::class, 'index']);
    Route::get('/profiles', [ProfileController::class, 'profiles']);
    Route::get('/profiles/{uid}', [ProfileController::class, 'profile']);
    Route::put('/profiles/{uid}', [ProfileController::class, 'updateProfile']);
    Route::put('/profiles/{uid}/preferences', [ProfileController::class, 'savePreferences']);
    Route::put('/profiles/{uid}/lecturer-identifiers', [ProfileController::class, 'updateLecturerIdentifiers']);
    Route::get('/profiles/{uid}/active', [ProfileController::class, 'accountActive'])
        ->name('profiles.active-status');
    Route::put('/accounts/{uid}/active', [ProfileController::class, 'setAccountActive']);
    Route::post('/presence', [ProfileController::class, 'recordPresence']);
    Route::post('/activation-notice/consume', [ProfileController::class, 'consumeActivationNotice']);
    Route::get('/profile-options', [ProfileController::class, 'profileOptions']);
    Route::post('/profile-options', [ProfileController::class, 'saveProfileOption']);
    Route::delete('/profile-options/{id}', [ProfileController::class, 'deactivateProfileOption']);
    Route::put('/profiles/{uid}/academics', [ProfileController::class, 'updateStudentAcademics']);
    Route::post('/me/school-email-verification', [ProfileController::class, 'requestSchoolEmailVerification'])
        ->middleware('throttle:school-email-verification');
    Route::delete('/me/school-email-verification', [ProfileController::class, 'cancelSchoolEmailVerification']);

    Route::get('/inventory', [InventoryController::class, 'inventory']);
    Route::post('/inventory', [InventoryController::class, 'saveInventory']);
    Route::put('/inventory/{id}', [InventoryController::class, 'saveInventory']);
    Route::delete('/inventory/{id}', [InventoryController::class, 'deactivateInventory']);
    Route::get('/inventory/{id}/qr', [InventoryController::class, 'inventoryQr']);

    Route::get('/loans', [LoanController::class, 'loans']);
    Route::post('/loans', [LoanController::class, 'requestLoan']);
    Route::post('/loans/confirm-qr', [LoanController::class, 'confirmLoanQr']);
    Route::patch('/loans/{id}/returned', [LoanController::class, 'markLoanReturned']);
    Route::delete('/loans/{id}', [LoanController::class, 'deleteLoan']);
    Route::patch('/loans/{id}/note', [LoanController::class, 'updateLoanNote']);
    Route::post('/loans/{id}/approve', [LoanController::class, 'approveLoan']);
    Route::get('/loans/{id}/qr', [LoanController::class, 'loanQr']);
    Route::post('/loans/{id}/reject', [LoanController::class, 'rejectLoan']);
});
