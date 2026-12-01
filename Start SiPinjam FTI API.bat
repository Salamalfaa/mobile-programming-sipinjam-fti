@echo off
setlocal EnableDelayedExpansion

if /i "%~1"=="--open-admin-when-ready" goto :open_admin_when_ready
if /i "%~1"=="--start-ngrok" goto :start_ngrok
if /i "%~1"=="--run-api" goto :run_api

where wt.exe >nul 2>nul
if errorlevel 1 (
    echo ERROR: Windows Terminal tidak ditemukan.
    echo Pasang Windows Terminal untuk menjalankan API dan ngrok dalam dua tab.
    pause
    exit /b 1
)

wt.exe -w 0 new-tab --title "SiPinjam FTI API" powershell.exe -NoLogo -NoExit -Command "& '%~f0' --run-api" ; new-tab --title "SiPinjam FTI Ngrok" powershell.exe -NoLogo -NoExit -Command "& '%~f0' --start-ngrok"
if errorlevel 1 (
    echo ERROR: Gagal membuka tab API dan ngrok di Windows Terminal.
    pause
    exit /b 1
)
exit /b 0

:run_api
cd /d "%~dp0backend"

if not exist "artisan" (
    echo ERROR: File backend\artisan tidak ditemukan.
    pause
    exit /b 1
)

where php >nul 2>nul
if errorlevel 1 (
    echo ERROR: PHP tidak ditemukan di PATH.
    echo Pasang PHP atau tambahkan folder PHP ke PATH, lalu coba lagi.
    pause
    exit /b 1
)

if not exist ".env" (
    echo ERROR: backend\.env belum tersedia.
    echo Salin .env.example ke .env dan isi konfigurasi Supabase terlebih dahulu.
    pause
    exit /b 1
)

if not exist "vendor\autoload.php" (
    echo ERROR: Dependency Laravel belum tersedia.
    echo Buka terminal di folder backend lalu jalankan: composer install
    pause
    exit /b 1
)

php -r "exit(in_array('pgsql', PDO::getAvailableDrivers(), true) ? 0 : 1);" >nul 2>nul
if errorlevel 1 (
    for /f "delims=" %%i in ('php -r "echo ini_get('extension_dir');"') do set "PHP_EXTENSION_DIR=%%i"
    if not exist "!PHP_EXTENSION_DIR!\php_pdo_pgsql.dll" goto :pgsql_unavailable

    set "PHP_DRIVER_INI_DIR=%TEMP%\sipinjam-fti-php-%RANDOM%-%RANDOM%"
    mkdir "!PHP_DRIVER_INI_DIR!" >nul 2>nul
    if errorlevel 1 goto :pgsql_unavailable
    >"!PHP_DRIVER_INI_DIR!\99-pdo_pgsql.ini" echo extension=php_pdo_pgsql.dll
    set "PHP_INI_SCAN_DIR=!PHP_DRIVER_INI_DIR!;!PHP_INI_SCAN_DIR!"

    php -r "exit(in_array('pgsql', PDO::getAvailableDrivers(), true) ? 0 : 1);" >nul 2>nul
    if errorlevel 1 goto :pgsql_unavailable
)

powershell -NoProfile -Command "if (Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }" >nul 2>nul
if errorlevel 1 (
    powershell -NoProfile -Command "$lastError = 'API belum merespons.'; for ($attempt = 0; $attempt -lt 3; $attempt++) { try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 10; $health = $response.Content | ConvertFrom-Json; if ($response.StatusCode -eq 200 -and $health.status -eq 'ok') { exit 0 }; $lastError = 'Respons health check tidak valid.' } catch { $lastError = $_.Exception.Message }; Start-Sleep -Seconds 1 }; Write-Output ('Health check gagal: ' + $lastError); exit 1"
    if errorlevel 1 (
        echo ERROR: Port 8000 sedang digunakan, tetapi API Laravel atau koneksi PostgreSQL tidak sehat.
        echo Tutup jendela server Laravel lama, lalu jalankan file BAT ini kembali.
        echo Jika masih gagal, periksa koneksi database Supabase dan konfigurasi pdo_pgsql PHP.
        echo Pastikan seluruh migrasi pada folder supabase\migrations sudah diterapkan.
        if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
        pause
        exit /b 1
    )
    echo Laravel REST API dan koneksi database sudah sehat. Membuka portal admin...
    start "" "http://127.0.0.1:8000/admin"
    if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
    exit /b 0
)

echo Menjalankan Laravel REST API...
echo Portal admin akan dibuka otomatis setelah API dan database siap.
echo Health check: http://127.0.0.1:8000/api/health
echo Biarkan jendela ini terbuka. Tekan Ctrl+C untuk menghentikan server.
echo.

start "" /b cmd /c ""%~f0" --open-admin-when-ready"
php artisan serve --host=0.0.0.0 --port=8000
set "server_exit_code=%errorlevel%"

echo.
echo Laravel REST API berhenti dengan kode %server_exit_code%.
if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
pause
exit /b %server_exit_code%

:open_admin_when_ready
for /l %%i in (1,1,3) do (
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 10; $health = $response.Content | ConvertFrom-Json; if ($response.StatusCode -eq 200 -and $health.status -eq 'ok') { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if not errorlevel 1 (
        start "" "http://127.0.0.1:8000/admin"
        exit /b 0
    )
    timeout /t 1 /nobreak >nul
)
echo ERROR: API dan database Laravel belum siap setelah beberapa percobaan; browser tidak dibuka.
exit /b 1

:start_ngrok
where ngrok >nul 2>nul
if errorlevel 1 (
    echo ERROR: ngrok tidak ditemukan di PATH.
    echo Instal ngrok dan buka ulang launcher ini.
    pause
    exit /b 1
)

echo Menunggu Laravel REST API dan database siap...
for /l %%i in (1,1,60) do (
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 2; $health = $response.Content | ConvertFrom-Json; if ($response.StatusCode -eq 200 -and $health.status -eq 'ok') { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if not errorlevel 1 goto :ngrok_api_ready
    timeout /t 1 /nobreak >nul
)
echo ERROR: Laravel API tidak siap dalam 60 detik.
echo Pastikan jendela server API tetap terbuka dan health check database berhasil.
pause
exit /b 1

:ngrok_api_ready
echo API siap. Menjalankan tunnel ngrok ke port 8000...
echo Salin URL HTTPS pada baris Forwarding di terminal ini.
echo Buka URL Forwarding untuk menuju portal admin secara otomatis.
echo.
ngrok http 8000
set "ngrok_exit_code=%errorlevel%"
echo.
echo Proses ngrok berhenti dengan kode %ngrok_exit_code%.
pause
exit /b %ngrok_exit_code%

:pgsql_unavailable
echo ERROR: Ekstensi PHP pdo_pgsql tidak tersedia atau gagal dimuat.
echo Pastikan file php_pdo_pgsql.dll tersedia pada folder ekstensi PHP yang aktif.
if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
pause
exit /b 1
