(() => {
    const config = window.siPinjamAdminConfig ?? {};
    const loginScreen = document.getElementById('login-screen');
    const loginForm = document.getElementById('login-form');
    const loginMessage = document.getElementById('login-message');
    const adminApp = document.getElementById('admin-app');
    const pageContent = document.getElementById('page-content');
    const notice = document.getElementById('notice');
    const pageHeading = document.getElementById('page-heading');
    const adminName = document.getElementById('admin-name');
    const navigation = document.querySelector('.navigation');
    const logoutButton = document.getElementById('logout-button');
    const accountReasonDialog = document.getElementById('account-reason-dialog');
    const accountReasonForm = document.getElementById('account-reason-form');
    const accountReasonInput = document.getElementById('account-reason');
    const accountReasonError = document.getElementById('account-reason-error');
    const accountReasonTitle = document.getElementById('account-reason-title');
    const accountReasonDescription = document.getElementById('account-reason-description');
    const pageTitles = {
        home: 'Beranda',
        inventory: 'Kelola Barang',
        loans: 'Pinjaman',
        accounts: 'Akun',
        profile: 'Profil',
        api: 'REST API',
    };
    const accountRoleLabels = {
        mhs: 'Mahasiswa',
        dosen: 'Dosen',
        admin: 'Administrator',
    };

    let supabaseClient = null;
    let accessToken = null;
    let profile = null;
    let inventoryItems = [];
    let loanRecords = [];
    let accounts = [];
    let accountRoleFilter = 'mhs';
    let noticeTimeout = null;

    const escapeHtml = (value) => String(value ?? '').replace(/[&<>"']/g, (character) => ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#039;',
    })[character]);

    const formatDate = (value) => {
        if (!value) return '—';
        const date = new Date(value);
        return Number.isNaN(date.getTime())
            ? '—'
            : new Intl.DateTimeFormat('id-ID', { dateStyle: 'medium', timeStyle: 'short' }).format(date);
    };

    function showNotice(message, isError = false) {
        window.clearTimeout(noticeTimeout);
        notice.textContent = message;
        notice.classList.toggle('error', isError);
        notice.hidden = false;
        noticeTimeout = window.setTimeout(() => {
            notice.hidden = true;
        }, isError ? 9000 : 4500);
    }

    function errorMessage(payload, status) {
        const details = payload?.errors
            ? Object.values(payload.errors).flat().join(' ')
            : '';
        return [payload?.message, details].filter(Boolean).join(' ') || `Permintaan gagal (HTTP ${status}).`;
    }

    async function request(path, { method = 'GET', body } = {}) {
        if (!accessToken) {
            throw new Error('Sesi administrator tidak tersedia. Silakan masuk kembali.');
        }

        const headers = {
            Accept: 'application/json',
            Authorization: `Bearer ${accessToken}`,
        };
        const options = { method, headers };
        if (body !== undefined) {
            headers['Content-Type'] = 'application/json';
            options.body = JSON.stringify(body);
        }

        const response = await fetch(`/api/v1${path}`, options);
        let payload;
        try {
            payload = await response.json();
        } catch {
            throw new Error(`Laravel mengembalikan respons bukan JSON (HTTP ${response.status}).`);
        }

        if (response.status === 401) {
            await signOut('Sesi telah berakhir. Silakan masuk kembali.');
            throw new Error('Sesi administrator telah berakhir.');
        }
        if (!response.ok) {
            throw new Error(errorMessage(payload, response.status));
        }

        return payload.data;
    }

    async function signOut(message = '') {
        accessToken = null;
        profile = null;
        inventoryItems = [];
        loanRecords = [];
        accounts = [];

        if (supabaseClient) {
            const { error } = await supabaseClient.auth.signOut();
            if (error) {
                showNotice(error.message, true);
            }
        }

        adminApp.hidden = true;
        loginScreen.hidden = false;
        loginForm.reset();
        loginMessage.textContent = message;
        pageContent.replaceChildren();
    }

    async function loadProfile(token) {
        const response = await fetch('/api/v1/me', {
            headers: {
                Accept: 'application/json',
                Authorization: `Bearer ${token}`,
            },
        });
        let payload;
        try {
            payload = await response.json();
        } catch {
            throw new Error(`Laravel mengembalikan respons bukan JSON (HTTP ${response.status}).`);
        }
        if (!response.ok) {
            throw new Error(errorMessage(payload, response.status));
        }
        if (payload.data?.role !== 'admin') {
            await supabaseClient.auth.signOut();
            throw new Error('Akses ditolak. Portal ini hanya untuk administrator.');
        }
        return payload.data;
    }

    async function loadPage(page) {
        pageHeading.textContent = pageTitles[page];
        navigation.querySelectorAll('[data-page]').forEach((button) => {
            button.classList.toggle('active', button.dataset.page === page);
        });
        pageContent.innerHTML = '<div class="loading-state">Memuat data dari Laravel...</div>';

        try {
            if (page === 'home') {
                const [items, loans, profiles] = await Promise.all([
                    request('/inventory'),
                    request('/loans'),
                    request('/profiles'),
                ]);
                inventoryItems = items;
                loanRecords = loans;
                accounts = profiles;
                renderHome(items, loans, profiles);
            } else if (page === 'inventory') {
                inventoryItems = await request('/inventory');
                renderInventory();
            } else if (page === 'loans') {
                loanRecords = await request('/loans');
                renderLoans();
            } else if (page === 'accounts') {
                accounts = await request('/profiles');
                renderAccounts();
            } else if (page === 'profile') {
                profile = await request('/me');
                renderProfile();
            } else if (page === 'api') {
                await renderApi();
            }
        } catch (error) {
            pageContent.innerHTML = `<div class="empty-state">${escapeHtml(error.message)}</div>`;
            showNotice(error.message, true);
        }
    }

    function renderHome(items, loans, profiles) {
        const pending = loans.filter((loan) => loan.status === 'pending').length;
        const activeLoans = loans.filter((loan) => loan.status === 'active').length;
        const students = profiles.filter((account) => account.role === 'mhs').length;
        const lecturers = profiles.filter((account) => account.role === 'dosen').length;
        const administrators = profiles.filter((account) => account.role === 'admin').length;
        const available = items.reduce((total, item) => total + Number(item.available || 0), 0);
        const latestLoans = loans.slice(0, 5);

        pageContent.innerHTML = `
            <h1 class="page-title">Ringkasan SiPinjamFTI</h1>
            <p class="subheading">Pantau inventaris, peminjaman, dan seluruh akun pengguna.</p>
            <section class="summary-grid" aria-label="Ringkasan">
                <article class="summary-card"><span>Jenis barang aktif</span><strong>${items.length}</strong></article>
                <article class="summary-card"><span>Unit tersedia</span><strong>${available}</strong></article>
                <article class="summary-card"><span>Menunggu persetujuan</span><strong>${pending}</strong></article>
                <article class="summary-card"><span>Akun mahasiswa</span><strong>${students}</strong></article>
                <article class="summary-card"><span>Akun dosen</span><strong>${lecturers}</strong></article>
                <article class="summary-card"><span>Akun administrator</span><strong>${administrators}</strong></article>
            </section>
            <div class="section-heading"><h3>Aktivitas peminjaman</h3><span class="badge">${activeLoans} sedang dipinjam</span></div>
            ${latestLoans.length ? `
                <div class="table-wrap">
                    <table>
                        <thead><tr><th>Barang</th><th>Peminjam</th><th>Status</th><th>Mulai</th></tr></thead>
                        <tbody>${latestLoans.map((loan) => `
                            <tr>
                                <td>${escapeHtml(loan.item_name)}<br><small>${escapeHtml(loan.item_code)}</small></td>
                                <td>${escapeHtml(loan.borrower_name)}<br><small>${escapeHtml(loanBorrowerMeta(loan))}</small></td>
                                <td>${statusBadge(loan.status)}</td>
                                <td>${escapeHtml(formatDate(loan.started_at || loan.created_at))}</td>
                            </tr>`).join('')}
                        </tbody>
                    </table>
                </div>` : '<div class="empty-state">Belum ada data peminjaman.</div>'}
        `;
    }

    function loanBorrowerMeta(loan) {
        const role = accountRoleLabels[loan.borrower_role] ?? 'Pengguna';
        const identifier = loan.borrower_role === 'dosen'
            ? `NIDN ${loan.nidn || '—'}`
            : loan.borrower_role === 'mhs'
                ? `NIM ${loan.nim || '—'}`
                : role;

        return `${role} · ${identifier}`;
    }

    function safeImageUrl(value) {
        if (!value) return '';
        try {
            const url = new URL(value, window.location.origin);
            return ['http:', 'https:'].includes(url.protocol) ? url.href : '';
        } catch {
            return '';
        }
    }

    function renderInventory(editingItem = null) {
        const item = editingItem ?? {};
        const image = safeImageUrl(item.image_url);
        pageContent.innerHTML = `
            <h1 class="page-title">Kelola Inventaris FTI</h1>
            <p class="subheading">Tambah, perbarui, dan nonaktifkan barang inventaris.</p>
            <section class="panel-card">
                <h3 id="inventory-form-heading">${editingItem ? 'Ubah barang' : 'Tambah barang'}</h3>
                <form id="inventory-form" data-id="${escapeHtml(item.id)}">
                    <div class="form-grid">
                        <div class="field"><label for="item-name">Nama barang</label><input id="item-name" name="name" maxlength="180" required value="${escapeHtml(item.name)}"></div>
                        <div class="field"><label for="item-code">Kode barang</label><input id="item-code" name="code" maxlength="80" required value="${escapeHtml(item.code)}"></div>
                        <div class="field"><label for="item-category">Kategori</label><input id="item-category" name="category" maxlength="100" value="${escapeHtml(item.category)}"></div>
                        <div class="field"><label for="item-emoji">Ikon/emoji</label><input id="item-emoji" name="emoji" maxlength="32" value="${escapeHtml(item.emoji || '📦')}"></div>
                        <div class="field"><label for="item-total">Jumlah total</label><input id="item-total" name="total" type="number" min="1" max="100000" required value="${escapeHtml(item.total ?? 1)}"></div>
                        <div class="field"><label for="item-duration">Durasi pinjam (menit)</label><input id="item-duration" name="duration_minutes" type="number" min="5" max="1440" required value="${escapeHtml(item.duration_minutes ?? 60)}"></div>
                        <div class="field field-full"><label for="item-image">URL gambar (opsional)</label><input id="item-image" name="image_url" type="url" maxlength="2048" value="${escapeHtml(item.image_url)}"></div>
                        <div class="field field-full"><label for="item-note">Catatan pengembalian</label><textarea id="item-note" name="return_note" maxlength="1000">${escapeHtml(item.return_note)}</textarea></div>
                    </div>
                    <div class="form-actions">
                        <button class="button button-primary" type="submit">${editingItem ? 'Simpan perubahan' : 'Tambah barang'}</button>
                        ${editingItem ? '<button class="button button-quiet" type="button" data-action="cancel-edit">Batal</button>' : ''}
                    </div>
                </form>
            </section>
            <div class="section-heading"><h3>Daftar barang aktif</h3><span class="badge">${inventoryItems.length} barang</span></div>
            ${inventoryItems.length ? `<section class="inventory-grid">${inventoryItems.map((entry) => {
                const imageUrl = safeImageUrl(entry.image_url);
                const available = Number(entry.available || 0);
                return `<article class="item-card">
                    <div class="item-image">${imageUrl
                        ? `<img src="${escapeHtml(imageUrl)}" alt="${escapeHtml(entry.name)}">`
                        : `<span>${escapeHtml(entry.emoji || '📦')}</span>`}</div>
                    <div class="item-content">
                        <div class="loan-topline"><h3>${escapeHtml(entry.name)}</h3><span class="badge ${available ? '' : 'badge-danger'}">${available ? 'Tersedia' : 'Habis'}</span></div>
                        <p class="item-meta">${escapeHtml(entry.code)} · ${escapeHtml(entry.category || 'Umum')}</p>
                        <p class="item-meta">${available} dari ${Number(entry.total || 0)} unit tersedia · ${Number(entry.duration_minutes || 0)} menit</p>
                        <div class="card-actions">
                            <button class="button button-quiet button-small" type="button" data-action="edit-inventory" data-id="${escapeHtml(entry.id)}">Ubah</button>
                            <button class="button button-danger button-small" type="button" data-action="deactivate-inventory" data-id="${escapeHtml(entry.id)}">Nonaktifkan</button>
                        </div>
                    </div>
                </article>`;
            }).join('')}</section>` : '<div class="empty-state">Belum ada barang aktif.</div>'}
        `;
    }

    function statusBadge(status) {
        const labels = {
            pending: ['Menunggu', 'badge-neutral'],
            approved: ['Disetujui', ''],
            active: ['Dipinjam', 'badge-danger'],
            returned: ['Dikembalikan', ''],
            rejected: ['Ditolak', 'badge-neutral'],
        };
        const [label, className] = labels[status] ?? [status || 'Tidak diketahui', 'badge-neutral'];
        return `<span class="badge ${className}">${escapeHtml(label)}</span>`;
    }

    function renderLoans() {
        pageContent.innerHTML = `
            <h1 class="page-title">Status Peminjaman</h1>
            <p class="subheading">Pantau pengajuan dan catat tindakan pengembalian. Persetujuan yang memerlukan QR tetap tersedia di aplikasi Flutter.</p>
            ${loanRecords.length ? `<section class="list-stack">${loanRecords.map((loan) => {
                const canReject = ['pending', 'approved'].includes(loan.status);
                const canReturn = loan.status === 'active';
                const canDelete = ['returned', 'rejected'].includes(loan.status);
                return `<article class="loan-card">
                    <div class="loan-topline">
                        <div class="loan-content">
                            <h3>${escapeHtml(loan.item_name)} <small>· ${escapeHtml(loan.item_code)}</small></h3>
                            <p class="loan-meta">${escapeHtml(loan.borrower_name)} · ${escapeHtml(loanBorrowerMeta(loan))}</p>
                            <p class="loan-meta">Mulai: ${escapeHtml(formatDate(loan.started_at))} · Batas: ${escapeHtml(formatDate(loan.due_at))}</p>
                        </div>
                        ${statusBadge(loan.status)}
                    </div>
                    <p class="loan-note">${escapeHtml(loan.note || 'Tidak ada catatan.')}</p>
                    <div class="card-actions">
                        <button class="button button-quiet button-small" type="button" data-action="edit-note" data-id="${escapeHtml(loan.id)}">Ubah catatan</button>
                        ${canReject ? `<button class="button button-danger button-small" type="button" data-action="reject-loan" data-id="${escapeHtml(loan.id)}">Tolak pengajuan</button>` : ''}
                        ${canReturn ? `<button class="button button-primary button-small" type="button" data-action="return-loan" data-id="${escapeHtml(loan.id)}">Catat pengembalian</button>` : ''}
                        ${canDelete ? `<button class="button button-danger button-small" type="button" data-action="delete-loan" data-id="${escapeHtml(loan.id)}">Hapus riwayat</button>` : ''}
                    </div>
                </article>`;
            }).join('')}</section>` : '<div class="empty-state">Belum ada data peminjaman.</div>'}
        `;
    }

    function renderAccounts() {
        const roleAccounts = accounts.filter((account) => account.role === accountRoleFilter);
        const roleLabel = accountRoleLabels[accountRoleFilter];
        pageContent.innerHTML = `
            <h1 class="page-title">Pemantauan Akun</h1>
            <p class="subheading">Pantau Mahasiswa, Dosen, dan Administrator. Pengelolaan status hanya tersedia untuk Mahasiswa dan Dosen.</p>
            <section class="role-filters" aria-label="Filter akun berdasarkan peran">
                ${Object.entries(accountRoleLabels).map(([role, label]) => {
                    const count = accounts.filter((account) => account.role === role).length;
                    return `<button class="role-filter ${accountRoleFilter === role ? 'active' : ''}" type="button" data-account-role="${role}" aria-pressed="${accountRoleFilter === role}">
                        <span>${label}</span><strong>${count}</strong>
                    </button>`;
                }).join('')}
            </section>
            ${roleAccounts.length ? `<div class="table-wrap">
                <table>
                    <thead><tr><th>Nama akun</th><th>Informasi ${escapeHtml(roleLabel.toLowerCase())}</th><th>Status</th><th>Akses</th></tr></thead>
                    <tbody>${roleAccounts.map((account) => {
                        const active = Boolean(account.is_active);
                        const identity = account.role === 'mhs'
                            ? `<small>NIM ${escapeHtml(account.nim || '—')}</small><small>${escapeHtml(account.prodi || 'Program studi belum diatur')}</small><small>${escapeHtml(account.angkatan || '—')} · ${escapeHtml(account.kelas || '—')}</small>`
                            : account.role === 'dosen'
                                ? `<small>NIDN ${escapeHtml(account.nidn || '—')} · NIP ${escapeHtml(account.nip || '—')}</small><small>${escapeHtml(account.prodi || 'Program studi belum diatur')}</small>`
                                : '<small>Akun administrator</small>';
                        const action = account.role === 'admin'
                            ? '<span class="badge badge-neutral">Pantau saja</span>'
                            : `<button class="button ${active ? 'button-danger' : 'button-primary'} button-small" type="button" data-action="toggle-account" data-id="${escapeHtml(account.id)}" data-active="${active ? 'false' : 'true'}">${active ? 'Nonaktifkan' : 'Aktifkan'}</button>`;
                        return `<tr>
                            <td class="account-info"><strong>${escapeHtml(account.name || 'Tanpa nama')}</strong><small>${escapeHtml(account.email || 'Email belum tersedia')}</small></td>
                            <td class="account-info">${identity}</td>
                            <td><span class="badge ${active ? '' : 'badge-danger'}">${active ? 'Aktif' : 'Nonaktif'}</span>${!active && account.deactivation_reason ? `<small class="account-reason">${escapeHtml(account.deactivation_reason)}</small>` : ''}</td>
                            <td>${action}</td>
                        </tr>`;
                    }).join('')}</tbody>
                </table>
            </div>` : `<div class="empty-state">Belum ada akun ${escapeHtml(roleLabel.toLowerCase())}.</div>`}
        `;
    }

    function requestDeactivationReason(account) {
        accountReasonTitle.textContent = `Nonaktifkan akun ${accountRoleLabels[account.role].toLowerCase()}`;
        accountReasonDescription.textContent = `Tuliskan alasan untuk ${account.name || account.email}. Alasan ini akan terlihat oleh pemilik akun.`;
        accountReasonInput.value = '';
        accountReasonError.textContent = '';
        accountReasonDialog.returnValue = '';

        return new Promise((resolve) => {
            accountReasonDialog.addEventListener('close', () => {
                resolve(accountReasonDialog.returnValue === 'confirm' ? accountReasonInput.value.trim() : null);
            }, { once: true });
            accountReasonDialog.showModal();
            accountReasonInput.focus();
        });
    }

    accountReasonForm.addEventListener('submit', (event) => {
        if (event.submitter?.value !== 'confirm') return;
        const reason = accountReasonInput.value.trim();
        if (!reason) {
            event.preventDefault();
            accountReasonError.textContent = 'Alasan penonaktifan wajib diisi.';
            accountReasonInput.focus();
            return;
        }
        accountReasonInput.value = reason;
        accountReasonError.textContent = '';
    });

    accountReasonInput.addEventListener('input', () => {
        accountReasonError.textContent = '';
    });

    function renderProfile() {
        pageContent.innerHTML = `
            <h1 class="page-title">Profil Administrator</h1>
            <p class="subheading">Perbarui informasi profil yang digunakan oleh akun administrator.</p>
            <section class="panel-card">
                <div class="profile-topline">
                    <div><h3>${escapeHtml(profile.name || 'Administrator')}</h3><p class="muted">${escapeHtml(profile.email || '')}</p></div>
                    <span class="badge">Administrator</span>
                </div>
                <form id="profile-form" data-id="${escapeHtml(profile.id)}">
                    <div class="profile-grid">
                        <div class="field"><label for="profile-name">Nama lengkap</label><input id="profile-name" name="name" maxlength="150" value="${escapeHtml(profile.name)}"></div>
                        <div class="field"><label for="profile-address">Alamat</label><input id="profile-address" name="alamat" maxlength="500" value="${escapeHtml(profile.alamat)}"></div>
                    </div>
                    <div class="form-actions"><button class="button button-primary" type="submit">Simpan profil</button></div>
                </form>
                <p class="item-meta">Perubahan kata sandi dan foto profil tetap dikelola melalui aplikasi Flutter/Supabase.</p>
            </section>
        `;
    }

    async function renderApi() {
        if (!window.SwaggerUIBundle) {
            throw new Error('Swagger UI gagal dimuat. Periksa koneksi internet lalu muat ulang halaman.');
        }

        const response = await fetch('/api/openapi.json', {
            headers: {
                Accept: 'application/json',
                Authorization: `Bearer ${accessToken}`,
            },
        });
        let specification;
        try {
            specification = await response.json();
        } catch {
            throw new Error(`Laravel mengembalikan respons dokumentasi bukan JSON (HTTP ${response.status}).`);
        }
        if (!response.ok) {
            throw new Error(errorMessage(specification, response.status));
        }

        pageContent.innerHTML = '<div id="admin-swagger-ui"></div>';
        const swagger = window.SwaggerUIBundle({
            spec: specification,
            dom_id: '#admin-swagger-ui',
            deepLinking: true,
            displayRequestDuration: true,
            tryItOutEnabled: true,
            persistAuthorization: false,
            requestInterceptor: (request) => {
                request.headers = request.headers || {};
                request.headers.Authorization = `Bearer ${accessToken}`;
                return request;
            },
        });
        swagger.preauthorizeApiKey('supabaseBearer', accessToken);
    }

    async function handleLogin(event) {
        event.preventDefault();
        loginMessage.textContent = '';
        const button = loginForm.querySelector('button[type="submit"]');
        button.disabled = true;

        try {
            if (!window.supabase?.createClient || !config.supabaseUrl || !config.publishableKey) {
                throw new Error('Konfigurasi Supabase URL atau publishable key belum tersedia.');
            }

            if (!supabaseClient) {
                supabaseClient = window.supabase.createClient(config.supabaseUrl, config.publishableKey, {
                    auth: {
                        persistSession: false,
                        autoRefreshToken: false,
                        detectSessionInUrl: false,
                    },
                });
            }

            const { data, error } = await supabaseClient.auth.signInWithPassword({
                email: loginForm.elements.email.value.trim(),
                password: loginForm.elements.password.value,
            });
            if (error) throw error;

            accessToken = data.session?.access_token ?? null;
            if (!accessToken) {
                throw new Error('Sesi login tidak tersedia. Periksa status verifikasi email.');
            }
            profile = await loadProfile(accessToken);
            adminName.textContent = profile.name || profile.email || 'Administrator';
            loginScreen.hidden = true;
            adminApp.hidden = false;
            loginForm.reset();
            await loadPage('home');
        } catch (error) {
            accessToken = null;
            loginMessage.textContent = error.message || 'Login gagal. Periksa koneksi dan kredensial.';
        } finally {
            button.disabled = false;
        }
    }

    async function handleInventorySubmit(form) {
        const id = form.dataset.id;
        const formData = new FormData(form);
        const body = {
            name: String(formData.get('name') ?? '').trim(),
            code: String(formData.get('code') ?? '').trim(),
            category: String(formData.get('category') ?? '').trim(),
            emoji: String(formData.get('emoji') ?? '').trim(),
            total: Number(formData.get('total')),
            duration_minutes: Number(formData.get('duration_minutes')),
            image_url: String(formData.get('image_url') ?? '').trim(),
            return_note: String(formData.get('return_note') ?? '').trim(),
        };
        await request(`/inventory${id ? `/${encodeURIComponent(id)}` : ''}`, {
            method: id ? 'PUT' : 'POST',
            body,
        });
        showNotice(id ? 'Barang berhasil diperbarui.' : 'Barang berhasil ditambahkan.');
        await loadPage('inventory');
    }

    async function handleProfileSubmit(form) {
        const id = form.dataset.id;
        const formData = new FormData(form);
        await request(`/profiles/${encodeURIComponent(id)}`, {
            method: 'PUT',
            body: {
                name: String(formData.get('name') ?? '').trim(),
                alamat: String(formData.get('alamat') ?? '').trim(),
            },
        });
        showNotice('Profil berhasil diperbarui.');
        await loadPage('profile');
    }

    async function handleAction(button) {
        const { action, id } = button.dataset;
        const loan = loanRecords.find((entry) => entry.id === id);
        const item = inventoryItems.find((entry) => entry.id === id);
        button.disabled = true;

        try {
            if (action === 'edit-inventory' && item) {
                renderInventory(item);
                pageContent.querySelector('#inventory-form')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
                return;
            }
            if (action === 'cancel-edit') {
                renderInventory();
                return;
            }
            if (action === 'deactivate-inventory' && item) {
                if (!window.confirm(`Nonaktifkan barang "${item.name}"?`)) return;
                await request(`/inventory/${encodeURIComponent(id)}`, { method: 'DELETE' });
                showNotice('Barang berhasil dinonaktifkan.');
                await loadPage('inventory');
                return;
            }
            if (action === 'toggle-account') {
                const account = accounts.find((entry) => entry.id === id);
                if (!account || account.role === 'admin') return;
                const active = button.dataset.active === 'true';
                let reason = '';
                if (active) {
                    if (!window.confirm(`Aktifkan akun ${accountRoleLabels[account.role].toLowerCase()} ini?`)) return;
                } else {
                    reason = await requestDeactivationReason(account);
                    if (reason === null) return;
                }
                await request(`/accounts/${encodeURIComponent(id)}/active`, {
                    method: 'PUT',
                    body: { active, reason },
                });
                showNotice(`Akun ${accountRoleLabels[account.role].toLowerCase()} berhasil ${active ? 'diaktifkan' : 'dinonaktifkan'}.`);
                await loadPage('accounts');
                return;
            }
            if (action === 'edit-note' && loan) {
                const note = window.prompt('Catatan peminjaman:', loan.note ?? '');
                if (note === null) return;
                await request(`/loans/${encodeURIComponent(id)}/note`, {
                    method: 'PATCH',
                    body: { note },
                });
                showNotice('Catatan peminjaman berhasil diperbarui.');
                await loadPage('loans');
                return;
            }
            if (action === 'reject-loan' && loan) {
                if (!window.confirm(`Tolak pengajuan ${loan.item_name} oleh ${loan.borrower_name}?`)) return;
                await request(`/loans/${encodeURIComponent(id)}/reject`, { method: 'POST' });
                showNotice('Pengajuan peminjaman ditolak.');
                await loadPage('loans');
                return;
            }
            if (action === 'return-loan' && loan) {
                if (!window.confirm(`Catat barang ${loan.item_name} telah dikembalikan?`)) return;
                await request(`/loans/${encodeURIComponent(id)}/returned`, { method: 'PATCH' });
                showNotice('Pengembalian berhasil dicatat.');
                await loadPage('loans');
                return;
            }
            if (action === 'delete-loan' && loan) {
                if (!window.confirm('Hapus riwayat peminjaman ini? Tindakan ini tidak dapat dibatalkan.')) return;
                await request(`/loans/${encodeURIComponent(id)}`, { method: 'DELETE' });
                showNotice('Riwayat peminjaman berhasil dihapus.');
                await loadPage('loans');
            }
        } catch (error) {
            showNotice(error.message, true);
        } finally {
            button.disabled = false;
        }
    }

    loginForm.addEventListener('submit', handleLogin);

    logoutButton.addEventListener('click', async () => {
        logoutButton.disabled = true;
        await signOut('Anda telah keluar dari portal administrator.');
        logoutButton.disabled = false;
    });

    navigation.addEventListener('click', async (event) => {
        const button = event.target.closest('[data-page]');
        if (button) await loadPage(button.dataset.page);
    });

    pageContent.addEventListener('submit', async (event) => {
        event.preventDefault();
        const form = event.target;
        const submitButton = form.querySelector('button[type="submit"]');
        if (submitButton) submitButton.disabled = true;
        try {
            if (form.id === 'inventory-form') await handleInventorySubmit(form);
            if (form.id === 'profile-form') await handleProfileSubmit(form);
        } catch (error) {
            showNotice(error.message, true);
        } finally {
            if (submitButton) submitButton.disabled = false;
        }
    });

    pageContent.addEventListener('click', async (event) => {
        const roleButton = event.target.closest('[data-account-role]');
        if (roleButton) {
            accountRoleFilter = roleButton.dataset.accountRole;
            renderAccounts();
            return;
        }
        const button = event.target.closest('[data-action]');
        if (button) await handleAction(button);
    });
})();
