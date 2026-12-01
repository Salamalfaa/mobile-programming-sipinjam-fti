# SiPinjam FTI UNHASY

Aplikasi peminjaman inventaris FTI UNHASY menggunakan Flutter dan Supabase
untuk Auth, PostgreSQL, Realtime, Storage, serta Edge Functions. Aplikasi
Android dan desktop Windows berkomunikasi langsung dengan Supabase
menggunakan publishable key, RLS, dan RPC yang dibatasi role; Laravel REST API
tidak diperlukan untuk kedua aplikasi tersebut. Flutter Web dan platform lain
yang diarahkan ke Laravel menggunakan REST API dengan token sesi Supabase
sebagai Bearer token. Kredensial database dan JWT secret hanya berada di
environment server Laravel.

Password diverifikasi oleh Supabase Auth. Operasi profil, inventaris, opsi
akademik, status akun, dan peminjaman pada Android menggunakan Supabase secara
langsung; Edge Functions menangani pembuatan serta penghapusan akun, dan
Supabase Storage menyimpan foto profil, KTM, dan gambar inventaris. Supabase
RLS/RPC tetap membatasi akses berdasarkan sesi dan role.

Setelah login, aplikasi Android dan Windows membaca profil dari tabel
`profiles` yang dilindungi RLS. Flutter Web mengambil profil melalui Laravel
`GET /api/v1/me`. Role `admin` membuka dashboard Administrator, role `mhs`
membuka dashboard Mahasiswa, dan role `dosen` membuka dashboard Dosen.
Pendaftaran mandiri hanya membuat akun Mahasiswa; akun Dosen dibuat oleh
Administrator dari menu Pengelolaan Akun. Jika
konfirmasi email Supabase diaktifkan dan pendaftaran belum menghasilkan sesi,
pengguna harus mengonfirmasi email lalu login sebelum dashboard dapat dibuka.

Terapkan semua migrasi schema Supabase secara berurutan sebelum memakai fitur
aplikasi langsung. Migrasi terbaru menambahkan status kondisi barang
(`20261129000001_inventory_condition_status.sql`), tanggal rencana pinjam
(`20261129000002_loan_schedule_dates.sql`), pemeriksaan pengembalian
(`20261129000003_loan_return_inspection.sql`), serta role dan alur peminjaman
Dosen (`20261129000004_dosen_accounts_and_loans.sql`).
Publishable key berada di Flutter dan tidak menggantikan kebijakan RLS.
Laravel dan koneksi PostgreSQL untuk desktop dijelaskan pada bagian setup lokal.

Pada halaman inventaris, Administrator dapat mencari dan menyaring kategori
serta kondisi, menambah kategori baru, memperbarui foto dan jumlah stok, dan
mencatat kondisi barang (`baik`, `perlu_diperiksa`, atau `perlu_perbaikan`).
Mahasiswa dapat mencari inventaris berdasarkan nama, kode, dan kategori,
menyaring kategori serta stok tersedia/habis, dan membuka detail yang berisi
foto, kondisi, jumlah unit, durasi, serta catatan pengembalian. Sebelum
memindai QR barang, mahasiswa memilih tanggal rencana penggunaan dan
pengembalian; jadwal ini ikut ditampilkan pada pengajuan untuk ditinjau
Administrator. Tanggal rencana tidak menggantikan tenggat aktual: timer
peminjaman tetap dimulai setelah QR serah-terima dipindai dan mengikuti durasi
yang ditetapkan Administrator. Status kondisi bersifat informatif; aturan stok
dan persetujuan peminjaman tetap mengikuti alur QR yang sudah ada.
Saat menerima barang, Administrator mencatat kondisi dan catatan pemeriksaan.
Hasilnya tersimpan di riwayat pinjaman untuk Mahasiswa serta memperbarui
kondisi inventaris dan stok yang ditampilkan bersama oleh kedua role.

## Audit aktivitas Laravel

Administrator dapat melihat `GET /api/v1/audit-logs` melalui Swagger UI di
`/api/docs`. Endpoint memerlukan token sesi Supabase dengan role `admin` dan
mendukung filter `actor_id`, `route`, `outcome`, serta pagination `page` dan
`per_page`.

Audit hanya mencatat operasi perubahan (`POST`, `PUT`, `PATCH`, `DELETE`) yang
melewati Laravel setelah autentikasi Supabase: identitas/role aktor, metode dan
template route, UUID resource jika ada, hasil, status HTTP, dan waktu. Body
request, password, token, serta IP tidak disimpan. Polling `presence` dan
pengambilan notifikasi aktivasi dikecualikan. Login/Auth, Storage, Edge
Functions, serta operasi data Android yang langsung menuju Supabase tidak
tercatat oleh Laravel; ini bukan audit seluruh aktivitas aplikasi.

Audit dinonaktifkan secara default agar mutasi API tetap berjalan sebelum
database disiapkan. Migrasi tambahannya adalah
`supabase/migrations/20261129000000_api_activity_audit.sql`; setelah migrasi
diterapkan ke Supabase, aktifkan `API_ACTIVITY_AUDIT_ENABLED=true` pada
environment Laravel dan restart/reload konfigurasi Laravel. Jangan aktifkan
flag sebelum tabel `public.audit_logs` tersedia. Migrasi tidak diterapkan ke
project Supabase online secara otomatis.

## Membuat project Supabase

