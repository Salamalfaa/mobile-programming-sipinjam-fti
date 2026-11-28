<?php

use App\Http\Controllers\Api\V1\InventoryController;
use App\Http\Controllers\Api\V1\LoanController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Middleware\AuthenticateSupabaseToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::get('/health', static function (): JsonResponse {
    if (config('app.env') === 'production'
        && DB::connection()->getDriverName() !== 'pgsql') {
        return response()->json([
            'status' => 'error',
            'message' => 'PostgreSQL database connection is required.',
        ], 503);
    }

    DB::select('select 1');

    return response()->json(['status' => 'ok']);
});

Route::prefix('v1')->middleware([AuthenticateSupabaseToken::class, 'throttle:api'])->group(function (): void {
    Route::get('/me', [ProfileController::class, 'me']);
    Route::get('/profiles', [ProfileController::class, 'profiles']);
    Route::get('/profiles/{uid}', [ProfileController::class, 'profile']);
    Route::put('/profiles/{uid}', [ProfileController::class, 'updateProfile']);
    Route::put('/profiles/{uid}/preferences', [ProfileController::class, 'savePreferences']);
    Route::get('/profiles/{uid}/active', [ProfileController::class, 'accountActive']);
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
