<!doctype html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light">
    <title>Panel Administrator - SiPinjamFTI</title>
    <link rel="stylesheet" href="/css/admin-panel.css">
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5.20.1/swagger-ui.css">
</head>
<body>
    <main id="login-screen" class="login-screen">
        <form id="login-form" class="login-card">
            <div class="brand-mark">S</div>
            <p class="eyebrow">SI PINJAM FTI</p>
            <h1>Portal Administrator</h1>
            <p class="muted">Masuk dengan akun administrator Supabase untuk mengelola aplikasi.</p>
            <label for="login-email">Email administrator</label>
            <input id="login-email" name="email" type="email" autocomplete="username" required>
            <label for="login-password">Kata sandi</label>
            <input id="login-password" name="password" type="password" autocomplete="current-password" required>
            <button class="button button-primary button-wide" type="submit">Masuk</button>
            <p id="login-message" class="form-message" role="status" aria-live="polite"></p>
        </form>
    </main>

    <div id="admin-app" class="admin-app" hidden>
        <aside class="sidebar">
            <a class="brand" href="/admin" aria-label="SiPinjamFTI">
                <span class="brand-mark">S</span>
                <span><strong>SiPinjam FTI</strong><small>Portal Administrator</small></span>
            </a>
            <nav class="navigation" aria-label="Menu administrator">
                <button class="nav-link active" type="button" data-page="home"><span>⌂</span>Beranda</button>
                <button class="nav-link" type="button" data-page="inventory"><span>▣</span>Kelola Barang</button>
                <button class="nav-link" type="button" data-page="loans"><span>⇄</span>Pinjaman</button>
                <button class="nav-link" type="button" data-page="accounts"><span>♙</span>Akun</button>
                <button class="nav-link" type="button" data-page="profile"><span>◉</span>Profil</button>
                <button class="nav-link" type="button" data-page="api"><span>⌘</span>REST API</button>
            </nav>
            <div class="sidebar-footer">
                <a href="/api/docs">Dokumentasi REST API ↗</a>
                <span>SiPinjamFTI · Admin</span>
            </div>
        </aside>

        <section class="workspace">
            <header class="topbar">
                <div>
                    <p class="eyebrow">PORTAL ADMINISTRATOR</p>
                    <h2 id="page-heading">Beranda</h2>
                </div>
                <div class="account-tools">
                    <span id="admin-name" class="admin-name"></span>
                    <button id="logout-button" class="button button-quiet" type="button">Keluar</button>
                </div>
            </header>
            <div id="notice" class="notice" role="status" aria-live="polite" hidden></div>
            <main id="page-content" class="page-content" aria-live="polite"></main>
        </section>
    </div>

    <dialog id="account-reason-dialog" class="account-reason-dialog" aria-labelledby="account-reason-title" aria-describedby="account-reason-description">
        <form id="account-reason-form" method="dialog">
            <p class="eyebrow">TINDAKAN ADMINISTRATOR</p>
            <h2 id="account-reason-title">Nonaktifkan akun</h2>
            <p id="account-reason-description" class="muted"></p>
            <label for="account-reason">Alasan penonaktifan</label>
            <textarea id="account-reason" name="reason" maxlength="500" rows="4" required></textarea>
            <p id="account-reason-error" class="form-message" role="alert"></p>
            <div class="form-actions">
                <button class="button button-quiet" type="submit" value="cancel" formnovalidate>Batal</button>
                <button class="button button-danger" type="submit" value="confirm">Nonaktifkan akun</button>
            </div>
        </form>
    </dialog>

    <script src="https://unpkg.com/@supabase/supabase-js@2"></script>
    <script>
        window.siPinjamAdminConfig = {
            supabaseUrl: @json(config('services.supabase.url')),
            publishableKey: @json(config('services.supabase.publishable_key')),
        };
    </script>
    <script src="/js/admin-panel.js" defer></script>
    <script src="https://unpkg.com/swagger-ui-dist@5.20.1/swagger-ui-bundle.js"></script>
</body>
</html>
