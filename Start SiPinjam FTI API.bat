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
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/admin' -TimeoutSec 3; if ($response.StatusCode -eq 200) { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if errorlevel 1 (
        echo ERROR: Port 8000 sedang digunakan, tetapi halaman Laravel /admin tidak merespons.
        echo Tutup proses yang memakai port 8000 atau pastikan proses tersebut adalah server Laravel.
        if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
        pause
        exit /b 1
    )
    echo Laravel sudah aktif. Membuka portal admin lokal...
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 5; $health = $response.Content | ConvertFrom-Json; if ($response.StatusCode -eq 200 -and $health.status -eq 'ok') { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if errorlevel 1 echo PERINGATAN: /api/health belum sehat. Tunnel tetap dapat dibuka, tetapi fitur API yang memakai database mungkin belum berfungsi.
    start "" "http://127.0.0.1:8000/admin"
    if defined PHP_DRIVER_INI_DIR rmdir /s /q "%PHP_DRIVER_INI_DIR%" >nul 2>nul
    exit /b 0
)

echo Menjalankan Laravel REST API...
echo Portal admin lokal akan dibuka otomatis setelah halaman Laravel siap.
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
for /l %%i in (1,1,30) do (
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/admin' -TimeoutSec 2; if ($response.StatusCode -eq 200) { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if not errorlevel 1 (
        start "" "http://127.0.0.1:8000/admin"
        exit /b 0
    )
    timeout /t 1 /nobreak >nul
)
echo ERROR: Halaman Laravel /admin belum siap setelah 30 detik; browser tidak dibuka.
exit /b 1

:start_ngrok
where ngrok >nul 2>nul
if errorlevel 1 (
    echo ERROR: ngrok tidak ditemukan di PATH.
    echo Instal ngrok dan buka ulang launcher ini.
    pause
    exit /b 1
)

echo Menunggu halaman Laravel /admin tersedia pada port 8000...
for /l %%i in (1,1,60) do (
    powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/admin' -TimeoutSec 2; if ($response.StatusCode -eq 200) { exit 0 } else { exit 1 } } catch { exit 1 }" >nul 2>nul
    if not errorlevel 1 goto :ngrok_api_ready
    timeout /t 1 /nobreak >nul
    set /a "ngrok_wait_marker=%%i %% 5"
    if !ngrok_wait_marker! equ 0 (
        echo Masih menunggu server Laravel... percobaan %%i dari 60.
    )
)
echo ERROR: Halaman Laravel /admin tidak tersedia dalam 60 detik.
echo Pastikan tab API menampilkan server pada port 8000 dan buka http://127.0.0.1:8000/admin.
pause
exit /b 1

:ngrok_api_ready
echo Halaman Laravel siap. Menjalankan tunnel ngrok ke port 8000...
echo URL publik akan dibuka ke halaman /admin jika dashboard lokal ngrok tersedia.
echo Jika browser tidak terbuka otomatis, buka URL HTTPS pada baris Forwarding lalu tambahkan /admin.
echo.
powershell -NoProfile -Command "try { $response = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 5; $health = $response.Content | ConvertFrom-Json; if ($response.StatusCode -eq 200 -and $health.status -eq 'ok') { Write-Output 'Health check API dan database: OK.' } else { Write-Output 'PERINGATAN: health check API belum OK; halaman portal tetap dapat dibuka, tetapi fitur yang memakai database mungkin belum berfungsi.' } } catch { Write-Output 'PERINGATAN: health check API belum OK; halaman portal tetap dapat dibuka, tetapi fitur yang memakai database mungkin belum berfungsi.' }"
echo.
powershell -NoProfile -Command "$ngrokProcess = Start-Process -FilePath 'ngrok' -ArgumentList 'http 8000' -NoNewWindow -PassThru; $tunnel = $null; for ($attempt = 0; $attempt -lt 30; $attempt++) { if ($ngrokProcess.HasExited) { break }; try { $tunnels = (Invoke-RestMethod -Uri 'http://127.0.0.1:4040/api/tunnels' -TimeoutSec 1).tunnels; $tunnel = $tunnels | Where-Object { $_.proto -eq 'https' } | Select-Object -First 1; if ($null -ne $tunnel) { $publicUrl = $tunnel.public_url.TrimEnd('/') + '/admin'; Write-Output ('Membuka portal admin publik: ' + $publicUrl); Start-Process $publicUrl; break } } catch { }; Start-Sleep -Seconds 1 }; if ($null -eq $tunnel -and -not $ngrokProcess.HasExited) { Write-Output 'URL tunnel belum terdeteksi otomatis. Gunakan URL HTTPS Forwarding yang tampil pada terminal.' }; $ngrokProcess.WaitForExit(); exit $ngrokProcess.ExitCode"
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
