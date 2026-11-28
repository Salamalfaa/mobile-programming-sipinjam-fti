<?php

$frontendOriginPatterns = (string) env('FRONTEND_ORIGIN_PATTERNS', '');
if (in_array((string) env('APP_ENV', 'production'), ['local', 'testing'], true)) {
    $frontendOriginPatterns = implode(',', array_filter([
        $frontendOriginPatterns,
        '#^https?://(localhost|127\.0\.0\.1)(:\d+)?$#',
    ]));
}

return [
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['*'],
    'allowed_origins' => array_values(array_filter(array_map(
        'trim',
        explode(',', (string) env('FRONTEND_ORIGINS', 'http://localhost:8723')),
    ))),
    'allowed_origins_patterns' => array_values(array_filter(array_map(
        'trim',
        explode(',', $frontendOriginPatterns),
    ))),
    'allowed_headers' => ['*'],
    'exposed_headers' => [],
    'max_age' => 0,
    'supports_credentials' => false,
];
