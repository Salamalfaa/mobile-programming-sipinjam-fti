<!doctype html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>SiPinjamFTI REST API - Administrator</title>
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5.20.1/swagger-ui.css">
    <style>
        body {
            margin: 0;
            color: #172033;
            background: #f3f5f9;
            font-family: system-ui, sans-serif;
        }

        #admin-login {
            box-sizing: border-box;
            max-width: 440px;
            margin: 8vh auto;
            padding: 28px;
            border-radius: 12px;
            background: white;
            box-shadow: 0 8px 32px rgb(23 32 51 / 10%);
        }

        #admin-login h1 {
            margin-top: 0;
            font-size: 1.4rem;
        }

        #admin-login label {
            display: block;
            margin-top: 16px;
            font-weight: 600;
        }

        #admin-login input,
        #admin-login button,
        #admin-toolbar button {
            box-sizing: border-box;
            min-height: 44px;
            margin-top: 6px;
            padding: 10px 12px;
            border: 1px solid #cbd2df;
            border-radius: 7px;
            font: inherit;
        }

        #admin-login input,
        #admin-login button {
            width: 100%;
        }

        #admin-login button,
        #admin-toolbar button {
            margin-top: 20px;
            border: 0;
            color: white;
            background: #2659c8;
            cursor: pointer;
            font-weight: 700;
        }

        #admin-login button:disabled,
        #admin-toolbar button:disabled {
            cursor: wait;
            opacity: .7;
        }

        #login-status {
            min-height: 1.5em;
            margin-bottom: 0;
            color: #a12622;
        }

        #admin-toolbar {
            display: flex;
            align-items: center;
            justify-content: flex-end;
            gap: 12px;
            min-height: 56px;
            padding: 0 24px;
            border-bottom: 1px solid #e1e5ed;
            background: white;
            color: #475569;
            font-size: .9rem;
        }

        #admin-toolbar button {
            width: auto;
            min-height: 36px;
            margin: 0;
            padding: 7px 14px;
            background: #475569;
        }

        #swagger-ui[hidden] {
            display: none;
        }
    </style>
</head>
<body>
    <main id="admin-login">
        <h1>Dokumentasi REST API SiPinjamFTI</h1>
        <p>Masuk dengan akun administrator. Laravel akan memeriksa token Supabase dan role akun sebelum Swagger UI ditampilkan.</p>
        <form id="admin-login-form">
            <label for="email">Email administrator</label>
            <input id="email" name="email" type="email" autocomplete="username" required>
            <label for="password">Kata sandi</label>
            <input id="password" name="password" type="password" autocomplete="current-password" required>
            <button id="login-button" type="submit">Masuk dan buka dokumentasi</button>
        </form>
        <p id="login-status" role="status" aria-live="polite"></p>
    </main>
    <header id="admin-toolbar" hidden>
        <span id="admin-identity"></span>
        <button id="logout-button" type="button">Keluar</button>
    </header>
    <div id="swagger-ui" hidden></div>
    <script src="https://unpkg.com/@supabase/supabase-js@2"></script>
    <script src="https://unpkg.com/swagger-ui-dist@5.20.1/swagger-ui-bundle.js"></script>
    <script>
        (() => {
            const supabase = window.supabase.createClient(
                @json(config('services.supabase.url')),
                @json(config('services.supabase.publishable_key')),
                {
                    auth: {
                        persistSession: false,
                        autoRefreshToken: false,
                        detectSessionInUrl: false,
                    },
                },
            );
            const form = document.getElementById('admin-login-form');
            const button = document.getElementById('login-button');
            const status = document.getElementById('login-status');
            const adminLogin = document.getElementById('admin-login');
            const adminToolbar = document.getElementById('admin-toolbar');
            const logoutButton = document.getElementById('logout-button');

            const readTokenHeader = (token) => {
                const encoded = token.split('.')[0].replace(/-/g, '+').replace(/_/g, '/');
                const padded = encoded.padEnd(Math.ceil(encoded.length / 4) * 4, '=');
                return JSON.parse(atob(padded));
            };

            form.addEventListener('submit', async (event) => {
                event.preventDefault();
                button.disabled = true;
                status.textContent = 'Memeriksa akun administrator...';

                try {
                    const { data, error } = await supabase.auth.signInWithPassword({
                        email: form.elements.email.value.trim(),
                        password: form.elements.password.value,
                    });
                    if (error) throw error;

                    const accessToken = data.session?.access_token;
                    if (!accessToken) {
                        throw new Error('Supabase tidak memberikan sesi login. Periksa verifikasi email akun.');
                    }
                    const tokenHeader = readTokenHeader(accessToken);

                    const headers = {
                        Accept: 'application/json',
                        Authorization: `Bearer ${accessToken}`,
                    };
                    const profileResponse = await fetch('/api/v1/me', { headers });
                    const profile = await profileResponse.json();
                    if (!profileResponse.ok) {
                        const algorithmHint = tokenHeader.alg === 'HS256'
                            ? ' Periksa SUPABASE_JWT_SECRET pada environment Laravel.'
                            : ` Algoritma token: ${tokenHeader.alg ?? 'tidak diketahui'}.`;
                        const reason = profile.reason ? ` Penyebab: ${profile.reason}.` : '';
                        throw new Error(`${profile.message ?? 'Token tidak dapat diverifikasi oleh Laravel.'}${algorithmHint}${reason}`);
                    }
                    if (profile.data?.role !== 'admin') {
                        await supabase.auth.signOut();
                        throw new Error('Akses ditolak. Dokumentasi Swagger hanya untuk administrator.');
                    }

                    const specResponse = await fetch('/api/openapi.json', { headers });
                    const specification = await specResponse.json();
                    if (!specResponse.ok) {
                        throw new Error(specification.message ?? 'Laravel tidak dapat memuat dokumentasi API.');
                    }

                    adminLogin.hidden = true;
                    adminToolbar.hidden = false;
                    document.getElementById('admin-identity').textContent =
                        `Administrator: ${profile.data.name ?? profile.data.email ?? ''}`;
                    document.getElementById('swagger-ui').hidden = false;
                    const ui = SwaggerUIBundle({
                        spec: specification,
                        dom_id: '#swagger-ui',
                        deepLinking: true,
                        displayRequestDuration: true,
                        tryItOutEnabled: true,
                        persistAuthorization: false,
                        requestInterceptor: (request) => {
                            request.headers.Authorization = `Bearer ${accessToken}`;
                            return request;
                        },
                    });
                    ui.preauthorizeApiKey('supabaseBearer', accessToken);
                } catch (error) {
                    status.textContent = error.message || 'Login gagal. Periksa koneksi dan kredensial.';
                } finally {
                    button.disabled = false;
                }
            });

            logoutButton.addEventListener('click', async () => {
                logoutButton.disabled = true;
                try {
                    const { error } = await supabase.auth.signOut();
                    if (error) throw error;
                    window.location.reload();
                } catch (error) {
                    adminToolbar.hidden = true;
                    adminLogin.hidden = false;
                    status.textContent = error.message || 'Gagal mengakhiri sesi.';
                } finally {
                    logoutButton.disabled = false;
                }
            });
        })();
    </script>
</body>
</html>
