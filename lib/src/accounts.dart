part of '../main.dart';

class _StudentsPage extends StatefulWidget {
  const _StudentsPage({
    required this.backend,
    required this.roleFilter,
    required this.searchQuery,
    required this.active,
    this.onManageOptions,
  });

  final AccountBackend backend;
  final String roleFilter;
  final String searchQuery;
  final bool active;
  final VoidCallback? onManageOptions;

  @override
  State<_StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<_StudentsPage> {
  StreamSubscription<List<LocalAccount>>? _subscription;
  List<LocalAccount> _accounts = [];
  Object? _error;
  bool _loading = true;

  AccountBackend get backend => widget.backend;
  String get roleFilter => widget.roleFilter;
  VoidCallback? get onManageOptions => widget.onManageOptions;
  String get roleLabel => switch (roleFilter) {
    'admin' => 'Administrator',
    'dosen' => 'Dosen',
    _ => 'Mahasiswa',
  };

  @override
  void initState() {
    super.initState();
    _watchProfiles();
    if (!widget.active) _subscription?.pause();
  }

  @override
  void didUpdateWidget(covariant _StudentsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _subscription?.cancel();
      _loading = true;
      _error = null;
      _watchProfiles();
    } else if (oldWidget.active != widget.active) {
      if (widget.active) {
        _subscription?.resume();
      } else {
        _subscription?.pause();
      }
    }
  }