1. Buat project Supabase dengan nama `inventoryfti` di
   [Supabase Dashboard](https://supabase.com/dashboard). Supabase menetapkan
   project reference unik secara otomatis.
2. Dari **Project Settings → API**, salin Project URL dan publishable key
   (atau legacy anon key). Jangan pernah memakai `service_role` key di aplikasi.
3. Tautkan repository GitHub melalui **Project Settings → Integrations →
   GitHub** setelah project dibuat. Pastikan repository lokal ini sudah di-push
   ke repository GitHub yang benar; jika belum, buat repository GitHub lalu
   push branch project ini.
4. Buka terminal PowerShell dari folder project ini. `npx` akan mengunduh
   Supabase CLI jika belum tersedia, lalu autentikasi dan hubungkan project:

   ```powershell
   npx supabase --version
   npx supabase login
   npx supabase link --project-ref PROJECT_REFERENCE
   ```

5. Terapkan schema PostgreSQL, RLS, dan storage bucket/policies ke project
   online. Migrasi juga menjaga publikasi Supabase Realtime, meski pembaruan
   data aplikasi kini diambil melalui Laravel API:

   ```powershell
   npx supabase db push
   ```

6. Simpan service-role key secara lokal di `supabase\.env.functions` (file
   `.env.*` diabaikan Git), lalu kirim sebagai secret dan deploy Edge Functions:

   ```powershell
   notepad.exe supabase\.env.functions
   ```

   Isi dan simpan file dengan satu baris berikut, ganti placeholder dengan
   service-role key dari **Project Settings → API**:

   ```text
   SUPABASE_SERVICE_ROLE_KEY=PASTE_SERVICE_ROLE_KEY_HERE
   ```

   Lanjutkan di terminal:

   ```powershell
   npx supabase secrets set --env-file supabase\.env.functions
   npx supabase functions deploy provision-account
   npx supabase functions deploy verify-student-email
   npx supabase functions deploy complete-school-email-verification
   npx supabase functions deploy delete-student-account
   Remove-Item supabase\.env.functions
   ```

   Simpan service-role key hanya di secret Supabase; jangan masukkan ke kode,
   repository, Flutter `--dart-define`, atau chat.
7. Aktifkan Email pada **Authentication → Providers**. Atur SMTP untuk email
   autentikasi produksi dan pastikan URL redirect aplikasi diizinkan pada
   **Authentication → URL Configuration**. Template email reset bermerek
   SiPinjam tersedia di `supabase/templates/password_recovery.html` dengan
   subject **Atur ulang kata sandi SiPinjam FTI**, penjelasan keamanan, serta
   tombol **Atur Ulang Kata Sandi**. Terapkan subject dan isi HTML tersebut
   pada **Authentication → Email Templates → Reset Password** di Dashboard;
   pertahankan placeholder `{{ .ConfirmationURL }}` agar tombol membuka alur
   reset aplikasi. `supabase/config.toml` juga menunjuk ke template tersebut
   untuk penggunaan konfigurasi Supabase lokal. Nama pengirim dan tampilan
   notifikasi inbox Gmail ditentukan oleh pengaturan email/Gmail, bukan oleh
   aplikasi. Untuk mengirim reset ke alamat Gmail masing-masing pengguna,
   siapkan **Custom SMTP** di **Authentication → SMTP Settings**:
   - Gunakan SMTP dari penyedia email transaksional (atau SMTP domain
     organisasi), lalu aktifkan Custom SMTP dan isi host, port, metode
     keamanan, username, dan password sesuai petunjuk penyedia.
   - Atur sender name menjadi `SiPinjam FTI` dan sender email ke alamat/domain
     yang telah diverifikasi oleh penyedia. Selesaikan verifikasi domain serta
     SPF/DKIM yang diminta penyedia. Alamat pengirim harus diizinkan oleh
     layanan SMTP.
   - Simpan kredensial hanya di Dashboard/secret manager; jangan masukkan ke
     source code, file konfigurasi yang di-commit, atau `--dart-define`.
   - Pada **Authentication → URL Configuration**, jadikan URL web produksi
     sebagai **Site URL** dan tambahkan URL yang benar-benar dipakai sebagai
     **Redirect URL**. Untuk web lokal, izinkan origin beserta port-nya,
     misalnya `http://localhost:8723`; origin port acak tidak akan cocok.

   Gmail adalah alamat penerima, bukan SMTP pengirim. SMTP bawaan Supabase
   memiliki batas kirim dan penerima sehingga bukan pilihan untuk email Gmail
   semua pengguna. Uji dari **Lupa kata sandi?** setelah konfigurasi, lalu
   periksa **Authentication → Logs**, log pengiriman di penyedia SMTP, folder
   Spam, dan email akun yang dimasukkan. Aplikasi tidak dapat mengirim email
   jika SMTP/pengirim belum dikonfigurasi atau penyedia menolak pesan.
8. Untuk login Google, aktifkan **Google** pada **Authentication → Sign In /
   Providers** di Supabase, masukkan Client ID dan Client Secret dari Google
   OAuth, lalu gunakan callback Supabase yang ditampilkan Dashboard pada
   konfigurasi OAuth Google. Untuk login GitHub, buat **OAuth App** (bukan
   GitHub App) di **Settings → Developer settings → OAuth Apps → New OAuth App**:
   - **Application name:** `SiPinjam FTI`.
   - **Homepage URL:** alamat aplikasi. Untuk menjalankan konfigurasi lokal
     dengan perintah run di bawah, gunakan `http://localhost:8723`. Ganti
     dengan URL domain aplikasi setelah dipublikasikan.
   - Di Supabase Dashboard buka **Authentication → Sign In / Providers →
     GitHub**, aktifkan provider, lalu salin **Callback URL (for OAuth)** yang
     tampil di sana. **Authorization callback URL** pada GitHub OAuth App
     harus berisi callback Supabase ini, biasanya
     `https://dgjvxojxtrmgdziitvae.supabase.co/auth/v1/callback` untuk project
     yang dikonfigurasi pada workspace ini. Gunakan nilai aktual dari
     Dashboard jika project URL Anda berbeda. Buat OAuth App, lalu salin
     **Client ID** dan buat/catat **Client Secret** (secret hanya ditampilkan
     oleh GitHub saat dibuat).
   - Masukkan Client ID dan Client Secret ke provider GitHub di Supabase,
     pastikan provider aktif dan simpan. Pada **Authentication → URL
     Configuration → Redirect URLs**, izinkan origin aplikasi yang benar:
     `http://localhost:3000` jika aplikasi dibuka di port 3000, atau
     `http://localhost:8723` jika dijalankan di port 8723. Skema, host, dan
     port harus cocok dengan alamat browser; tambahkan URL produksi setelah
     deploy. Untuk Android/iOS, izinkan
     `com.jamilalfaris.sipinjamfti://login-callback/` untuk Android, iOS, dan
     Windows. Windows mendaftarkan skema callback untuk pengguna saat aplikasi
     dijalankan; jangan menghapus pendaftaran protokol tersebut. Redirect ini
     juga dipakai oleh tautan reset kata sandi. URL callback Supabase pada
     Google/GitHub berbeda dari URL aplikasi tersebut.
   - Jalankan `flutter run -d chrome --web-port 8723`. Error
     `Unsupported provider: provider is not enabled` berarti provider sosial
     yang dipilih belum diaktifkan pada project Supabase yang dipakai aplikasi.
     Jika callback menampilkan `flow_state_already_used`, jangan muat ulang
     atau gunakan kembali URL callback tersebut; kembali ke origin aplikasi,
     pastikan hanya ada satu proses login aktif, lalu mulai otorisasi GitHub
     baru. Pastikan origin yang diizinkan sama persis dengan alamat aplikasi
     yang digunakan. Tombol Google mengirim `provider=google`; tombol GitHub
     mengirim `provider=github`.
9. Mahasiswa dapat masuk dengan Google, GitHub, atau email dan kata sandi, lalu
   menghubungkan email mahasiswa resmi `@mhs.unhasy.ac.id` dari menu Profil.
   Supabase mengirim tautan verifikasi. Jika muncul `unexpected_failure` atau
   `Error sending confirmation email`, Auth gagal mengirim email—aplikasi
   belum dapat memperbaikinya sendiri. Di Dashboard Supabase:
   - Pastikan **Authentication → Providers → Email** aktif.
   - Buka **Authentication → SMTP Settings**, aktifkan **Custom SMTP**, lalu
     isi host, port, username, dan password dari penyedia email transaksional.
     Gunakan alamat pengirim yang telah diverifikasi oleh penyedia; verifikasi
     domain pengirim (termasuk SPF/DKIM) jika diminta.
     Gunakan sender name `SiPinjam FTI` dan alamat pengirim dari domain yang
     sudah diautentikasi oleh penyedia. Tambahkan SPF, DKIM, dan DMARC sesuai
     instruksi penyedia; Gmail menentukan sendiri apakah email masuk Inbox atau
     Spam, jadi nama dan template saja tidak dapat menjamin Inbox.
   - SMTP bawaan Supabase memiliki batas kirim dan hanya mengizinkan penerima
     tertentu, sehingga biasanya tidak dapat mengirim ke email mahasiswa umum.
     Setelah Custom SMTP siap, coba kirim verifikasi lagi dari Profil.
   - Pada **Authentication → Email Templates → Confirm signup**, terapkan
     subject dan template `supabase/templates/student_email_verification.html`.
     Pada **Magic Link**, terapkan
     `supabase/templates/student_email_magic_link_verification.html`. Kedua
     tautan harus memakai `{{ .TokenHash }}` dan menuju Edge Function
     `verify-student-email` dengan tipe masing-masing (`signup` atau
     `magiclink`); jangan gunakan `{{ .ConfirmationURL }}` atau redirect
     `localhost`. Supabase dapat memakai salah satu template tergantung apakah
     alamat kampus sudah pernah memiliki akun Auth sementara.

   Periksa **Authentication → Logs** jika pengiriman masih gagal. Tautan
   **Verifikasi Email Mahasiswa** memverifikasi alamat dan memperbarui database
   langsung tanpa meminta login mahasiswa. Endpoint mengalihkan ke
   `web/email-verification-result.html` pada domain web publik aplikasi jika
   secret Edge Function `APP_WEB_URL` diatur ke origin HTTPS domain tersebut.
   Halaman menampilkan hasil verifikasi dan membuka aplikasi terpasang.
   Tanpa secret itu, endpoint membuka aplikasi langsung melalui
   `com.jamilalfaris.sipinjamfti://login-callback/`.
   `localhost:3000` tidak boleh muncul pada tautan konfirmasi ini. Email login
   utama tidak berubah. Jika aplikasi sedang terbuka, status verifikasi
   diperbarui melalui polling Laravel API tanpa logout. Daftar pinjaman dan pengajuan
   peminjaman dikunci
   sebelum email terverifikasi. Administrator maupun mahasiswa dapat meminta
   reset kata sandi dari halaman masuk dengan memasukkan email yang terdaftar
   pada akun tersebut. Tombol email memakai HTTPS Edge Function
   `password-recovery-redirect`, yang mengalihkan ke callback aplikasi dengan
   token sekali pakai tanpa memverifikasinya saat tautan email diperiksa oleh
   Gmail/Outlook. Terapkan template
   `supabase/templates/password_recovery.html` dan deploy fungsi tersebut ke
   project Supabase. Minta reset dari aplikasi terpasang, lalu buka email pada
   perangkat yang sama. Pilih **Buka SiPinjamFTI** pada popup browser; aplikasi
   memverifikasi token, menampilkan form password baru dan konfirmasi, lalu
   masuk ke dashboard sesuai role setelah disimpan. Di Windows, jalankan versi
   terbaru aplikasi setidaknya sekali agar callback skema terdaftar. Minta
   email reset baru setelah template disimpan.
   Respons aplikasi dibuat sama untuk email yang ada maupun yang tidak
   terdaftar agar keberadaan akun tidak dapat ditebak. Saat disimpan, Flutter
   memperbarui kata sandi melalui Supabase Auth `updateUser` untuk akun yang
   memiliki sesi recovery, mempertahankan sesi tersebut, lalu membuka dashboard
   sesuai role profil Supabase. Alur ini memerlukan SMTP email Auth yang aktif
   dan URL redirect aplikasi yang diizinkan di Supabase.
   Dari menu Profil, administrator dan mahasiswa yang sudah masuk juga dapat
   mengganti kata sandi dengan memasukkan kata sandi baru dan konfirmasinya.
   Perubahan dikirim melalui Supabase Auth pada sesi aktif; akun OAuth dapat
   menetapkan kata sandi tanpa harus memiliki kata sandi lama.
   Untuk status kehadiran administrator pada menu Akun, terapkan migrasi
   `20261025000005_account_presence.sql`. Aplikasi memperbarui `last_seen_at`
   melalui RPC yang hanya dapat memperbarui profil milik sesi tersebut.
   Administrator ditampilkan **ONLINE** jika aktivitas tercatat dalam dua
   menit terakhir; selain itu ditampilkan **OFFLINE** beserta waktu terakhir
   online. Migrasi otomatis ikut diterapkan saat menjalankan `supabase db push`.
10. Buat akun administrator pertama dari **Authentication → Users → Add
    user** di Supabase Dashboard. Masukkan nama, email administrator yang
    benar-benar Anda kuasai, dan kata sandi kuat yang unik. Konfirmasikan email
    jika Dashboard menawarkan pilihan tersebut. Jangan gunakan kredensial demo
    atau simpan kata sandi akun di README/repository.
11. Buka **SQL Editor → New query** di Dashboard. Ganti
    `ADMIN_EMAIL_ANDA` dengan email administrator pada langkah sebelumnya,
    lalu jalankan query berikut untuk menetapkan role di Auth dan profil:

    ```sql
    do $$
    declare
      admin_id uuid;
    begin
      select id into admin_id
      from auth.users
      where lower(email) = lower('ADMIN_EMAIL_ANDA');

      if admin_id is null then
        raise exception 'Akun administrator tidak ditemukan. Periksa email dan buat akun terlebih dahulu.';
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

   Pastikan query selesai tanpa error. Keluar dari aplikasi, lalu login sebagai
   administrator menggunakan email dan kata sandi yang baru dibuat. Login
   ulang diperlukan agar sesi/JWT memuat role administrator.
12. Jalankan aplikasi dengan URL dan publishable key project Anda seperti pada
    bagian **Menjalankan Flutter**, lalu login sebagai administrator. Buka
    **Pengelolaan Akun → Buat akun**. Isi nama dan email, buat kata sandi kuat
    yang unik (minimal 8 karakter), pilih role **Mahasiswa**, **Dosen**, atau
    **Administrator**, lalu pilih **Buat akun**. Akun Dosen tidak dapat
    mendaftar sendiri; Administrator dapat melengkapi nama, alamat, foto profil,
    serta NIDN/NIP bila tersedia.
    KTM dan verifikasi email kampus hanya diperlukan untuk Mahasiswa. Dosen
    tetap dapat mengajukan peminjaman dan mengonfirmasi serah-terima melalui
    QR. Berikan kredensial awal kepada pengguna secara aman dan terpisah dari
    repository/chat. Mahasiswa dapat memakai **Lupa kata
    sandi?** untuk menetapkan kata sandi baru jika SMTP reset sudah dikonfigurasi.
    Setelah login, mahasiswa melengkapi profil dan menautkan email kampus
    `@mhs.unhasy.ac.id` dari menu Profil untuk membuka fitur peminjaman. Program
    studi, angkatan/semester, dan kode kelas dipilih dari opsi aktif yang
    disediakan Administrator.

    Sebagai alternatif, mahasiswa dapat mendaftar sendiri dari tab **Daftar
    Mahasiswa** atau masuk dengan GitHub. Pendaftaran email mungkin memerlukan
    konfirmasi email sesuai pengaturan Auth. Pembuatan dan perubahan role
    Administrator selanjutnya hanya boleh dilakukan dari akun administrator
    melalui **Pengelolaan Akun**.

## Menyiapkan Laravel API

Di folder `backend`, siapkan file environment dan dependency Laravel. Pastikan
PHP yang dipakai Laravel memiliki ekstensi `pdo_pgsql` aktif agar dapat
terhubung ke PostgreSQL Supabase:

```powershell
if (!(Test-Path .env)) { Copy-Item .env.example .env }
composer install
php artisan key:generate
```

Isi `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`, dan
`DB_SSLMODE=require` memakai nilai **Session Pooler** dari Supabase Dashboard
→ **Project Settings → Database → Connect**. Gunakan Session Pooler untuk
host yang tidak mendukung koneksi IPv6 langsung. Isi `SUPABASE_URL` dan
`SUPABASE_JWKS_URL` untuk project yang sama. Jika project memakai JWT lama
HS256, isi `SUPABASE_JWT_SECRET` di environment server Laravel. Jangan taruh
password database atau JWT secret pada Flutter. Jalankan migrasi schema lewat
Supabase CLI; jangan jalankan migrasi bawaan Laravel pada database Supabase.
Laravel mengotorisasi operasi API dari token dan role profil; koneksi database
server dapat melewati RLS, jadi kredensialnya hanya boleh berada di server.

Mulai API dari folder `backend` setelah ekstensi `pdo_pgsql` aktif pada PHP:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Di Windows, server juga dapat dinyalakan dengan klik dua kali file
`Start SiPinjam FTI API.bat` di folder utama project. File tersebut memeriksa
konfigurasi, dependency, dan koneksi API ke database sebelum membuka `/admin`.
Launcher memakai Windows Terminal untuk membuka satu jendela dengan dua tab:
tab API dan tab ngrok. Tab ngrok menunggu health check API berhasil, lalu
menjalankan `ngrok http 8000`. URL HTTPS publik ditampilkan pada baris
**Forwarding** di tab ngrok; biarkan kedua tab tetap terbuka selama API
diakses. URL publik tanpa path akan dialihkan otomatis ke `/admin`, bukan ke
halaman bawaan Laravel. Gunakan `/api/health` pada URL publik untuk memeriksa
API. Pada kunjungan pertama, ngrok gratis mungkin menampilkan peringatan
**Visit Site**; lanjutkan sekali untuk membuka portal. Aset CSS dan JavaScript
portal dimuat dari host yang sama agar bisa digunakan melalui HTTPS ngrok.
Windows Terminal harus terpasang agar launcher dapat membuka kedua tab.
Jika `pdo_pgsql` belum aktif, file batch memuat DLL yang tersedia melalui
konfigurasi PHP sementara yang diwariskan oleh proses server Laravel; ini
menghindari driver hanya aktif pada proses induk tetapi hilang pada worker
server. Health check memastikan koneksi PostgreSQL, kolom dan RPC dari migrasi
terbaru, serta bucket Storage Supabase tersedia sebelum portal admin dibuka.
Biarkan jendela terminalnya terbuka dan tekan `Ctrl+C` untuk
menghentikan API. Jika port 8000 sudah digunakan, file hanya membuka portal
admin bila health check API dan database berhasil. Jika tidak sehat, tutup
jendela server Laravel lama lalu jalankan file batch kembali.

Sebelum pertama kali memakai tunnel, instal ngrok dan autentikasi agent dari
PowerShell menggunakan authtoken baru:

```powershell
ngrok config add-authtoken <TOKEN_NGROK_BARU>
```

Ganti placeholder dengan token baru dari dashboard ngrok. Simpan token hanya
di konfigurasi lokal ngrok, jangan di repository atau file project. Jika token
pernah dibagikan, cabut token tersebut dan buat yang baru sebelum digunakan.

## Dokumentasi Swagger khusus Administrator

Buka `http://localhost:8000/admin`, login memakai akun Administrator Supabase,
lalu pilih menu **REST API** untuk memakai Swagger pada sesi yang sama dengan
panel visual. Spesifikasi `/api/openapi.json` tetap dilindungi Laravel. Halaman
Swagger mandiri juga tersedia di `http://localhost:8000/api/docs`; login di
halaman mandiri tersebut terpisah dari sesi `/admin`.

Sesi browser admin tetap terpisah dari sesi Flutter. Access token panel hanya
disimpan di memori halaman dan tidak disimpan permanen.

## Panel web visual Administrator

Buka `http://localhost:8000/admin` untuk panel web dengan menu Beranda,
Kelola Barang, Pinjaman, Akun, dan Profil. Login menggunakan akun
Administrator Supabase. Panel memverifikasi role melalui `GET /api/v1/me`;
semua data dan perubahan tetap dikirim ke Laravel dengan Bearer token, dan
otorisasi tetap diperiksa oleh API. Endpoint mahasiswa tidak dikunci ulang
sehingga aplikasi Flutter mahasiswa tetap dapat digunakan.

Panel mendukung ringkasan, tambah/ubah/nonaktifkan barang, melihat pinjaman,
mengubah catatan, menolak pengajuan, mencatat pengembalian, menghapus riwayat
selesai/ditolak, mengatur status akun mahasiswa, dan memperbarui nama/alamat
profil administrator. Persetujuan yang menampilkan QR, pembuatan akun, dan
unggah foto tetap dilakukan dari aplikasi Flutter karena alur tersebut belum
disediakan oleh endpoint Laravel. Swagger tetap tersedia terpisah di
`/api/docs`.

## Batasan InfinityFree Free untuk Laravel API

Akun InfinityFree Free tidak cocok untuk menjadi host Laravel REST API yang
dipanggil aplikasi Flutter mobile dan terhubung langsung ke PostgreSQL Supabase.
Dokumentasi InfinityFree menyatakan lapisan keamanan wajib mereka memblokir
akses API dari aplikasi mobile, sedangkan paket Free tidak menyediakan
`pdo_pgsql` dan membatasi koneksi keluar ke port tertentu yang tidak mencakup
port PostgreSQL. Karena itu, API tidak akan berfungsi andal di paket ini meski
file Laravel berhasil diunggah.

Jangan unggah `backend/.env`, `DB_URL`, atau `APP_KEY` ke `htdocs`. Gunakan
InfinityFree hanya untuk kebutuhan situs statis jika sesuai; host Laravel API
di layanan lain yang mendukung PHP/Laravel, `pdo_pgsql`, dan koneksi PostgreSQL
Supabase. Lihat [batasan API aplikasi mobile](https://forum.infinityfree.com/t/why-isnt-api-access-working-on-my-website/115198)
dan [batasan PostgreSQL pada paket Free](https://forum.infinityfree.com/t/pdo-pgsql-outbound-connection-to-external-postgresql-database-fails/120562).

## Deploy Laravel API ke Render

Render deploy dari repository GitHub, bukan dari file yang belum tersimpan di
Git. Simpan dan push perubahan project ke branch yang akan dipakai, lalu buat
Blueprint di Render Dashboard dan pilih file `render.yaml` pada repository
ini. Blueprint membuat layanan API saja; frontend Flutter dapat diuji lokal
dengan URL API Render setelah deploy berhasil.

Saat diminta mengisi environment rahasia, isi `DB_URL` dengan connection URI
PostgreSQL dari Supabase Dashboard → **Project Settings → Database → Connect**
(pilih URI yang dapat diakses dari layanan Render dan gunakan SSL). Isi
`APP_KEY` dengan hasil `php artisan key:generate --show` (jalankan dari folder
`backend`). Blueprint menetapkan `FRONTEND_ORIGINS` ke
`http://localhost:8723` untuk pengujian web lokal. Jangan menaruh URI database
atau APP_KEY di repository/chat. `SUPABASE_URL` dan JWKS URL project sudah
dimasukkan di Blueprint. Jangan jalankan migrasi Laravel ke database Supabase;
schema aplikasi dikelola melalui migrasi Supabase.

Render memeriksa `GET /api/health`, yang memastikan API dapat tersambung ke
PostgreSQL. Setelah status layanan **Live**, buka
`https://<nama-layanan>.onrender.com/api/health`; hasil yang diharapkan:
`{"status":"ok"}`. Kemudian jalankan Flutter Web pada port 8723 dengan
`--dart-define=LARAVEL_API_URL=https://<nama-layanan>.onrender.com/api/v1`.
Ganti `<nama-layanan>` dengan hostname yang diberikan Render. Layanan gratis
Render dapat tidur saat tidak digunakan, sehingga permintaan pertama setelah
lama tidak aktif mungkin perlu menunggu proses bangun.

## Menjalankan Flutter

Laravel REST API diperlukan untuk Flutter Web dan platform lain yang
menggunakan backend Laravel, bukan untuk Android atau Windows desktop. Untuk
menguji Laravel API secara lokal, siapkan koneksi PostgreSQL Supabase di
`backend/.env`, lalu jalankan launcher berikut dari root project dan biarkan
jendela terminalnya terbuka:

```powershell
.\Start SiPinjam FTI API.bat
```

Launcher ini memeriksa koneksi database dan health API, serta mengaktifkan
sementara ekstensi `pdo_pgsql` untuk proses server jika PHP belum memuatnya
secara global.
Supabase Project URL adalah layanan Auth/database, bukan URL Laravel API.
Untuk penggunaan online, deploy backend Laravel dan arahkan
`LARAVEL_API_URL` ke URL publik Laravel tersebut. Konfigurasi
backend dijelaskan pada bagian **Menyiapkan Laravel API** di atas. Pastikan
`pdo_pgsql` aktif pada PHP yang digunakan untuk menjalankan Laravel. Ambil
dependency Flutter:

```powershell
flutter pub get
```

Untuk pengujian Laravel API dari VS Code, jalankan task **Start Laravel API**
secara manual. Pastikan koneksi database di `backend/.env` sudah diisi
terlebih dahulu.
Untuk memastikan API lokal siap, buka `http://localhost:8000/api/health` dan
pastikan responsnya `{"status":"ok"}`. Jika koneksi API terputus sementara,
dashboard Mahasiswa tetap dapat digunakan dan status akun akan diperiksa ulang
otomatis; akun hanya dibatasi setelah server mengonfirmasi bahwa akun nonaktif.

Flutter Web dan platform lain yang menggunakan Laravel mengirim operasi data
ke REST API. Tanpa `LARAVEL_API_URL`, build debug platform tersebut memakai
Laravel lokal di `127.0.0.1:8000`. Android dan Windows desktop tidak mengirim
request ke Laravel dan tidak memerlukan `LARAVEL_API_URL`; Auth, data, Storage,
Realtime, serta RPC menggunakan project Supabase yang dikonfigurasi di
`lib/main.dart`.

Jalankan di browser:

```powershell
flutter run -d chrome `
  --web-port=8723 `
  --dart-define=LARAVEL_API_URL=http://localhost:8000/api/v1 `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Untuk Flutter Web dan platform lain yang menggunakan Laravel pada produksi,
isi `LARAVEL_API_URL` dengan base URL HTTPS API Laravel, termasuk `/api/v1`.
Jangan memasukkan kredensial PostgreSQL atau JWT secret Supabase ke
`--dart-define`.

Cari ID perangkat dengan `flutter devices`, lalu ganti `ANDROID_DEVICE_ID`
dengan ID yang ditampilkan. Android menggunakan Supabase langsung, jadi jalankan
tanpa URL Laravel:

```powershell
flutter run -d ANDROID_DEVICE_ID
```

Jika memakai project Supabase selain nilai default, tentukan URL project dan
publishable key saat build/run. Jangan gunakan `service_role` key:

```powershell
flutter run -d ANDROID_DEVICE_ID `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

### Build APK Android release

Build APK release tidak memerlukan Laravel API. Buat APK terpisah untuk Android
64-bit dan perangkat Android 32-bit dari PowerShell di root project:

```powershell
flutter build apk --release --split-per-abi `
  --target-platform android-arm,android-arm64
```

Hasilnya berada di `build/app/outputs/flutter-apk/`. Pilih
`app-arm64-v8a-release.apk` untuk mayoritas ponsel modern atau
`app-armeabi-v7a-release.apk` untuk perangkat 32-bit. APK split hanya memuat
pustaka native untuk arsitektur yang dipilih, sehingga lebih kecil daripada APK
universal. APK ini ditandatangani dengan debug key lokal untuk pemasangan dan
uji langsung; siapkan signing key release tersendiri sebelum distribusi ke
Play Store. Jangan hapus backup signing key tersebut jika aplikasi akan
diperbarui lewat pemasangan di atas versi sebelumnya.

Pastikan redirect URL Android sudah didaftarkan di Supabase. Untuk menjalankan
aplikasi desktop Windows, Laravel tidak diperlukan:

```powershell
flutter run -d windows `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Windows desktop memerlukan Visual Studio dengan workload **Desktop development
with C++**. Perintah `flutter devices` menampilkan target Android dan Windows
yang tersedia.

Build release Windows menggunakan Supabase secara langsung, tanpa Laravel API:

```powershell
flutter build windows --release
```

Jalankan `inventoryfti.exe` dari folder
`build\windows\x64\runner\Release\`. Untuk distribusi, salin seluruh folder
release atau buat installer agar DLL dan asset Flutter ikut terpasang.

Untuk membuat satu file installer Windows, pasang Inno Setup 6 satu kali
(misalnya dengan `winget install --id JRSoftware.InnoSetup --exact`), lalu
jalankan dari root proyek:

```powershell
.\windows\installer\build_installer.ps1
```

Installer `build\installer\SiPinjamFTI-Setup-1.0.0.exe` memasang aplikasi dan
Microsoft Visual C++ Runtime, membuat shortcut Start Menu, menawarkan
shortcut Desktop, dan menyediakan uninstaller. File installer sudah memuat
seluruh kebutuhan aplikasi; pengguna tidak perlu menyalin folder atau mencari
runtime secara terpisah.

## Backend/database yang disiapkan

- `supabase/migrations/20261025000000_initial_schema.sql`: tabel akun,
  inventaris, dan pinjaman; RLS; validasi/operasi transaksi pinjam-kembali;
  penyimpanan klaim verifikasi email sekunder (domain email kampus yang
  didukung kemudian diperbarui pada migrasi 20261101000004) dan pembatasan
  RLS/RPC sebelum membaca/mengajukan pinjaman; private bucket dan policy file
  KTM/foto; Realtime.
- `supabase/migrations/20261025000001_backfill_auth_profiles.sql`: membuat
  profil yang belum ada untuk akun Auth lama agar role mahasiswa/admin dapat
  dimuat saat login.
- `supabase/migrations/20261025000002_admin_profile_updates.sql`: mengizinkan
  administrator memperbarui nama, alamat, dan foto pada profil miliknya sendiri
  tanpa mengubah role.
- `supabase/migrations/20261025000003_accounts_loans_preferences.sql`: akun
  mahasiswa dapat dinonaktifkan tanpa menghapus riwayat; preferensi tampilan
  disimpan per akun; pengajuan pinjaman menunggu persetujuan administrator,
  kemudian mahasiswa mengonfirmasi penyerahan barang dengan QR satu kali yang
  berlaku 15 menit. Durasi pengembalian mulai berjalan setelah QR dipindai.
- `supabase/migrations/20261025000004_safe_account_deletion.sql`: menolak
  penghapusan akun dengan pinjaman yang belum selesai dan menyamarkan identitas
  pada riwayat pinjaman selesai sebelum akun Auth dihapus. Penghapusan akun
  mahasiswa dari dashboard aplikasi menggunakan Edge Function
  `delete-student-account`; deploy function ini setelah menerapkan migrasi.
- `supabase/migrations/20261101000000_consistent_profile_roles.sql`: memakai
  role profil Supabase sebagai sumber role tunggal untuk akses Administrator
  dan Mahasiswa, termasuk kebijakan RLS, pembuatan/penghapusan akun, dan
  operasi pinjaman. Terapkan migrasi ini pada project online agar Administrator
  yang profilnya sudah ber-role admin tidak gagal menyimpan profil karena klaim
  `app_metadata` lama atau kosong.
- `supabase/migrations/20261101000001_inventory_item_images.sql`: menambahkan
  URL gambar inventaris, bucket publik khusus gambar barang (maksimal 5 MB),
  akses unggah/hapus khusus Administrator aktif, serta memperbarui RPC simpan
  inventaris. Gambar barang bersifat publik karena tampil di katalog Mahasiswa;
  jangan unggah dokumen pribadi ke bucket ini.
- `supabase/migrations/20261101000002_loan_history_management.sql`: menyediakan
  RPC hapus riwayat yang hanya mengizinkan Administrator aktif menghapus
  pinjaman berstatus dikembalikan atau ditolak; pinjaman aktif/pending tidak
  dapat dihapus dan penghapusan riwayat selesai tidak mengubah stok.
- `supabase/migrations/20261101000004_student_academic_management.sql`:
  membatasi email mahasiswa terverifikasi ke domain UNHASY yang berlaku,
  menyimpan
  username GitHub, menyediakan katalog Program Studi/Angkatan/Kode Kelas
  yang dikelola Administrator, dan mendukung aktivasi kembali akun mahasiswa.
- `supabase/migrations/20261101000005_enforce_academic_options.sql`:
  memastikan pilihan akademik yang dikirim Mahasiswa berasal dari opsi aktif
  yang dikelola Administrator, termasuk pada RPC pengajuan pinjaman.
- `supabase/migrations/20261101000006_require_student_email_domain.sql`:
  membatasi email verifikasi mahasiswa ke domain persis `@mhs.unhasy.ac.id`.
- `supabase/migrations/20261129000004_dosen_accounts_and_loans.sql`:
  menambahkan role Dosen dengan NIDN/NIP opsional, snapshot identitas peminjam,
  hak Administrator untuk mengelola akun Dosen, serta RPC pengajuan dan
  konfirmasi QR bagi Dosen. Dosen tidak diwajibkan memiliki KTM atau
  verifikasi email kampus. Setelah menerapkan migrasi, deploy ulang Edge
  Functions `provision-account` dan `delete-student-account` agar pembuatan
  akun Dosen tetap hanya oleh Administrator dan penghapusan akun terkelola
  mendukung Mahasiswa maupun Dosen.
- `supabase/migrations/20261130000000_account_deactivation_reasons.sql`:
  menyimpan alasan penonaktifan akun Mahasiswa/Dosen, menampilkannya kepada
  pemilik akun, dan menghapus alasan saat akun diaktifkan kembali.
- Fitur QR memakai `mobile_scanner` untuk kamera dan `qr_flutter` untuk
  menampilkan QR. Pada browser, pemindaian kamera memerlukan localhost atau
  HTTPS dan izin kamera. Pada Android, notifikasi lokal menampilkan perubahan
  status peminjaman saat aplikasi menerima pembaruan serta menjadwalkan
  pengingat satu hari sebelum, satu jam sebelum, saat tenggat, dan harian
  setelah terlambat untuk pinjaman aktif. Pengingat mengikuti izin notifikasi
  Android dan dapat ditunda oleh penghemat baterai. Notifikasi lokal tidak
  menerima perubahan lintas perangkat saat aplikasi tertutup; fitur tersebut
  memerlukan layanan push seperti Firebase/FCM.
- Pengaturan font populer, skala teks, mode/warna, toggle notifikasi, serta
  visibilitas/font/ukuran/latar widget jam WIB disimpan di profil PostgreSQL
  Supabase melalui Laravel API. Google Fonts memerlukan akses jaringan saat font yang dipilih
  pertama kali dimuat.
- `supabase/functions/provision-account/index.ts`: Edge Function yang
  memvalidasi role admin sebelum memakai service-role key untuk membuat akun.
- `supabase/functions/complete-school-email-verification/index.ts`: Edge
  Function yang memeriksa tautan email mahasiswa dan menghapus akun
  autentikasi sementara untuk tautan verifikasi lama yang menyelesaikan callback
  melalui aplikasi.
- `supabase/functions/verify-student-email/index.ts`: Edge Function publik
  yang memvalidasi token email satu kali dan memperbarui status verifikasi
  profil langsung di Supabase, lalu membuka UI hasil verifikasi pada domain
  web publik aplikasi atau fallback aplikasi mobile.
- `web/email-verification-result.html`: halaman hasil verifikasi untuk deploy
  web. Setelah domain publik HTTPS tersedia, atur secret fungsi dengan
  `npx supabase secrets set APP_WEB_URL=https://DOMAIN-APLIKASI`.
- `supabase/templates/student_email_verification.html`: template tautan
  konfirmasi signup langsung ke Edge Function.
- `supabase/templates/student_email_magic_link_verification.html`: template
  tautan magic link langsung ke Edge Function. Kedua template dikonfigurasi di
  `supabase/config.toml`. Project Supabase harus
  menggunakan custom SMTP agar dapat mengganti template Auth. Atur SMTP di
  Dashboard **Authentication → SMTP Settings** (jangan simpan kredensial ke
  repository), terapkan konfigurasi dengan `npx supabase config push`, dan
  deploy `verify-student-email`.
- `lib/backend/supabase_backend.dart`: kontrak backend Flutter, adapter REST
  Laravel untuk data aplikasi, serta integrasi Supabase Auth dan Storage.
- `supabase/config.toml`: konfigurasi lokal Supabase CLI.

Konfigurasi klien yang ada sudah menunjuk ke project Supabase online, tetapi
konfigurasi lokal saja tidak membuktikan bahwa migrasi terbaru, Storage,
provider OAuth, dan Edge Functions sudah diterapkan di Dashboard. Pastikan
migrasi Supabase terbaru sudah diterapkan dan Laravel API tersambung ke
database serta memverifikasi token dari project yang sama. Setelah mengubah
Edge Functions, deploy kembali
`provision-account` dan `delete-student-account`. Kredensial pemilik project
tidak tersedia dari workspace ini, jadi penerapan perubahan ke database online
harus dilakukan dari terminal yang sudah login dan tertaut ke project yang
benar. Jangan menaruh kata sandi akun atau service-role key di repository.

## Validasi lokal

```powershell
dart format lib test
flutter analyze
flutter test
flutter build web
```

Website statis di `online-website/` belum memakai backend Supabase ini dan
belum tersinkron dengan aplikasi Flutter.
