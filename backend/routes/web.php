<?php

use Illuminate\Support\Facades\Route;

Route::redirect('/', '/admin');

Route::view('/admin', 'admin-panel');
Route::view('/api/docs', 'api-docs');
