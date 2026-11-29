<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Throwable;

class AuditBusinessActivity
{
    private const IGNORED_ROUTES = [
        'api/v1/presence',
        'api/v1/activation-notice/consume',
    ];

    public function handle(Request $request, Closure $next): Response
    {
        if (! config('services.api_activity_audit.enabled')
            || ! in_array($request->method(), ['POST', 'PUT', 'PATCH', 'DELETE'], true)
            || in_array($request->route()?->uri(), self::IGNORED_ROUTES, true)) {
            return $next($request);
        }

        try {
            return DB::transaction(function () use ($request, $next): Response {
                $response = $next($request);
                $this->writeAudit($request, $response->getStatusCode());

                return $response;
            });
        } catch (Throwable $exception) {
            try {
                $this->writeAudit($request, $this->exceptionStatus($exception));
            } catch (Throwable $auditException) {
                Log::critical('Failed to record a rejected Laravel API activity.', [
                    'route' => $request->route()?->uri(),
                    'exception' => $auditException::class,
                ]);
            }

            throw $exception;
        }
    }

    private function writeAudit(Request $request, int $statusCode): void
    {
        $profile = $request->attributes->get('api_profile');
        if ($profile === null) {
            throw new \LogicException('Authenticated API profile is required for activity auditing.');
        }

        $parameters = $request->route()?->parameters() ?? [];
        $resourceId = $parameters['id'] ?? $parameters['uid'] ?? null;
        if (! is_string($resourceId) || ! Str::isUuid($resourceId)) {
            $resourceId = null;
        }

        DB::table('audit_logs')->insert([
            'id' => (string) Str::uuid(),
            'actor_id' => $profile->id,
            'actor_role' => $profile->role,
            'method' => $request->method(),
            'route' => $request->route()?->uri() ?? '',
            'resource_id' => $resourceId,
            'outcome' => $statusCode >= 400 ? 'failure' : 'success',
            'status_code' => $statusCode,
            'created_at' => now(),
        ]);
    }

    private function exceptionStatus(Throwable $exception): int
    {
        if ($exception instanceof ValidationException) {
            return 422;
        }

        if ($exception instanceof HttpExceptionInterface) {
            return $exception->getStatusCode();
        }

        return 500;
    }
}
