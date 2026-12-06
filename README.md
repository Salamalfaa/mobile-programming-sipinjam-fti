<div align="center">
  <img src="icon-images/logo-sipinjam-ikon.png" alt="Logo SiPinjam FTI" width="104" />
  <h1>SiPinjam FTI</h1>
  <p><strong>Sistem Informasi Peminjaman Inventaris</strong><br />Fakultas Teknik dan Informatika · Universitas Hasyim Asy'ari</p>
  <p>
    <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" /></a>
    <a href="https://supabase.com"><img src="https://img.shields.io/badge/Supabase-PostgreSQL-3FCF8E?logo=supabase&logoColor=white" alt="Supabase" /></a>
    <a href="https://laravel.com"><img src="https://img.shields.io/badge/Laravel-13-FF2D20?logo=laravel&logoColor=white" alt="Laravel" /></a>
    <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Windows%20%7C%20Web-556B8D" alt="Android, Windows, and Web" />
  </p>
</div>

---

SiPinjam FTI membantu sivitas akademika mengelola inventaris, mengajukan
peminjaman, dan mencatat pengembalian barang melalui aplikasi Flutter. Sistem
ini memakai Supabase untuk identitas dan data, serta Laravel REST API untuk
platform yang memerlukannya.

## Daftar isi

