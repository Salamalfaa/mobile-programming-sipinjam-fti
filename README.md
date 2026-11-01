# SiPinjam FTI UNHASY

Aplikasi Flutter peminjaman inventaris FTI UNHASY. Backend yang disiapkan
menggunakan Supabase Auth, PostgreSQL, Realtime, Storage, dan Edge Functions.
Klien Flutter menggunakan URL dan publishable key Supabase dari
`--dart-define`; nilai bawaan proyek tersedia di `lib/main.dart`. Publishable
key memang digunakan pada aplikasi klien dan bukan pengganti kebijakan RLS.

## Membuat project Supabase

1. Buat project Supabase dengan nama `inventoryfti` di
   [Supabase Dashboard](https://supabase.com/dashboard). Supabase menetapkan
   project reference unik secara otomatis.
2. Dari **Project Settings → API**, salin Project URL dan publishable key
   (atau legacy anon key). Jangan pernah memakai `service_role` key di aplikasi.
3. Tautkan repository GitHub melalui **Project Settings → Integrations →
   GitHub** setelah project dibuat. Workspace ini belum merupakan repository
   Git lokal; buat/clone repository GitHub terlebih dahulu jika GitHub
   integration diperlukan.
4. Buka terminal PowerShell dari folder project ini. `npx` akan mengunduh
   Supabase CLI jika belum tersedia, lalu autentikasi dan hubungkan project:

   ```powershell
   npx supabase --version
   npx supabase login
   npx supabase link --project-ref PROJECT_REFERENCE
   ```

5. Terapkan schema PostgreSQL, RLS, storage bucket/policies, dan publikasi
   Realtime ke project online:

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
   diperbarui melalui Realtime tanpa logout. Daftar pinjaman dan pengajuan
   peminjaman dikunci
   sebelum email terverifikasi. Administrator maupun mahasiswa dapat meminta
   reset kata sandi dari halaman masuk dengan memasukkan email yang terdaftar
   pada akun tersebut. Supabase mengirim tautan ke alamat email akun
   (termasuk Gmail bila itulah email akun), lalu aplikasi menampilkan form
   untuk menyimpan kata sandi baru. Tautan recovery membawa sesi PKCE ke origin
   aplikasi; status permintaan disimpan lokal agar form tetap muncul meskipun
   Supabase menyelesaikan callback sebelum halaman Flutter memasang listener.
   Di Android, tautan reset membuka aplikasi terpasang melalui skema callback;
   pada web, tautan harus dibuka di browser yang sama dengan tempat permintaan
   reset dibuat agar verifier PKCE lokal tersedia.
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
    **Pengelolaan Akun → Buat akun**. Isi nama dan email mahasiswa, buat kata
    sandi kuat yang unik (minimal 8 karakter), pilih role **Mahasiswa**, lalu
    pilih **Buat akun**. Berikan kredensial awal kepada mahasiswa secara aman
    dan terpisah dari repository/chat. Mahasiswa dapat memakai **Lupa kata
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

## Menjalankan Flutter

Ambil dependency terlebih dahulu:

```powershell
flutter pub get
```

Jalankan di browser:

```powershell
flutter run -d chrome `
  --web-port=8723 `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY `
  --dart-define=APP_WEB_URL=http://localhost:8723
```

`APP_WEB_URL` harus diisi dengan URL HTTPS aplikasi web yang sudah di-deploy
untuk penggunaan produksi, lalu URL tersebut harus diizinkan pada Supabase
**Authentication → URL Configuration**. Tanpa nilai ini, tautan reset
mengarah ke origin browser saat permintaan dibuat. Saat pengembangan lokal,
server Flutter harus tetap berjalan ketika tautan dibuka; tautan `localhost`
tidak dapat membuka aplikasi jika server lokal sudah berhenti. Untuk alur PKCE,
buka tautan reset dengan browser/profil yang sama dengan saat permintaan dibuat.

Untuk emulator atau smartphone Android, aktifkan USB debugging jika memakai
perangkat fisik, sambungkan perangkat, lalu cari ID-nya dengan
`flutter devices`. Ganti `ANDROID_DEVICE_ID` dengan ID yang ditampilkan:

```powershell
flutter run -d ANDROID_DEVICE_ID `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Pastikan redirect URL Android sudah didaftarkan di Supabase. Untuk menjalankan
aplikasi desktop Windows, gunakan:

```powershell
flutter run -d windows `
  --dart-define=SUPABASE_URL=https://PROJECT_REFERENCE.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Windows desktop memerlukan Visual Studio dengan workload **Desktop development
with C++**. Perintah `flutter devices` menampilkan target Android dan Windows
yang tersedia.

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
- Fitur QR memakai `mobile_scanner` untuk kamera dan `qr_flutter` untuk
  menampilkan QR. Pada browser, pemindaian kamera memerlukan localhost atau
  HTTPS dan izin kamera. Pengingat tenggat tampil di dalam aplikasi untuk
  pinjaman yang tersisa 30 menit atau sudah melewati batas; push notification
  Android/iOS belum diaktifkan dan memerlukan Firebase/FCM.
- Pengaturan font populer, skala teks, mode/warna, toggle notifikasi, serta
  visibilitas/font/ukuran/latar widget jam WIB disimpan di profil Supabase
  pengguna. Google Fonts memerlukan akses jaringan saat font yang dipilih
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
- `lib/backend/supabase_backend.dart`: implementasi autentikasi, inventaris,
  peminjaman, profil, Realtime, dan Storage pada Flutter.
- `supabase/config.toml`: konfigurasi lokal Supabase CLI.

Konfigurasi klien yang ada sudah menunjuk ke project Supabase online, tetapi
konfigurasi lokal saja tidak membuktikan bahwa migrasi terbaru, Storage,
Realtime, provider OAuth, dan Edge Functions sudah diterapkan di Dashboard.
Untuk memperbaiki error `PGRST116` pada profil, jalankan `npx supabase db push`
setelah project ditautkan. Setelah mengubah Edge Functions, deploy kembali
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