  void _watchProfiles() {
    _subscription = widget.backend.watchProfiles().listen(
      (accounts) {
        if (!mounted) return;
        setState(() {
          _accounts = accounts;
          _error = null;
          _loading = false;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _error = error;
          _loading = false;
        });
      },
    );
    if (!widget.active) _subscription?.pause();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _showAccountProfile(
    BuildContext context,
    LocalAccount account,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: FutureBuilder<Map<String, dynamic>>(
            future: backend.loadProfile(account.uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: _StatusStrip(
                    title: 'Biodata gagal dimuat',
                    detail: _authError(snapshot.error!),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const SizedBox(
                  height: 260,
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final profile = snapshot.data!;
              final isStudent = account.role == 'mhs';
              final isLecturer = account.role == 'dosen';
              final photoPath = profile['photo_path'] as String? ?? '';
              final ktmPath = profile['ktm_path'] as String? ?? '';
              Widget profileImage(
                String path, {
                required bool ktm,
                required String key,
                required String title,
              }) {
                if (path.isEmpty) {
                  return Container(
                    key: ValueKey('$key-empty'),
                    height: ktm ? 150 : 88,
                    width: ktm ? double.infinity : 88,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      ktm ? Icons.credit_card_outlined : Icons.person_outline,
                      size: 32,
                    ),
                  );
                }
                return FutureBuilder<Uint8List?>(
                  future: backend.loadProfileImage(path),
                  builder: (context, imageSnapshot) {
                    if (imageSnapshot.hasError) {
                      return const Text('Gambar tidak dapat dimuat.');
                    }
                    if (!imageSnapshot.hasData) {
                      return const SizedBox(
                        height: 100,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    final bytes = imageSnapshot.data;
                    if (bytes == null) {
                      return const Text('Gambar belum tersedia.');
                    }
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: ValueKey(key),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showImagePreview(
                          context,
                          bytes: bytes,
                          title: title,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            bytes,
                            height: ktm ? 190 : 88,
                            width: ktm ? double.infinity : 88,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  },
                );
              }

              String value(String key) {
                final raw = profile[key] as String? ?? '';
                return raw.trim().isEmpty ? 'Belum dilengkapi' : raw;
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.badge_outlined, color: _bluePrimary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Biodata ${isStudent ? 'Mahasiswa' : 'Dosen'}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            profileImage(
                              photoPath,
                              ktm: false,
                              key: 'managed-account-profile-photo-preview',
                              title: 'Foto profil ${value('name')}',
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    value('name'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(value('email')),
                                  if (isStudent)
                                    Text(
                                      profile['school_email_verified'] == true
                                          ? 'Email mahasiswa terverifikasi'
                                          : 'Email mahasiswa belum terverifikasi',
                                      style: TextStyle(
                                        color:
                                            profile['school_email_verified'] ==
                                                true
                                            ? _emeraldAccent
                                            : _textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (final detail in [
                          if (isStudent) ...const [
                            ('NIM', 'nim', Icons.numbers_rounded),
                            ('Program studi', 'prodi', Icons.school_outlined),
                            (
                              'Angkatan / semester',
                              'angkatan',
                              Icons.event_outlined,
                            ),
                            ('Kode kelas', 'kelas', Icons.class_outlined),
                          ],
                          if (isLecturer) ...const [
                            ('NIDN', 'nidn', Icons.badge_outlined),
                            ('NIP', 'nip', Icons.badge_outlined),
                          ],
                          ('Alamat', 'alamat', Icons.location_on_outlined),
                        ])
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(detail.$3, color: _bluePrimary),
                            title: Text(detail.$1),
                            subtitle: Text(value(detail.$2)),
                          ),
                        if (isStudent) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Foto KTM',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          profileImage(
                            ktmPath,
                            ktm: true,
                            key: 'student-ktm-photo-preview',
                            title: 'Foto KTM ${value('name')}',
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _setAccountActive(
    BuildContext context,
    LocalAccount account,
  ) async {
    final nextActive = !account.isActive;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) =>
          _AccountActivationDialog(account: account, activate: nextActive),
    );
    if (reason == null) return;
    try {
      await backend.setAccountActive(account.uid, nextActive, reason: reason);
      if (context.mounted) {
        _showSnackBar(
          context,
          nextActive
              ? 'Akun ${account.email} diaktifkan kembali.'
              : 'Akun ${account.email} dinonaktifkan.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showSnackBar(
          context,
          'Status akun gagal diubah: ${_authError(error)}',
        );
      }
    }
  }

  Future<void> _editStudentAcademics(
    BuildContext context,
    LocalAccount account,
  ) async {
    try {
      final values = await backend.loadProfile(account.uid);
      final options = await backend.loadStudentProfileOptions();
      if (!context.mounted) return;
      final selected = await showDialog<(String, String, String)>(
        context: context,
        builder: (context) => _StudentAcademicEditorDialog(
          studentName: account.name,
          options: options,
          initialProgram: values['prodi'] as String? ?? '',
          initialYear: values['angkatan'] as String? ?? '',
          initialClass: values['kelas'] as String? ?? '',
        ),
      );
      if (selected == null) return;
      await backend.updateStudentAcademicProfile(
        uid: account.uid,
        prodi: selected.$1,
        angkatan: selected.$2,
        kelas: selected.$3,
      );
      if (context.mounted) {
        _showSnackBar(
          context,
          'Data akademik ${account.name} berhasil diperbarui.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showSnackBar(
          context,
          'Data akademik gagal diperbarui: ${_authError(error)}',
        );
      }
    }
  }

  Future<void> _editLecturerIdentifiers(
    BuildContext context,
    LocalAccount account,
  ) async {
    final selected = await showDialog<(String, String)>(
      context: context,
      builder: (context) => _LecturerIdentifiersDialog(
        lecturerName: account.name,
        initialNidn: account.nidn,
        initialNip: account.nip,
      ),
    );
    if (selected == null) return;
    try {
      await backend.updateLecturerIdentifiers(
        uid: account.uid,
        nidn: selected.$1,
        nip: selected.$2,
      );
      if (context.mounted) {
        _showSnackBar(
          context,
          'Data dosen ${account.name} berhasil diperbarui.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showSnackBar(
          context,
          'Data dosen gagal diperbarui: ${_authError(error)}',
        );
      }
    }
  }

  Future<void> _deleteManagedAccount(
    BuildContext context,
    LocalAccount account,
  ) async {
    final roleName = account.role == 'dosen' ? 'dosen' : 'mahasiswa';
    var emailMatches = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          icon: Icon(
            Icons.person_remove_alt_1_rounded,
            color: Theme.of(dialogContext).colorScheme.error,
          ),
          title: Text('Hapus akun $roleName?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Akun ${account.email} akan dihapus permanen dari Supabase Authentication dan profilnya. Riwayat pinjaman yang sudah selesai tetap tersimpan tanpa identitas peminjam. Pinjaman yang belum selesai harus diselesaikan terlebih dahulu.',
                ),
                const SizedBox(height: 16),
                Text(
                  'Ketik alamat email akun untuk mengonfirmasi:',
                  style: TextStyle(
                    color: Theme.of(dialogContext).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('delete-account-confirm-email'),
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: account.email,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) => setDialogState(() {
                    emailMatches = value.trim() == account.email;
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const ValueKey('confirm-delete-account'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: emailMatches
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Hapus permanen'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    try {
      final warning = await backend.deleteManagedAccount(account.uid);
      if (context.mounted) {
        _showSnackBar(
          context,
          warning ?? 'Akun ${account.email} berhasil dihapus.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showSnackBar(context, 'Akun gagal dihapus: ${_authError(error)}');
      }
    }
  }

  Widget _accountCard(BuildContext context, LocalAccount account) {
    final colors = Theme.of(context).colorScheme;
    final lastSeen = account.lastSeenAt?.toLocal();
    final now = DateTime.now();
    final online =
        lastSeen != null &&
        now.difference(lastSeen) <= const Duration(minutes: 2) &&
        !now.isBefore(lastSeen);
    final accountIdentityDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          account.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          account.email,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
        ),
        if (account.role == 'mhs')
          Text(
            account.schoolEmailVerified
                ? 'Email mahasiswa: ${account.schoolEmail}'
                : 'Email mahasiswa belum diverifikasi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: account.schoolEmailVerified
                  ? const Color(0xFF047857)
                  : _textMuted,
              fontSize: 10,
            ),
          ),
        if (account.role == 'mhs')
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GitHubLogoIcon(
                key: ValueKey('account-github-logo'),
                size: 13,
                color: Color(0xFF24292F),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  account.githubUsername.isEmpty
                      ? 'GitHub: nama pengguna tidak tersedia'
                      : 'GitHub: @${account.githubUsername}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        if (account.role == 'dosen' &&
            (account.nidn.isNotEmpty || account.nip.isNotEmpty))
          Text(
            [
              if (account.nidn.isNotEmpty) 'NIDN ${account.nidn}',
              if (account.nip.isNotEmpty) 'NIP ${account.nip}',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
          ),
      ],
    );
    final presence = _AdminPresenceBadge(lastSeenAt: lastSeen, online: online);
    final accountDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [accountIdentityDetails, const SizedBox(height: 7), presence],
    );
    final roleChip = Chip(
      visualDensity: VisualDensity.compact,
      label: Text(
        account.role == 'admin'
            ? 'Administrator'
            : account.role == 'dosen'
            ? 'Dosen · ${account.isActive ? 'Aktif' : 'Nonaktif'}'
            : account.isActive
            ? 'Mahasiswa · Aktif'
            : 'Mahasiswa · Nonaktif',
      ),
    );
    final avatar = _AccountAvatar(account: account, backend: backend);
    final actions = Wrap(
      spacing: 0,
      children: [
        if (account.role == 'dosen')
          IconButton(
            key: ValueKey('edit-lecturer-data-${account.uid}'),
            tooltip: 'Ubah data dosen',
            onPressed: () => _editLecturerIdentifiers(context, account),
            icon: const Icon(Icons.edit_note_rounded, color: _bluePrimary),
          ),
        if (account.role == 'mhs')
          IconButton(
            key: ValueKey('edit-student-academics-${account.uid}'),
            tooltip: 'Edit data akademik',
            onPressed: () => _editStudentAcademics(context, account),
            icon: const Icon(Icons.edit_note_rounded, color: _bluePrimary),
          ),
        if (account.role == 'mhs' || account.role == 'dosen')
          IconButton(
            key: ValueKey(
              '${account.role == 'mhs' ? 'view-student' : 'view-lecturer'}-profile-${account.uid}',
            ),
            tooltip: 'Lihat biodata akun',
            onPressed: () => _showAccountProfile(context, account),
            icon: const Icon(Icons.badge_outlined, color: _bluePrimary),
          ),
        if (account.role == 'mhs' || account.role == 'dosen')
          IconButton(
            tooltip: account.isActive ? 'Nonaktifkan akun' : 'Aktifkan akun',
            onPressed: () => _setAccountActive(context, account),
            icon: Icon(
              account.isActive
                  ? Icons.person_off_outlined
                  : Icons.person_outline_rounded,
              color: account.isActive ? colors.error : _emeraldAccent,
            ),
          ),
        if (account.role == 'mhs' || account.role == 'dosen')
          IconButton(
            key: ValueKey(
              '${account.role == 'mhs' ? 'delete-student' : 'delete-lecturer'}-account-${account.uid}',
            ),
            tooltip: 'Hapus akun $roleLabel secara permanen',
            onPressed: () => _deleteManagedAccount(context, account),
            icon: Icon(Icons.delete_outline_rounded, color: colors.error),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final identity = Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(child: accountIdentityDetails),
          ],
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: EdgeInsets.all(constraints.maxWidth < 640 ? 12 : 16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: constraints.maxWidth < 640
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identity,
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [presence, roleChip],
                    ),
                    const SizedBox(height: 2),
                    Align(alignment: Alignment.centerRight, child: actions),
                  ],
                )
              : Row(
                  children: [
                    avatar,
                    const SizedBox(width: 14),
                    Expanded(child: accountDetails),
                    roleChip,
                    actions,
                  ],
                ),
        );
      },
    );
  }

  Future<void> _showProvisionDialog(BuildContext context) async {
    final created = await showDialog<LocalAccount>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProvisionAccountDialog(backend: backend),
    );
    if (created != null && context.mounted) {
      _showSnackBar(
        context,
        'Akun ${created.email} (${created.role}) berhasil dibuat.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStudentList = roleFilter == 'mhs';
    final isLecturerList = roleFilter == 'dosen';
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PageTitle(
          title: widget.searchQuery.trim().isEmpty
              ? 'Kelola Akun $roleLabel'
              : 'Hasil Pencarian Akun',
          subtitle: widget.searchQuery.trim().isNotEmpty
              ? 'Hasil dari seluruh role berdasarkan nama atau email.'
              : isStudentList
              ? 'Tinjau email kampus tertaut, akun GitHub, dan data akademik.'
              : isLecturerList
              ? 'Kelola biodata, NIDN/NIP, dan status akun dosen.'
              : 'Tinjau akun Administrator yang memiliki akses ke portal.',
          trailing: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              if (isStudentList)
                OutlinedButton.icon(
                  key: const ValueKey('manage-student-profile-options'),
                  onPressed: onManageOptions,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Atur data akademik'),
                ),
              FilledButton.icon(
                key: const ValueKey('create-user-account'),
                onPressed: () => _showProvisionDialog(context),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Buat akun'),
              ),
            ],
          ),
        ),
        _buildAccountList(context),
      ],
    );
  }

  Widget _buildAccountList(BuildContext context) {
    if (_error != null) {
      return _StatusStrip(
        title: 'Daftar akun gagal dimuat',
        detail: _authError(_error!),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final query = widget.searchQuery.trim().toLowerCase();
    final accounts = _accounts.where((account) {
      if (query.isEmpty) return account.role == roleFilter;
      return account.name.toLowerCase().contains(query) ||
          account.email.toLowerCase().contains(query);
    }).toList();
    if (accounts.isEmpty) {
      return _StatusStrip(
        title: query.isEmpty
            ? 'Belum ada akun pada kategori ini'
            : 'Akun tidak ditemukan',
        detail: query.isEmpty
            ? 'Akun yang sesuai akan muncul di daftar ini.'
            : 'Coba kata kunci nama atau email lain.',
      );
    }
    return Column(
      children: [
        for (final account in accounts) _accountCard(context, account),
      ],
    );
  }
}

class _AccountActivationDialog extends StatefulWidget {
  const _AccountActivationDialog({
    required this.account,
    required this.activate,
  });

  final LocalAccount account;
  final bool activate;

  @override
  State<_AccountActivationDialog> createState() =>
      _AccountActivationDialogState();
}

class _AccountActivationDialogState extends State<_AccountActivationDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activate = widget.activate;
    return AlertDialog(
      icon: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: (activate ? _emeraldAccent : colors.error).withValues(
            alpha: .12,
          ),
          shape: BoxShape.circle,
        ),
        child: Icon(
          activate ? Icons.person_add_alt_1_rounded : Icons.person_off_rounded,
          color: activate ? _emeraldAccent : colors.error,
        ),
      ),
      title: Text(
        activate ? 'Aktifkan kembali akun?' : 'Nonaktifkan akun?',
        textAlign: TextAlign.center,
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                activate
                    ? 'Akun ${widget.account.name} dapat masuk kembali. '
                          'Alasan penonaktifan sebelumnya akan dihapus.'
                    : 'Akun ${widget.account.name} tidak dapat masuk selama '
                          'dinonaktifkan. Pastikan pinjaman yang belum selesai '
                          'sudah ditangani.',
                textAlign: TextAlign.center,
              ),
              if (!activate) ...[
                const SizedBox(height: 18),
                Text(
                  'Alasan penonaktifan',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('account-deactivation-reason'),
                  controller: _reason,
                  autofocus: true,
                  maxLength: 500,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Jelaskan alasan agar pemilik akun memahami.',
                    helperText: 'Alasan ini akan terlihat oleh pemilik akun.',
                    alignLabelWithHint: true,
                    filled: true,
                    fillColor: colors.surfaceContainerHighest.withValues(
                      alpha: .35,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    activate
                        ? Icons.info_outline_rounded
                        : Icons.shield_outlined,
                    size: 17,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      activate
                          ? 'Pengguna akan langsung kembali ke dashboard.'
                          : 'Riwayat akun tetap tersimpan. Perubahan ini '
                                'tidak menghapus data atau riwayat akun.',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('cancel-account-status-change'),
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          key: const ValueKey('confirm-account-status-change'),
          onPressed: !activate && _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
          icon: Icon(
            activate ? Icons.check_circle_outline_rounded : Icons.lock_rounded,
          ),
          label: Text(activate ? 'Aktifkan' : 'Nonaktifkan'),
          style: FilledButton.styleFrom(
            backgroundColor: activate ? _emeraldAccent : colors.error,
            foregroundColor: activate ? Colors.white : colors.onError,
          ),
        ),
      ],
    );
  }
}

class _AccountsPage extends StatefulWidget {
  const _AccountsPage({required this.backend, required this.active});

  final AccountBackend backend;
  final bool active;

  @override
  State<_AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<_AccountsPage> {
  String _role = 'mhs';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _manageProfileOptions() async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _StudentProfileOptionsDialog(backend: widget.backend),
    );
  }

  Widget _roleTab(
    BuildContext context,
    (String, String, IconData) option, {
    required double width,
    bool iconOnly = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final selected = _role == option.$1;
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? colors.primaryContainer : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(
            color: selected
                ? colors.primary.withValues(alpha: .28)
                : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('account-tab-${option.$1}'),
          onTap: () => setState(() => _role = option.$1),
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: iconOnly
                  ? Semantics(
                      label: option.$2,
                      button: true,
                      selected: selected,
                      child: Tooltip(
                        message: option.$2,
                        child: Icon(
                          option.$3,
                          size: 19,
                          color: selected
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          option.$3,
                          size: 16,
                          color: selected
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            option.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected
                                  ? colors.primary
                                  : colors.onSurface,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountSearch(BuildContext context, {bool phone = false}) {
    final colors = Theme.of(context).colorScheme;
    return TextField(
      key: const ValueKey('account-search'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: phone ? 'Cari akun' : 'Cari nama akun dari semua role',
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: phone,
        prefixIconConstraints: phone
            ? const BoxConstraints(minWidth: 38, minHeight: 42)
            : null,
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            const roles = [
              ('mhs', 'Mahasiswa', Icons.school_outlined),
              ('admin', 'Administrator', Icons.admin_panel_settings_outlined),
              ('dosen', 'Dosen', Icons.badge_outlined),
            ];
            final phone = constraints.maxWidth < 600;
            final compact = constraints.maxWidth < 760;
            final gap = 6.0;
            final selector = Row(
              key: const ValueKey('account-role-selector'),
              children: [
                for (var index = 0; index < roles.length; index++) ...[
                  if (index > 0) SizedBox(width: gap),
                  if (phone)
                    _roleTab(context, roles[index], width: 42, iconOnly: true)
                  else if (compact)
                    Expanded(
                      child: _roleTab(
                        context,
                        roles[index],
                        width: double.infinity,
                      ),
                    )
                  else
                    _roleTab(context, roles[index], width: 132),
                ],
              ],
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: phone
                  ? Row(
                      children: [
                        selector,
                        const SizedBox(width: 8),
                        Expanded(child: _accountSearch(context, phone: true)),
                      ],
                    )
                  : compact
                  ? Column(
                      children: [
                        selector,
                        const SizedBox(height: 10),
                        _accountSearch(context),
                      ],
                    )
                  : Row(
                      children: [
                        selector,
                        const SizedBox(width: 12),
                        Expanded(child: _accountSearch(context)),
                      ],
                    ),
            );
          },
        ),
        Expanded(
          child: _StudentsPage(
            backend: widget.backend,
            roleFilter: _role,
            searchQuery: _searchController.text,
            active: widget.active,
            onManageOptions: _manageProfileOptions,
          ),
        ),
      ],
    );
  }
}

class _LecturerIdentifiersDialog extends StatefulWidget {
  const _LecturerIdentifiersDialog({
    required this.lecturerName,
    required this.initialNidn,
    required this.initialNip,
  });

  final String lecturerName;
  final String initialNidn;
  final String initialNip;

  @override
  State<_LecturerIdentifiersDialog> createState() =>
      _LecturerIdentifiersDialogState();
}

class _LecturerIdentifiersDialogState
    extends State<_LecturerIdentifiersDialog> {
  late final _nidn = TextEditingController(text: widget.initialNidn);
  late final _nip = TextEditingController(text: widget.initialNip);

  @override
  void dispose() {
    _nidn.dispose();
    _nip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Ubah data dosen · ${widget.lecturerName}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('edit-lecturer-nidn'),
          controller: _nidn,
          maxLength: 40,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'NIDN (opsional)'),
        ),
        TextField(
          key: const ValueKey('edit-lecturer-nip'),
          controller: _nip,
          maxLength: 40,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'NIP (opsional)'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        key: const ValueKey('save-lecturer-identifiers'),
        onPressed: () =>
            Navigator.pop(context, (_nidn.text.trim(), _nip.text.trim())),
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _StudentAcademicEditorDialog extends StatefulWidget {
  const _StudentAcademicEditorDialog({
    required this.studentName,
    required this.options,
    required this.initialProgram,
    required this.initialYear,
    required this.initialClass,
  });

  final String studentName;
  final Map<String, List<StudentProfileOption>> options;
  final String initialProgram;
  final String initialYear;
  final String initialClass;

  @override
  State<_StudentAcademicEditorDialog> createState() =>
      _StudentAcademicEditorDialogState();
}

class _StudentAcademicEditorDialogState
    extends State<_StudentAcademicEditorDialog> {
  late String? _program = _initialValue('prodi', widget.initialProgram);
  late String? _year = _initialValue('angkatan', widget.initialYear);
  late String? _classCode = _initialValue('kelas', widget.initialClass);

  String? _initialValue(String kind, String value) =>
      (widget.options[kind] ?? const <StudentProfileOption>[]).any(
        (option) => option.isActive && option.value == value,
      )
      ? value
      : null;

  Widget _selector(
    String label,
    String kind,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    final options =
        (widget.options[kind] ?? const <StudentProfileOption>[])
            .where((option) => option.isActive)
            .map((option) => option.value)
            .toSet()
            .toList()
          ..sort();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey('admin-edit-student-$kind'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: options.isEmpty ? null : onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ubah data akademik'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pilih data yang disusun Administrator untuk ${widget.studentName}.',
          ),
          const SizedBox(height: 18),
          _selector('Program studi', 'prodi', _program, (value) {
            setState(() => _program = value);
          }),
          _selector('Angkatan / semester', 'angkatan', _year, (value) {
            setState(() => _year = value);
          }),
          _selector('Kode kelas', 'kelas', _classCode, (value) {
            setState(() => _classCode = value);
          }),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        key: const ValueKey('save-student-academics'),
        onPressed: _program == null || _year == null || _classCode == null
            ? null
            : () => Navigator.pop(context, (_program!, _year!, _classCode!)),
        child: const Text('Simpan perubahan'),
      ),
    ],
  );
}

class _StudentProfileOptionsDialog extends StatefulWidget {
  const _StudentProfileOptionsDialog({required this.backend});

  final AccountBackend backend;

  @override
  State<_StudentProfileOptionsDialog> createState() =>
      _StudentProfileOptionsDialogState();
}

class _StudentProfileOptionsDialogState
    extends State<_StudentProfileOptionsDialog> {
  late Future<Map<String, List<StudentProfileOption>>> _options;
  String _kind = 'prodi';

  static const _labels = {
    'prodi': 'Program studi',
    'angkatan': 'Angkatan / semester',
    'kelas': 'Kode kelas',
  };

  @override
  void initState() {
    super.initState();
    _options = widget.backend.loadStudentProfileOptions();
  }

  void _reload() {
    final options = widget.backend.loadStudentProfileOptions();
    setState(() {
      _options = options;
    });
  }

  Future<String?> _askValue({String? initialValue}) async {
    var value = initialValue ?? '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          initialValue == null
              ? 'Tambah ${_labels[_kind]!.toLowerCase()}'
              : 'Ubah pilihan',
        ),
        content: TextField(
          autofocus: true,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: _labels[_kind],
            border: const OutlineInputBorder(),
          ),
          onChanged: (text) => value = text,
          onSubmitted: (text) =>
              Navigator.pop(context, text.trim().isEmpty ? null : text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              value.trim().isEmpty ? null : value.trim(),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveOption(StudentProfileOption? option) async {
    final value = await _askValue(initialValue: option?.value);
    if (value == null || !mounted) return;
    try {
      await widget.backend.saveStudentProfileOption(
        id: option?.id,
        kind: _kind,
        value: value,
      );
      if (mounted) _reload();
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Pilihan gagal disimpan: ${_authError(error)}');
      }
    }
  }

  Future<void> _toggleOption(StudentProfileOption option) async {
    try {
      if (option.isActive) {
        await widget.backend.deactivateStudentProfileOption(option.id);
      } else {
        await widget.backend.saveStudentProfileOption(
          id: option.id,
          kind: option.kind,
          value: option.value,
        );
      }
      if (mounted) _reload();
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Pilihan gagal diperbarui: ${_authError(error)}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: _bluePrimary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Pilihan data akademik',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Text(
              'Susun pilihan yang akan digunakan mahasiswa saat melengkapi profil.',
              style: TextStyle(color: _textMuted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                for (final entry in _labels.entries)
                  ButtonSegment(value: entry.key, label: Text(entry.value)),
              ],
              selected: {_kind},
              onSelectionChanged: (value) =>
                  setState(() => _kind = value.first),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<Map<String, List<StudentProfileOption>>>(
                future: _options,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _StatusStrip(
                      title: 'Pilihan gagal dimuat',
                      detail: _authError(snapshot.error!),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final options = snapshot.data![_kind] ?? [];
                  if (options.isEmpty) {
                    return const Center(child: Text('Belum ada pilihan.'));
                  }
                  return ListView.separated(
                    itemCount: options.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final option = options[index];
                      return ListTile(
                        title: Text(option.value),
                        subtitle: option.isActive
                            ? null
                            : const Text('Tidak ditampilkan kepada mahasiswa'),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: option.isActive ? 'Ubah' : 'Aktifkan',
                              onPressed: option.isActive
                                  ? () => _saveOption(option)
                                  : () => _toggleOption(option),
                              icon: Icon(
                                option.isActive
                                    ? Icons.edit_outlined
                                    : Icons.restore_rounded,
                              ),
                            ),
                            if (option.isActive)
                              IconButton(
                                tooltip: 'Hapus dari pilihan mahasiswa',
                                onPressed: () => _toggleOption(option),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.red,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('add-student-profile-option'),
              onPressed: () => _saveOption(null),
              icon: const Icon(Icons.add_rounded),
              label: Text('Tambah ${_labels[_kind]!.toLowerCase()}'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AccountAvatar extends StatefulWidget {
  const _AccountAvatar({required this.account, required this.backend});

  final LocalAccount account;
  final AccountBackend backend;

  @override
  State<_AccountAvatar> createState() => _AccountAvatarState();
}

class _AccountAvatarState extends State<_AccountAvatar> {
  Future<Uint8List?>? _photoFuture;

  @override
  void initState() {
    super.initState();
    _loadPhoto();
  }

  @override
  void didUpdateWidget(covariant _AccountAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.photoPath != widget.account.photoPath ||
        oldWidget.account.uid != widget.account.uid) {
      _loadPhoto();
    }
  }

  void _loadPhoto() {
    final path = widget.account.photoPath;
    _photoFuture = path.isEmpty
        ? Future<Uint8List?>.value(null)
        : widget.backend.loadProfileImage(path);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<Uint8List?>(
      future: _photoFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final avatar = CircleAvatar(
          radius: 22,
          backgroundColor: colors.primaryContainer,
          foregroundImage: bytes == null ? null : MemoryImage(bytes),
          child: bytes == null
              ? Icon(Icons.person_rounded, color: colors.primary)
              : null,
        );
        if (bytes == null || snapshot.hasError) return avatar;
        return Tooltip(
          message: 'Lihat foto profil ${widget.account.name}',
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              key: ValueKey('account-avatar-${widget.account.uid}'),
              customBorder: const CircleBorder(),
              onTap: () => _showImagePreview(
                context,
                bytes: bytes,
                title: 'Foto profil ${widget.account.name}',
              ),
              child: avatar,
            ),
          ),
        );
      },
    );
  }
}

class _ProvisionAccountDialog extends StatefulWidget {
  const _ProvisionAccountDialog({required this.backend});

  final AccountBackend backend;

  @override
  State<_ProvisionAccountDialog> createState() =>
      _ProvisionAccountDialogState();
}

class _ProvisionAccountDialogState extends State<_ProvisionAccountDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _role = 'mhs';
  bool _submitting = false;
  String? _submitError;

  Widget _labeledField({
    required String label,
    required Widget field,
    String? helper,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 7),
            child: Text(
              label,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          field,
          if (helper != null) ...[
            const SizedBox(height: 5),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                helper,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final created = await widget.backend.provisionAccount(
        email: _email.text.trim(),
        password: _password.text,
        name: _name.text.trim(),
        role: _role,
      );
      if (mounted) Navigator.pop(context, created);
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _submitError = 'Gagal membuat akun: ${_authError(error)}';
        });
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.width < 520;
    final colors = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 32,
        vertical: 24,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: math.max(240, screenSize.height - 48),
        ),
        child: Material(
          color: colors.surface,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 20 : 28),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Buat akun pengguna',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Buat akun Mahasiswa, Dosen, atau Administrator.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 18 : 24),
                  _labeledField(
                    label: 'Nama lengkap',
                    field: TextFormField(
                      key: const ValueKey('provision-name'),
                      controller: _name,
                      enabled: !_submitting,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        hintText: 'Masukkan nama lengkap',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nama wajib diisi.'
                          : null,
                    ),
                  ),
                  _labeledField(
                    label: 'Email',
                    field: TextFormField(
                      key: const ValueKey('provision-email'),
                      controller: _email,
                      enabled: !_submitting,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        hintText: 'nama@contoh.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (value) =>
                          value == null || !value.contains('@')
                          ? 'Email tidak valid.'
                          : null,
                    ),
                  ),
                  _labeledField(
                    label: 'Kata sandi sementara',
                    helper: 'Gunakan minimal 8 karakter.',
                    field: TextFormField(
                      key: const ValueKey('provision-password'),
                      controller: _password,
                      enabled: !_submitting,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        hintText: 'Masukkan kata sandi',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                      validator: (value) => value == null || value.length < 8
                          ? 'Minimal 8 karakter.'
                          : null,
                    ),
                  ),
                  _labeledField(
                    label: 'Jenis akun',
                    field: DropdownButtonFormField<String>(
                      key: const ValueKey('provision-role'),
                      initialValue: _role,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'mhs',
                          child: Text('Mahasiswa'),
                        ),
                        DropdownMenuItem(
                          value: 'admin',
                          child: Text('Administrator'),
                        ),
                        DropdownMenuItem(value: 'dosen', child: Text('Dosen')),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) {
                              if (value != null) setState(() => _role = value);
                            },
                    ),
                  ),
                  if (_submitError != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: colors.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _submitError!,
                              style: TextStyle(
                                color: colors.onErrorContainer,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 8 : 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cancelButton = OutlinedButton(
                        key: const ValueKey('provision-cancel'),
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text('Batal'),
                      );
                      final createButton = FilledButton.icon(
                        key: const ValueKey('provision-submit'),
                        onPressed: _submitting ? null : _createAccount,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.person_add_alt_1_rounded),
                        label: Text(
                          _submitting ? 'Membuat akun...' : 'Buat akun',
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      );
                      if (constraints.maxWidth < 400) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            createButton,
                            const SizedBox(height: 10),
                            cancelButton,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: cancelButton),
                          const SizedBox(width: 12),
                          Expanded(child: createButton),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// PROFIL PAGE
// ==========================================
class _AdminPresenceBadge extends StatelessWidget {
  const _AdminPresenceBadge({required this.lastSeenAt, required this.online});

  final DateTime? lastSeenAt;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? const Color(0xFF15803D) : const Color(0xFFDC2626);
    final timestamp = lastSeenAt == null
        ? 'Belum pernah online'
        : 'Terakhir online ${lastSeenAt!.day.toString().padLeft(2, '0')}/'
              '${lastSeenAt!.month.toString().padLeft(2, '0')}/'
              '${lastSeenAt!.year} '
              '${lastSeenAt!.hour.toString().padLeft(2, '0')}:'
              '${lastSeenAt!.minute.toString().padLeft(2, '0')}';
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                online ? 'ONLINE' : 'OFFLINE',
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .35,
                ),
              ),
            ],
          ),
        ),
        Text(
          timestamp,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _PasswordChangeCard extends StatefulWidget {
  const _PasswordChangeCard({required this.backend});

  final AccountBackend backend;

  @override
  State<_PasswordChangeCard> createState() => _PasswordChangeCardState();
}

class _PasswordChangeCardState extends State<_PasswordChangeCard> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _saving = false;

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.backend.updatePassword(_password.text);
      if (!mounted) return;
      _password.clear();
      _confirmation.clear();
      _showSnackBar(context, 'Kata sandi berhasil diperbarui di Supabase.');
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal mengganti kata sandi: ${_authError(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.primary,
                      child: const Icon(Icons.lock_reset_rounded),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ganti kata sandi',
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Perbarui keamanan akun Anda.',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('profile-new-password'),
                  controller: _password,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Kata sandi baru',
                    prefixIcon: Icon(Icons.password_rounded),
                  ),
                  validator: (value) => value == null || value.length < 8
                      ? 'Gunakan minimal 8 karakter.'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const ValueKey('profile-confirm-password'),
                  controller: _confirmation,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _changePassword(),
                  decoration: const InputDecoration(
                    labelText: 'Ulangi kata sandi baru',
                    prefixIcon: Icon(Icons.check_circle_outline_rounded),
                  ),
                  validator: (value) => value != _password.text
                      ? 'Konfirmasi kata sandi belum sama.'
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  'Kata sandi diperbarui melalui Supabase Auth menggunakan '
                  'sesi akun yang sedang aktif.',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey('profile-change-password'),
                  onPressed: _saving ? null : _changePassword,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.key_rounded),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan kata sandi'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSectionHeading extends StatelessWidget {
  const _ProfileSectionHeading({
    required this.title,
    required this.subtitle,
    this.icon = Icons.account_circle_outlined,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceSettingsCard extends StatelessWidget {
  const _AppearanceSettingsCard({required this.account, required this.backend});

  final LocalAccount account;
  final AccountBackend backend;

  void _update(
    BuildContext context, {
    ThemeMode? themeMode,
    String? fontChoice,
    double? fontScale,
    String? backgroundChoice,
    bool? notificationsEnabled,
    bool? clockVisible,
    String? clockFontChoice,
    double? clockFontScale,
    String? clockBackgroundChoice,
    bool persist = true,
  }) {
    _updateDisplaySettings(
      context,
      account: account,
      backend: backend,
      themeMode: themeMode,
      fontChoice: fontChoice,
      fontScale: fontScale,
      backgroundChoice: backgroundChoice,
      notificationsEnabled: notificationsEnabled,
      clockVisible: clockVisible,
      clockFontChoice: clockFontChoice,
      clockFontScale: clockFontScale,
      clockBackgroundChoice: clockBackgroundChoice,
      persist: persist,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = _DisplaySettingsScope.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: settings.accentColor.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      color: settings.accentColor,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tampilan aplikasi',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Personalisasi warna, teks, dan jam.',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (settings.loadError != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    settings.loadError!,
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _SettingsGroup(
                title: 'Tampilan',
                subtitle: 'Atur tema dan kenyamanan membaca.',
                children: [
                  _SettingsSwitchTile(
                    icon: settings.themeMode == ThemeMode.dark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    title: 'Mode gelap',
                    subtitle: settings.themeMode == ThemeMode.dark
                        ? 'Tampilan gelap aktif'
                        : 'Tampilan terang aktif',
                    value: settings.themeMode == ThemeMode.dark,
                    onChanged: (enabled) => _update(
                      context,
                      themeMode: enabled ? ThemeMode.dark : ThemeMode.light,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsDropdownField(
                    label: 'Jenis font',
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('appearance-font-choice'),
                      isExpanded: true,
                      initialValue: settings.fontChoice,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.font_download_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'System',
                          child: Text('Default sistem'),
                        ),
                        DropdownMenuItem(
                          value: 'Roboto',
                          child: Text('Roboto'),
                        ),
                        DropdownMenuItem(value: 'Lato', child: Text('Lato')),
                        DropdownMenuItem(
                          value: 'Open Sans',
                          child: Text('Open Sans'),
                        ),
                        DropdownMenuItem(
                          value: 'Montserrat',
                          child: Text('Montserrat'),
                        ),
                        DropdownMenuItem(
                          value: 'Poppins',
                          child: Text('Poppins'),
                        ),
                        DropdownMenuItem(
                          value: 'Merriweather',
                          child: Text('Merriweather'),
                        ),
                        DropdownMenuItem(
                          value: 'Source Code Pro',
                          child: Text('Source Code Pro'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) _update(context, fontChoice: value);
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SettingsSlider(
                    key: const ValueKey('appearance-font-scale'),
                    icon: Icons.text_fields_rounded,
                    title: 'Ukuran font',
                    value: settings.fontScale,
                    min: .85,
                    max: 1.5,
                    divisions: 13,
                    onChanged: (value) =>
                        _update(context, fontScale: value, persist: false),
                    onChangeEnd: (value) => _update(context, fontScale: value),
                  ),
                  const SizedBox(height: 8),
                  _SettingsDropdownField(
                    label: 'Tema warna',
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('appearance-background-choice'),
                      isExpanded: true,
                      initialValue: settings.backgroundChoice,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.palette_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Ocean',
                          child: Text('Ocean blue'),
                        ),
                        DropdownMenuItem(
                          value: 'Lavender',
                          child: Text('Lavender'),
                        ),
                        DropdownMenuItem(
                          value: 'Forest',
                          child: Text('Forest green'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          _update(context, backgroundChoice: value);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SettingsGroup(
                title: 'Notifikasi & jam',
                subtitle: 'Pilih pengingat dan tampilan waktu lokal.',
                children: [
                  _SettingsSwitchTile(
                    key: const ValueKey('appearance-deadline-notifications'),
                    icon: Icons.notifications_active_outlined,
                    title: 'Notifikasi tenggat',
                    subtitle: 'Pengingat pinjaman mendekati batas waktu',
                    value: settings.notificationsEnabled,
                    onChanged: (enabled) =>
                        _update(context, notificationsEnabled: enabled),
                  ),
                  const SizedBox(height: 6),
                  _SettingsSwitchTile(
                    key: const ValueKey('appearance-clock-visible'),
                    icon: Icons.schedule_rounded,
                    title: 'Tampilkan jam WIB',
                    subtitle: 'Hari, tanggal, dan waktu lokal',
                    value: settings.clockVisible,
                    onChanged: (visible) =>
                        _update(context, clockVisible: visible),
                  ),
                  if (settings.clockVisible) ...[
                    const SizedBox(height: 10),
                    _SettingsDropdownField(
                      label: 'Font jam dan tanggal',
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('appearance-clock-font-choice'),
                        isExpanded: true,
                        initialValue: settings.clockFontChoice,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.access_time_rounded),
                        ),
                        items: [
                          for (final font in _DisplaySettings.fontChoices)
                            DropdownMenuItem(
                              value: font,
                              child: Text(
                                font == 'System' ? 'Default sistem' : font,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            _update(context, clockFontChoice: value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SettingsSlider(
                      key: const ValueKey('appearance-clock-font-scale'),
                      icon: Icons.text_fields_rounded,
                      title: 'Ukuran font jam',
                      value: settings.clockFontScale,
                      min: .8,
                      max: 1.6,
                      divisions: 16,
                      onChanged: (value) => _update(
                        context,
                        clockFontScale: value,
                        persist: false,
                      ),
                      onChangeEnd: (value) =>
                          _update(context, clockFontScale: value),
                    ),
                    const SizedBox(height: 8),
                    _SettingsDropdownField(
                      label: 'Latar widget jam',
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('appearance-clock-background'),
                        isExpanded: true,
                        initialValue: settings.clockBackgroundChoice,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.wallpaper_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Surface',
                            child: Text('Ikuti tema aplikasi'),
                          ),
                          DropdownMenuItem(
                            value: 'Ocean',
                            child: Text('Ocean'),
                          ),
                          DropdownMenuItem(
                            value: 'Lavender',
                            child: Text('Lavender'),
                          ),
                          DropdownMenuItem(
                            value: 'Forest',
                            child: Text('Forest'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            _update(context, clockBackgroundChoice: value);
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsDropdownField extends StatelessWidget {
  const _SettingsDropdownField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 19, color: colors.primary),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch.adaptive(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _SettingsSlider extends StatelessWidget {
  const _SettingsSlider({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final percent = (value * 100).round();
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 19, color: colors.primary),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$percent%',
                style: TextStyle(
                  color: colors.onPrimaryContainer,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: '$percent%',
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}