- [Gambaran sistem](#gambaran-sistem)
- [Fitur utama](#fitur-utama)
- [Kebutuhan perangkat pengembangan](#kebutuhan-perangkat-pengembangan)
- [Persiapan Supabase](#persiapan-supabase)
- [Menyiapkan Laravel API](#menyiapkan-laravel-api)
- [Menjalankan aplikasi Flutter](#menjalankan-aplikasi-flutter)
- [Build dan distribusi](#build-dan-distribusi)
- [Deploy API ke Render](#deploy-api-ke-render)
- [Audit dan dokumentasi API](#audit-dan-dokumentasi-api)
- [Keamanan dan konfigurasi](#keamanan-dan-konfigurasi)
- [Validasi lokal](#validasi-lokal)

## Gambaran sistem

| Platform | Jalur data aplikasi | Perlu Laravel API |
| --- | --- | :---: |
| Android | Supabase langsung | Tidak |
| Windows desktop | Supabase langsung | Tidak |
| Flutter Web, iOS, macOS, Linux | Laravel REST API dengan access token Supabase | Ya |

Supabase Auth menangani login dan sesi; PostgreSQL menyimpan profil, inventaris,
pilihan akademik, dan pinjaman. RLS/RPC membatasi akses berdasarkan sesi serta
role. Supabase Storage menyimpan foto profil, dokumen mahasiswa, dan gambar
inventaris. Edge Functions menangani pembuatan/penghapusan akun dan verifikasi
email mahasiswa.

Untuk platform yang menggunakan Laravel, aplikasi mengirim access token sesi
Supabase sebagai Bearer token. Laravel memverifikasi token dan role, lalu
mengakses PostgreSQL melalui koneksi server. Kredensial database dan JWT
secret (jika memakai signing key HS256 lama) hanya boleh berada di environment
server.

### Role pengguna

| Role | Kemampuan utama |
| --- | --- |
| **Administrator** | Mengelola inventaris, akun, opsi akademik, persetujuan, pengembalian, dan riwayat. |
| **Mahasiswa** | Menjelajahi inventaris, mengajukan pinjaman, dan mengonfirmasi serah-terima melalui QR. Verifikasi email kampus diperlukan untuk fitur pinjaman. |
| **Dosen** | Mengajukan pinjaman dan mengonfirmasi serah-terima melalui QR. Akun dibuat Administrator; KTM dan verifikasi email kampus tidak diwajibkan. |

Pendaftaran mandiri hanya tersedia untuk Mahasiswa. Administrator membuat akun
Dosen dan Administrator lain dari menu **Pengelolaan Akun**.

### Fitur utama

- Katalog inventaris dengan pencarian, kategori, stok, foto, dan status kondisi
  barang.
- Pengajuan pinjaman dengan tanggal rencana penggunaan/pengembalian, alur
  persetujuan, dan QR serah-terima sekali pakai.
- Pemeriksaan kondisi dan catatan saat barang dikembalikan, beserta pembaruan
  stok serta riwayat pinjaman.
- Pengelolaan profil, status akun, opsi akademik, dan preferensi tampilan.
- Notifikasi Android melalui Firebase Cloud Messaging untuk perubahan status
  pinjaman, serta pengingat tenggat lokal yang tetap dijadwalkan di perangkat.
- Panel web Administrator dan Swagger UI pada Laravel API.

## Kebutuhan perangkat pengembangan

| Kebutuhan | Digunakan untuk |
| --- | --- |
| Flutter SDK dan Dart SDK yang sesuai `pubspec.yaml` | Semua aplikasi Flutter |
| Android Studio/Android SDK | Build dan menjalankan aplikasi Android |
| Visual Studio dengan **Desktop development with C++** | Build aplikasi Windows |
| Node.js dan npm | Supabase CLI melalui `npx` |
| PHP 8.3+, Composer, dan `pdo_pgsql` | Menjalankan Laravel API |
| Windows Terminal dan ngrok | Launcher Windows dengan tunnel publik (opsional) |
| Inno Setup 6 | Membuat installer Windows |

## Persiapan Supabase

Sebelum menjalankan aplikasi, siapkan project Supabase dan terapkan semua
migrasi secara berurutan. Migrasi terbaru mencakup audit aktivitas API, status
kondisi inventaris, tanggal rencana pinjam, pemeriksaan pengembalian, role
Dosen, dan alasan penonaktifan akun.

### 1. Hubungkan project dan terapkan migrasi

Install Node.js, lalu jalankan dari root repository:

```powershell
npx supabase --version
npx supabase login
npx supabase link --project-ref PROJECT_REFERENCE
npx supabase db push
```

Ganti `PROJECT_REFERENCE` dengan project reference dari Supabase Dashboard.
Perintah `db push` menerapkan berkas di `supabase/migrations/`; jalankan ulang
setelah ada migrasi baru. Jangan menjalankan migrasi bawaan Laravel terhadap
database Supabase.

### 2. Atur Edge Functions

Fungsi `provision-account` dan `delete-student-account` memerlukan service-role
key sebagai secret Supabase. Siapkan file sementara yang diabaikan Git:

```powershell
@'
SUPABASE_SERVICE_ROLE_KEY=PASTE_SERVICE_ROLE_KEY_HERE
'@ | Set-Content -NoNewline supabase\.env.functions

npx supabase secrets set --env-file supabase\.env.functions
npx supabase functions deploy provision-account
npx supabase functions deploy verify-student-email
npx supabase functions deploy complete-school-email-verification
npx supabase functions deploy delete-student-account
npx supabase functions deploy password-recovery-redirect
Remove-Item supabase\.env.functions
```

Ganti placeholder dengan service-role key dari Dashboard, jangan simpan file
atau key tersebut di repository, Flutter, maupun chat, dan hapus file lokal
setelah secret tersimpan. Deploy ulang `provision-account` dan
`delete-student-account` setelah perubahan terkait pengelolaan akun.

Untuk menampilkan halaman hasil verifikasi email di domain web publik,
tambahkan secret opsional `APP_WEB_URL` dengan origin HTTPS aplikasi:

```powershell
npx supabase secrets set APP_WEB_URL=https://DOMAIN-APLIKASI
```

### 3. Atur email dan login sosial

- Aktifkan provider **Email** pada **Authentication → Providers**. Untuk
  pengiriman email produksi kepada semua pengguna, atur Custom SMTP dan domain
  pengirim terverifikasi di **Authentication → SMTP Settings**. SMTP bawaan
  Supabase memiliki batas pengiriman/penerima.
- Terapkan template dari `supabase/templates/` melalui
  **Authentication → Email Templates**: `student_email_verification.html`
  untuk **Confirm signup**, `student_email_magic_link_verification.html`
  untuk **Magic Link**, dan `password_recovery.html` untuk **Reset Password**.
  Kedua template verifikasi mahasiswa harus memakai `{{ .TokenHash }}` dan
  mengarah ke Edge Function `verify-student-email` dengan tipe `signup` atau
  `magiclink`; jangan ganti dengan `{{ .ConfirmationURL }}` atau URL localhost.
  Template reset memakai Edge Function `password-recovery-redirect` agar
  pemeriksaan tautan email tidak menghabiskan token pemulihan. Jangan hapus
  placeholder/token dari template.
- Tambahkan URL web yang benar-benar dipakai pada
  **Authentication → URL Configuration → Redirect URLs**. Untuk pengujian
  lokal, gunakan origin dan port yang sesuai, misalnya
  `http://localhost:8723`. Callback aplikasi terpasang adalah
  `com.jamilalfaris.sipinjamfti://login-callback/`.
- Google dan GitHub bersifat opsional. Aktifkan provider yang diinginkan di
  Supabase, masukkan OAuth Client ID/Secret dari penyedia, lalu izinkan URL
  callback Supabase yang ditampilkan Dashboard. Untuk GitHub gunakan **OAuth
  App**, bukan GitHub App.

Rahasiakan kredensial SMTP, OAuth Client Secret, service-role key, dan
kredensial database. Jangan pernah menggunakan service-role key di aplikasi
Flutter.

### 4. Buat Administrator pertama

1. Di Supabase Dashboard, buka **Authentication → Users → Add user**. Buat
   pengguna dengan email dan password kuat yang Anda kendalikan.
2. Setelah migrasi diterapkan, buka **SQL Editor**, ganti
   `ADMIN_EMAIL_ANDA` dengan email akun tersebut, lalu jalankan:

   ```sql
   do $$
   declare
     admin_id uuid;
   begin
     select id into admin_id
     from auth.users
     where lower(email) = lower('ADMIN_EMAIL_ANDA');

     if admin_id is null then
       raise exception 'Akun administrator tidak ditemukan.';
     end if;

     update auth.users
     set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
         || jsonb_build_object('role', 'admin')
     where id = admin_id;

     update public.profiles
     set role = 'admin'
     where id = admin_id;
   end
   $$;
   ```

3. Keluar lalu login kembali agar sesi memuat role Administrator. Setelah itu,
   akun pengguna lain dikelola dari aplikasi.

## Menyiapkan Laravel API

Laravel diperlukan untuk Flutter Web, iOS, macOS, Linux, dan panel Administrator.
Persyaratan backend: **PHP 8.3+**, Composer, ekstensi PHP `pdo_pgsql`, dan akses
ke PostgreSQL Supabase.

### Konfigurasi lokal

Dari PowerShell:

```powershell
Set-Location backend
if (!(Test-Path .env)) { Copy-Item .env.example .env }
composer install
php artisan key:generate
```

Isi `backend/.env` dengan nilai koneksi **Session Pooler** dari Supabase
Dashboard → **Project Settings → Database → Connect**:

- `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`, dan
  `DB_SSLMODE=require`.
- `SUPABASE_URL` serta `SUPABASE_JWKS_URL` dari project yang sama.
- Jika project masih menggunakan signing key HS256, isi
  `SUPABASE_JWT_SECRET` hanya di environment Laravel.
- `API_ACTIVITY_AUDIT_ENABLED` tetap `false` kecuali migrasi audit telah
  diterapkan dan audit memang ingin diaktifkan.

Jalankan server dari folder `backend`:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Pastikan health check mengembalikan `{"status":"ok"}`:
`http://localhost:8000/api/health`. Health check memeriksa koneksi PostgreSQL
dan prasyarat skema Supabase. Jangan membagikan isi `.env` atau menjalankan
migrasi Laravel bawaan ke database Supabase.

### Launcher Windows dan ngrok

Klik dua kali `Start SiPinjam FTI API.bat` dari root project. Launcher membuka
dua tab Windows Terminal: server API dan tunnel ngrok. Persyaratan tambahan:
Windows Terminal, ngrok terpasang di `PATH`, dan agent ngrok sudah
diautentikasi:

```powershell
ngrok config add-authtoken TOKEN_NGROK_ANDA
```

Simpan token hanya pada konfigurasi lokal ngrok. Launcher menunggu halaman
`/admin` merespons sebelum menjalankan `ngrok http 8000`, lalu membuka URL
publik tunnel langsung ke `/admin` jika dashboard lokal ngrok tersedia. Jika
browser tidak terbuka otomatis, salin URL HTTPS pada baris **Forwarding** dan
tambahkan `/admin`. `/api/health` tersedia untuk memeriksa kesiapan API dan
database.
Ngrok versi gratis dapat menampilkan halaman konfirmasi **Visit Site** pada
kunjungan pertama.

Launcher memeriksa konfigurasi, dependency Laravel, dan driver PostgreSQL.
Tunnel dapat dibuka saat halaman tersedia meskipun health check database belum
berhasil; fitur API yang memakai database tetap memerlukan health check yang OK.
Jika berkas DLL `pdo_pgsql` tersedia tetapi ekstensi
belum aktif, launcher mencoba memuatnya melalui konfigurasi sementara. Biarkan
kedua tab tetap terbuka selama tunnel dipakai; hentikan server dengan `Ctrl+C`.
Jika port 8000 sudah terpakai, launcher menggunakan server yang ada bila
halaman `/admin` merespons.

Untuk menjalankan server API saja dari VS Code, gunakan task
**Start Laravel API**. Task tersebut tidak membuka ngrok.

## Menjalankan aplikasi Flutter

Dari root repository, pasang dependency:

```powershell
flutter pub get
```

### Flutter Web

Web memerlukan Laravel API. Jalankan API lokal atau gunakan base URL API
produksi. URL harus menyertakan `/api/v1`:

```powershell
flutter run -d chrome `
  --web-port=8723 `
  --dart-define=LARAVEL_API_URL=http://localhost:8000/api/v1 `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Ganti nilai Supabase dengan milik project Anda. `LARAVEL_API_URL` untuk
produksi harus memakai HTTPS. Tambahkan origin web lokal yang digunakan ke
`FRONTEND_ORIGINS` pada backend dan Redirect URLs di Supabase.

### Android

Android memakai Supabase langsung, tanpa Laravel API:

```powershell
flutter devices
flutter run -d ANDROID_DEVICE_ID `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY `
  --dart-define=FIREBASE_ANDROID_API_KEY=FIREBASE_API_KEY `
  --dart-define=FIREBASE_ANDROID_APP_ID=FIREBASE_APP_ID `
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=FIREBASE_SENDER_ID `
  --dart-define=FIREBASE_PROJECT_ID=FIREBASE_PROJECT_ID
```

Ganti `ANDROID_DEVICE_ID` dengan ID perangkat dari `flutter devices`.
`SUPABASE_URL` dan publishable key juga memiliki nilai default di aplikasi;
tentukan `--dart-define` jika menggunakan project lain. Empat nilai Firebase
di atas berasal dari aplikasi Android Firebase yang package ID-nya
`com.jamilalfaris.sipinjamfti`.

### Mengaktifkan push notification Android

Notifikasi perubahan status memerlukan Firebase Cloud Messaging dan Edge
Function Supabase. Pengingat tenggat yang dijadwalkan di ponsel tetap memakai
notifikasi lokal Android.

1. Buat atau pilih project Firebase, tambahkan aplikasi Android dengan package
   ID `com.jamilalfaris.sipinjamfti`, lalu aktifkan Firebase Cloud Messaging.
   Catat API key, Firebase App ID, Sender ID, dan Project ID dari konfigurasi
   aplikasi Android. Nilai tersebut adalah konfigurasi klien, bukan kredensial
   server.
2. Deploy Edge Function dan atur secret server. Buat nilai acak panjang untuk
   `PUSH_WEBHOOK_SECRET`; gunakan nilai yang sama di Supabase Edge Function
   Secrets dan Supabase Vault. Tambahkan `FIREBASE_PROJECT_ID`,
   `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY`, dan
   `PUSH_WEBHOOK_SECRET` pada **Supabase Dashboard → Edge Functions → Secrets**.
   `FIREBASE_CLIENT_EMAIL` dan `FIREBASE_PRIVATE_KEY` berasal dari service
   account yang memiliki izin mengirim FCM. Jangan menyimpan private key di
   aplikasi atau repository.
3. Di Supabase SQL Editor, simpan URL dan rahasia webhook di Vault. Ganti URL
   project dan placeholder rahasia dengan nilai milik Anda:

   ```sql
   select vault.create_secret(
     'https://PROJECT_REFERENCE.supabase.co/functions/v1/send-loan-push',
     'push_function_url'
   );
   select vault.create_secret('PUSH_WEBHOOK_SECRET_VALUE', 'push_webhook_secret');
   ```

4. Dari root repository, deploy function dan terapkan migrasi:

   ```powershell
   npx supabase functions deploy send-loan-push --no-verify-jwt
   npx supabase db push
   ```

5. Build ulang aplikasi dengan empat `--dart-define=FIREBASE_...` di atas.
   Pasang APK terbaru, masuk ke akun, dan izinkan notifikasi ketika Android
   memintanya. Token perangkat akan terikat ke akun yang sedang masuk; token
   dilepas ketika pengguna keluar.

Push dikirim untuk pengajuan baru dan setiap perubahan status. Android 13 ke
atas memerlukan izin notifikasi; tampilan di lock screen juga mengikuti izin
notifikasi serta pengaturan privasi lock screen perangkat. Jika aplikasi
dihentikan paksa dari pengaturan Android, buka kembali aplikasi agar Android
mengizinkan FCM bekerja lagi. Firebase Cloud Messaging memerlukan Android 7.0
atau lebih baru dengan Google Play services.

### Windows desktop

Windows menggunakan Supabase secara langsung. Diperlukan Visual Studio dengan
workload **Desktop development with C++**:

```powershell
flutter run -d windows `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

## Build dan distribusi

### Android APK

Build APK split untuk perangkat Android 32-bit dan 64-bit:

```powershell
flutter build apk --release --split-per-abi `
  --target-platform android-arm,android-arm64 `
  --dart-define=FIREBASE_ANDROID_API_KEY=FIREBASE_API_KEY `
  --dart-define=FIREBASE_ANDROID_APP_ID=FIREBASE_APP_ID `
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=FIREBASE_SENDER_ID `
  --dart-define=FIREBASE_PROJECT_ID=FIREBASE_PROJECT_ID
```

APK berada di `build/app/outputs/flutter-apk/`. `app-arm64-v8a-release.apk`
ditujukan ke mayoritas perangkat modern; `app-armeabi-v7a-release.apk` untuk
perangkat 32-bit. Konfigurasi release repository saat ini menandatangani APK
dengan debug key, jadi hasil ini untuk pengujian/pemasangan langsung, bukan
rilis Play Store. Siapkan signing key produksi sebelum distribusi dan simpan
backup-nya dengan aman.

### Windows

Build aplikasi desktop:

```powershell
flutter build windows --release
```

Executable dan file pendukung berada di
`build\windows\x64\runner\Release\`. Untuk membuat installer Windows x64,
pasang Inno Setup 6 lalu jalankan:

```powershell
winget install --id JRSoftware.InnoSetup --exact
.\windows\installer\build_installer.ps1
```

Script membangun aplikasi, mengunduh Microsoft Visual C++ Runtime x64, lalu
mengemas semuanya ke satu file
`build\installer\SiPinjamFTI-Windows-Setup-1.0.5.exe`. File ini memasang
aplikasi beserta runtime, shortcut, dan uninstaller. Setelah installer berhasil
dibuat, skrip menghapus hasil build Windows sementara agar folder distribusi
hanya berisi satu file `.exe`.

## Deploy API ke Render

`render.yaml` adalah Blueprint Laravel API, bukan deployment aplikasi Flutter.
Sebelum membuat Blueprint, push perubahan yang akan digunakan ke branch GitHub.
Di Render Dashboard, buat Blueprint dari repository dan pilih `render.yaml`.

Isi secret yang diminta:

- `DB_URL`: connection URI PostgreSQL Supabase yang dapat diakses Render.
- `APP_KEY`: hasil `php artisan key:generate --show` dari folder `backend`.

Pastikan `SUPABASE_URL` dan `SUPABASE_JWKS_URL` pada Blueprint menunjuk ke
project yang sama dengan database dan Flutter. Migrasi Supabase harus sudah
diterapkan sebelum API digunakan. Jangan memasukkan kredensial ke repository.

Setelah layanan **Live**, periksa
`https://NAMA-LAYANAN.onrender.com/api/health`, kemudian jalankan Flutter Web
dengan `--dart-define=LARAVEL_API_URL=https://NAMA-LAYANAN.onrender.com/api/v1`.
Layanan gratis Render dapat tidur saat tidak aktif sehingga request pertama
mungkin membutuhkan waktu untuk membangunkan layanan.

## Audit dan dokumentasi API

Panel Administrator tersedia di `http://localhost:8000/admin`. Swagger UI ada
di `http://localhost:8000/api/docs`; dokumentasi spesifikasi
`/api/openapi.json` hanya dapat diakses Administrator.

Audit aktivitas API bersifat opsional. Terapkan migrasi
`supabase/migrations/20261129000000_api_activity_audit.sql`, lalu atur
`API_ACTIVITY_AUDIT_ENABLED=true` pada environment Laravel. Audit mencatat
mutasi yang melewati Laravel beserta aktor, route, hasil, status, dan waktu;
body request, password, token, dan IP tidak disimpan. Auth, Storage, Edge
Functions, serta operasi Android/Windows yang langsung ke Supabase tidak
tercakup. Jangan aktifkan flag sebelum tabel audit tersedia.

## Keamanan dan konfigurasi

- Publishable key memang digunakan oleh aplikasi klien, tetapi bukan pengganti
  RLS. Jangan menonaktifkan policy atau memasukkan `service_role` key ke Flutter.
- Password database, JWT secret, SMTP credential, OAuth Client Secret, dan
  ngrok authtoken tidak boleh di-commit atau dikirim melalui chat.
- Simpan konfigurasi server di `backend/.env` atau secret manager. Jangan
  mengunggahnya ke hosting frontend.
- Gunakan Custom SMTP untuk email produksi. Keberhasilan pengiriman dan inbox
  tujuan bergantung pada konfigurasi serta reputasi penyedia email.
- Website statis pada `online-website/` berdiri terpisah dari aplikasi Flutter
  dan belum menggunakan backend Supabase ini.

## Validasi lokal

Jalankan pemeriksaan dari root project:

```powershell
flutter analyze
flutter test
flutter build web
```

Untuk menguji Laravel:

```powershell
Set-Location backend
composer test
```
