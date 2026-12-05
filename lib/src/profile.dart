part of '../main.dart';

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({
    required this.account,
    required this.backend,
    required this.onPhotoChanged,
    required this.active,
  });

  final LocalAccount account;
  final AccountBackend backend;
  final ValueChanged<Uint8List?> onPhotoChanged;
  final bool active;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  final _name = TextEditingController();
  final _schoolEmail = TextEditingController();
  final _nim = TextEditingController();
  final _nidn = TextEditingController();
  final _nip = TextEditingController();
  final _prodi = TextEditingController();
  final _angkatan = TextEditingController();
  final _kelas = TextEditingController();
  final _alamat = TextEditingController();
  final _picker = ImagePicker();
  StreamSubscription<bool>? _schoolEmailSubscription;
  bool _loading = true;
  bool _saving = false;
  bool _sendingSchoolEmail = false;
  bool _schoolEmailVerified = false;
  String? _error;
  String? _pendingSchoolEmail;
  String _photoUrl = '';
  String _ktmUrl = '';
  Uint8List? _photoBytes;
  Uint8List? _ktmBytes;
  bool _photoChanged = false;
  bool _ktmChanged = false;
  bool _removePhoto = false;
  Map<String, List<StudentProfileOption>> _profileOptions = const {
    'prodi': [],
    'angkatan': [],
    'kelas': [],
  };

  bool get _administrator => widget.account.role == 'admin';
  bool get _student => widget.account.role == 'mhs';
  bool get _lecturer => widget.account.role == 'dosen';

  Widget _profileField({
    Key? key,
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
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
          TextField(
            key: key,
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            decoration: const InputDecoration(
              hintText: 'Masukkan informasi',
              floatingLabelBehavior: FloatingLabelBehavior.never,
            ),
          ),
        ],
      ),
    );
  }

  Widget _academicDropdown({
    required String label,
    required String kind,
    required TextEditingController controller,
  }) {
    final options = [
      for (final option
          in _profileOptions[kind] ?? const <StudentProfileOption>[])
        if (option.isActive) option.value,
      if (controller.text.isNotEmpty &&
          !(_profileOptions[kind] ?? const <StudentProfileOption>[]).any(
            (option) => option.value == controller.text,
          ))
        controller.text,
    ];
    final currentValue = options.contains(controller.text)
        ? controller.text
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            key: ValueKey('student-profile-choice-$kind'),
            initialValue: currentValue,
            isExpanded: true,
            decoration: InputDecoration(
              hintText: options.isEmpty
                  ? 'Belum ada pilihan dari administrator'
                  : 'Pilih $label',
              prefixIcon: const Icon(Icons.arrow_drop_down_circle_outlined),
            ),
            items: [
              for (final option in options.toSet())
                DropdownMenuItem(value: option, child: Text(option)),
            ],
            onChanged: _saving || options.isEmpty
                ? null
                : (value) => setState(() => controller.text = value ?? ''),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _name.text = widget.account.name;
    _loadProfile();
    if (_student) {
      _schoolEmailSubscription = widget.backend
          .watchVerifiedSchoolEmail(widget.account.uid)
          .listen(
            (verified) {
              if (!mounted) return;
              setState(() {
                _schoolEmailVerified = verified;
                if (verified) _pendingSchoolEmail = null;
              });
            },
            onError: (Object error) {
              if (mounted) {
                setState(
                  () => _error =
                      'Status verifikasi email tidak dapat diperbarui: '
                      '${_authError(error)}',
                );
              }
            },
          );
      if (!widget.active) {
        _schoolEmailSubscription?.pause();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      _schoolEmailSubscription?.resume();
    } else {
      _schoolEmailSubscription?.pause();
    }
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await widget.backend.loadProfile(widget.account.uid);
      _name.text = profile['name'] as String? ?? widget.account.name;
      final schoolEmail = profile['school_email'] as String?;
      _schoolEmailVerified = profile['school_email_verified'] as bool? ?? false;
      _pendingSchoolEmail = profile['pending_school_email'] as String?;
      _schoolEmail.text =
          (_schoolEmailVerified ? schoolEmail : _pendingSchoolEmail) ?? '';
      if (_student) {
        _profileOptions = await widget.backend.loadStudentProfileOptions();
      }
      _nim.text = profile['nim'] as String? ?? '';
      _nidn.text = profile['nidn'] as String? ?? '';
      _nip.text = profile['nip'] as String? ?? '';
      _prodi.text = profile['prodi'] as String? ?? '';
      _angkatan.text = profile['angkatan'] as String? ?? '';
      _kelas.text = profile['kelas'] as String? ?? '';
      _alamat.text = profile['alamat'] as String? ?? '';
      _photoUrl = profile['photoUrl'] as String? ?? '';
      _ktmUrl = profile['ktmUrl'] as String? ?? '';
      final images = await Future.wait([
        widget.backend.loadProfileImage(_photoUrl),
        widget.backend.loadProfileImage(_ktmUrl),
      ]);
      if (mounted) {
        setState(() {
          _photoBytes = images[0];
          _ktmBytes = images[1];
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = _authError(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _requestSchoolEmailVerification() async {
    final email = _schoolEmail.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@mhs\.unhasy\.ac\.id$').hasMatch(email)) {
      _showSnackBar(
        context,
        'Gunakan email mahasiswa resmi berdomain @mhs.unhasy.ac.id.',
      );
      return;
    }

    setState(() => _sendingSchoolEmail = true);
    try {
      await widget.backend.requestSchoolEmailVerification(email);
      if (!mounted) return;
      setState(() {
        _pendingSchoolEmail = email;
        _schoolEmailVerified = false;
      });
      _showSnackBar(
        context,
        'Tautan verifikasi dikirim ke $email. Buka email kampus dan tekan '
        'tombol verifikasi. Aplikasi tidak perlu dibuka; jika sedang terbuka, '
        'status akan diperbarui otomatis.',
      );
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal mengirim verifikasi email mahasiswa: ${_authError(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _sendingSchoolEmail = false);
    }
  }

  Future<void> _pickImage(String kind) async {
    try {
      final selected = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (selected == null) return;
      final bytes = await selected.readAsBytes();
      if (bytes.length >= 5 * 1024 * 1024) {
        if (mounted) {
          _showSnackBar(context, 'Ukuran gambar harus kurang dari 5 MB.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          if (kind == 'photo') {
            _photoBytes = bytes;
            _photoChanged = true;
            _removePhoto = false;
          } else {
            _ktmBytes = bytes;
            _ktmChanged = true;
          }
        });
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Gagal memilih gambar: ${_authError(error)}');
      }
    }
  }

  void _removeProfilePhoto() {
    setState(() {
      _photoBytes = null;
      _photoChanged = true;
      _removePhoto = true;
    });
  }

  Future<void> _saveProfile() async {
    final administrator = _administrator;
    final student = _student;
    final requiredFields = administrator
        ? [_name]
        : student
        ? [_name, _nim, _prodi, _angkatan, _kelas, _alamat]
        : [_name, _alamat];
    if (requiredFields.any((field) => field.text.trim().isEmpty)) {
      _showSnackBar(
        context,
        administrator
            ? 'Isi nama lengkap administrator.'
            : student
            ? 'Lengkapi semua data profil mahasiswa.'
            : 'Lengkapi nama dan alamat Dosen.',
      );
      return;
    }
    if (student &&
        !const ['prodi', 'angkatan', 'kelas'].every((kind) {
          final value = switch (kind) {
            'prodi' => _prodi.text.trim(),
            'angkatan' => _angkatan.text.trim(),
            _ => _kelas.text.trim(),
          };
          return (_profileOptions[kind] ?? const <StudentProfileOption>[]).any(
            (option) => option.isActive && option.value == value,
          );
        })) {
      _showSnackBar(
        context,
        'Pilih program studi, angkatan/semester, dan kode kelas dari daftar Administrator.',
      );
      return;
    }
    if (student && _ktmBytes == null && _ktmUrl.isEmpty) {
      _showSnackBar(context, 'Unggah foto KTM terlebih dahulu.');
      return;
    }
    setState(() => _saving = true);
    final uploadedPaths = <String>[];
    var profileUpdateStarted = false;
    try {
      final previousPhotoUrl = _photoUrl;
      final previousKtmUrl = _ktmUrl;
      var nextPhotoUrl = _photoUrl;
      var nextKtmUrl = _ktmUrl;
      if (_photoChanged && _photoBytes != null) {
        nextPhotoUrl = await widget.backend.uploadProfileImage(
          widget.account.uid,
          'photo',
          _photoBytes!,
        );
        uploadedPaths.add(nextPhotoUrl);
      }
      if (student && _ktmChanged && _ktmBytes != null) {
        nextKtmUrl = await widget.backend.uploadProfileImage(
          widget.account.uid,
          'ktm',
          _ktmBytes!,
        );
        uploadedPaths.add(nextKtmUrl);
      }
      final fields = <String, dynamic>{
        'name': _name.text.trim(),
        'alamat': _alamat.text.trim(),
        'photoUrl': _removePhoto ? '' : nextPhotoUrl,
      };
      if (student) {
        fields.addAll({
          'nim': _nim.text.trim(),
          'prodi': _prodi.text.trim(),
          'angkatan': _angkatan.text.trim(),
          'kelas': _kelas.text.trim(),
          'ktmUrl': nextKtmUrl,
        });
      } else if (_lecturer) {
        fields.addAll({'nidn': _nidn.text.trim(), 'nip': _nip.text.trim()});
      }
      profileUpdateStarted = true;
      await widget.backend.saveProfile(widget.account.uid, fields);
      _photoUrl = _removePhoto ? '' : nextPhotoUrl;
      _ktmUrl = nextKtmUrl;
      final removingPhoto = _removePhoto;
      _removePhoto = false;
      _ktmBytes = null;
      _photoChanged = false;
      _ktmChanged = false;
      widget.onPhotoChanged(_photoBytes);
      final pathsToDelete = <String>{
        if (previousPhotoUrl.isNotEmpty && previousPhotoUrl != _photoUrl)
          previousPhotoUrl,
        if (previousKtmUrl.isNotEmpty && previousKtmUrl != _ktmUrl)
          previousKtmUrl,
      };
      if (removingPhoto && previousPhotoUrl.isNotEmpty) {
        pathsToDelete.add(previousPhotoUrl);
      }
      final cleanupErrors = <Object>[];
      for (final path in pathsToDelete) {
        try {
          await widget.backend.deleteProfileImage(path);
        } catch (error) {
          cleanupErrors.add(error);
        }
      }
      if (mounted) {
        _showSnackBar(
          context,
          cleanupErrors.isEmpty
              ? 'Profil berhasil disimpan.'
              : 'Profil berhasil disimpan, tetapi foto lama gagal dihapus: '
                    '${_authError(cleanupErrors.first)}',
        );
      }
    } catch (error) {
      final cleanupErrors = <Object>[];
      if (!profileUpdateStarted) {
        for (final path in uploadedPaths) {
          try {
            await widget.backend.deleteProfileImage(path);
          } catch (cleanupError) {
            cleanupErrors.add(cleanupError);
          }
        }
      }
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal menyimpan profil: ${_authError(error)}'
          '${profileUpdateStarted ? '. Status pembaruan database belum dapat dipastikan; periksa kembali profil sebelum mencoba lagi.' : ''}'
          '${cleanupErrors.isEmpty ? '' : '. Gambar sementara juga gagal dibersihkan: ${_authError(cleanupErrors.first)}'}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _schoolEmailSubscription?.cancel();
    _name.dispose();
    _schoolEmail.dispose();
    _nim.dispose();
    _nidn.dispose();
    _nip.dispose();
    _prodi.dispose();
    _angkatan.dispose();
    _kelas.dispose();
    _alamat.dispose();
    super.dispose();
  }

  Widget _imagePickerCard(
    String title,
    String kind,
    Uint8List? bytes, {
    bool allowRemoval = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final canPreview = bytes != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.surfaceContainerLow,
            colors.surface,
            colors.primaryContainer.withValues(alpha: .14),
          ],
        ),
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 160,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.surfaceContainerHighest,
                    colors.surfaceContainerLow,
                    colors.primaryContainer.withValues(alpha: .32),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: bytes == null
                  ? const Center(
                      child: Icon(Icons.add_a_photo_outlined, size: 32),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.memory(
                            bytes,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 32,
                                  ),
                                ),
                          ),
                        ),
                        if (canPreview)
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.surface.withValues(alpha: .88),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: colors.outlineVariant.withValues(
                                    alpha: .7,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.zoom_in_rounded,
                                      size: 16,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Perbesar',
                                      style: TextStyle(
                                        color: colors.onSurface,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (canPreview)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: ValueKey('profile-image-preview-$kind'),
                              onTap: () => _showImagePreview(
                                context,
                                bytes: bytes,
                                title: title,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: ValueKey('profile-pick-$kind'),
                onPressed: _saving ? null : () => _pickImage(kind),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Pilih'),
              ),
              if (allowRemoval &&
                  !_removePhoto &&
                  (bytes != null || _photoUrl.isNotEmpty))
                IconButton(
                  key: const ValueKey('profile-remove-photo'),
                  tooltip: 'Hapus foto profil',
                  onPressed: _saving ? null : _removeProfilePhoto,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: Theme.of(context).colorScheme.error,
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final administrator = _administrator;
    final student = _student;
    final lecturer = _lecturer;
    final roleName = administrator
        ? 'Administrator'
        : lecturer
        ? 'Dosen'
        : 'Mahasiswa';
    final colors = Theme.of(context).colorScheme;
    final profileAvatar = CircleAvatar(
      radius: 31,
      backgroundColor: _bluePrimary,
      backgroundImage: _photoBytes == null ? null : MemoryImage(_photoBytes!),
      child: _photoBytes != null
          ? null
          : Text(
              widget.account.name.isEmpty
                  ? '?'
                  : widget.account.name[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
    );
    final tappableProfileAvatar = _photoBytes == null
        ? profileAvatar
        : Tooltip(
            message: 'Lihat foto profil ${widget.account.name}',
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                key: const ValueKey('profile-avatar-preview'),
                customBorder: const CircleBorder(),
                onTap: () => _showImagePreview(
                  context,
                  bytes: _photoBytes!,
                  title: 'Foto profil ${widget.account.name}',
                ),
                child: profileAvatar,
              ),
            ),
          );
    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        const _PageTitle(
          title: 'Profil Pengguna',
          subtitle: 'Kelola identitas, data, dan foto profil Anda.',
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(
                    alpha: colors.brightness == Brightness.dark ? .3 : .45,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    tappableProfileAvatar,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name.text.isEmpty
                                ? widget.account.name
                                : _name.text,
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.account.email,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface.withValues(alpha: .75),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              roleName.toUpperCase(),
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _StatusStrip(
                title: administrator
                    ? 'Akses Administrator Aktif'
                    : lecturer
                    ? 'Akses Dosen Aktif'
                    : 'Akses Mahasiswa Aktif',
                detail: administrator
                    ? 'Akun ini dapat mengelola inventaris, peminjaman, dan akun pengguna.'
                    : lecturer
                    ? 'Lengkapi nama, alamat, dan foto profil untuk mengajukan peminjaman. NIDN dan NIP bersifat opsional.'
                    : 'Lengkapi data dan unggah KTM agar dapat mengajukan peminjaman.',
              ),
              if (_error != null)
                _StatusStrip(title: 'Profil gagal dimuat', detail: _error!),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (student && !_loading)
                const _ProfileSectionHeading(
                  title: 'Verifikasi email mahasiswa',
                  subtitle: 'Tautkan email resmi mahasiswa Universitas Hasyim Asy’ari.',
                  icon: Icons.verified_user_outlined,
                ),
              if (student && !_loading) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _schoolEmailVerified
                        ? colors.primaryContainer.withValues(
                            alpha: colors.brightness == Brightness.dark
                                ? .24
                                : .55,
                          )
                        : colors.tertiaryContainer.withValues(
                            alpha: colors.brightness == Brightness.dark
                                ? .24
                                : .55,
                          ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _schoolEmailVerified
                          ? colors.primary.withValues(alpha: .25)
                          : colors.tertiary.withValues(alpha: .25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _schoolEmailVerified
                            ? Icons.verified_user_rounded
                            : Icons.mark_email_unread_outlined,
                        color: _schoolEmailVerified
                            ? colors.primary
                            : colors.tertiary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _schoolEmailVerified
                              ? 'Email mahasiswa terverifikasi. Daftar pinjaman dan '
                                    'peminjaman barang sudah dapat diakses.'
                              : _pendingSchoolEmail == null
                              ? 'Verifikasi email mahasiswa @mhs.unhasy.ac.id diperlukan '
                                    'sebelum daftar pinjaman dan peminjaman '
                                    'barang dapat diakses.'
                              : 'Menunggu konfirmasi di $_pendingSchoolEmail. '
                                    'Buka email itu dan tekan tombol verifikasi. '
                                    'Status akan diperbarui otomatis setelah '
                                    'konfirmasi berhasil.',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('school-email-field'),
                  controller: _schoolEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: _schoolEmailVerified
                        ? 'Email mahasiswa terverifikasi'
                        : 'Email mahasiswa (@mhs.unhasy.ac.id)',
                    hintText: 'nama@mhs.unhasy.ac.id',
                    suffixIcon: _schoolEmailVerified
                        ? const Icon(Icons.verified, color: Color(0xFF047857))
                        : null,
                  ),
                  readOnly: _schoolEmailVerified,
                ),
                if (!_schoolEmailVerified) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('verify-student-email'),
                    onPressed: _sendingSchoolEmail
                        ? null
                        : _requestSchoolEmailVerification,
                    icon: _sendingSchoolEmail
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.mark_email_read_outlined),
                    label: Text(
                      _sendingSchoolEmail
                          ? 'Mengirim tautan...'
                          : 'Kirim tautan verifikasi',
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Gunakan email mahasiswa kampus @mhs.unhasy.ac.id, bukan '
                      '@gmail.com. Jika kotak surat kampus dibuka melalui '
                      'Gmail, tautan konfirmasi tetap dapat digunakan di sana.',
                      style: TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  ),
                ],
                if (_profileOptions.values.every((options) => options.isEmpty))
                  const _StatusStrip(
                    title: 'Pilihan data akademik belum tersedia',
                    detail: 'Administrator perlu menyusun pilihan program studi, angkatan/semester, dan kode kelas terlebih dahulu.',
                  ),
                const _ProfileSectionHeading(
                  title: 'Data mahasiswa',
                  subtitle:
                      'Pastikan informasi akademik dan kontak sudah benar.',
                  icon: Icons.school_outlined,
                ),
                _profileField(label: 'Nama lengkap', controller: _name),
                _profileField(
                  label: 'NIM',
                  controller: _nim,
                  keyboardType: TextInputType.number,
                ),
                _academicDropdown(
                  label: 'Program studi',
                  kind: 'prodi',
                  controller: _prodi,
                ),
                _academicDropdown(
                  label: 'Angkatan / semester',
                  kind: 'angkatan',
                  controller: _angkatan,
                ),
                _academicDropdown(
                  label: 'Kode kelas',
                  kind: 'kelas',
                  controller: _kelas,
                ),
                _profileField(
                  label: 'Alamat',
                  controller: _alamat,
                  maxLines: 2,
                ),
                const _ProfileSectionHeading(
                  title: 'Dokumen dan foto',
                  subtitle: 'Kelola foto profil serta kartu tanda mahasiswa.',
                  icon: Icons.photo_library_outlined,
                ),
                Row(
                  children: [
                    Expanded(
                      child: _imagePickerCard(
                        'Foto Profil',
                        'photo',
                        _photoBytes,
                        allowRemoval: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _imagePickerCard('Foto KTM', 'ktm', _ktmBytes),
                    ),
                  ],
                ),
                if (_removePhoto)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Foto profil akan dihapus. Unggah foto kembali sebelum mengajukan peminjaman.',
                      style: TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  ),
                if (_ktmBytes == null && _ktmUrl.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Foto KTM tersimpan. Pilih kembali jika ingin menggantinya.',
                      style: TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey('profile-save'),
                  onPressed: _saving ? null : _saveProfile,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan Profil'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ],
              if (lecturer && !_loading) ...[
                const _ProfileSectionHeading(
                  title: 'Data dosen',
                  subtitle: 'Lengkapi identitas dosen; NIDN dan NIP opsional.',
                  icon: Icons.badge_outlined,
                ),
                _profileField(
                  key: const ValueKey('profile-name'),
                  label: 'Nama lengkap',
                  controller: _name,
                ),
                _profileField(
                  key: const ValueKey('profile-nidn'),
                  label: 'NIDN (opsional)',
                  controller: _nidn,
                  keyboardType: TextInputType.number,
                ),
                _profileField(
                  key: const ValueKey('profile-nip'),
                  label: 'NIP (opsional)',
                  controller: _nip,
                  keyboardType: TextInputType.number,
                ),
                _profileField(
                  key: const ValueKey('profile-address'),
                  label: 'Alamat',
                  controller: _alamat,
                  maxLines: 2,
                ),
                const _ProfileSectionHeading(
                  title: 'Foto profil',
                  subtitle: 'Unggah foto profil untuk mengajukan peminjaman.',
                  icon: Icons.photo_camera_outlined,
                ),
                _imagePickerCard(
                  'Foto Profil',
                  'photo',
                  _photoBytes,
                  allowRemoval: true,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey('profile-save'),
                  onPressed: _saving ? null : _saveProfile,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan Profil'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ],
              if (administrator && !_loading) ...[
                const _ProfileSectionHeading(
                  title: 'Informasi profil',
                  subtitle: 'Perbarui nama, alamat, dan foto administrator.',
                  icon: Icons.badge_outlined,
                ),
                _profileField(
                  key: const ValueKey('profile-name'),
                  label: 'Nama lengkap',
                  controller: _name,
                ),
                _profileField(
                  key: const ValueKey('profile-address'),
                  label: 'Alamat',
                  controller: _alamat,
                  maxLines: 2,
                ),
                const _ProfileSectionHeading(
                  title: 'Foto profil',
                  subtitle:
                      'Tambahkan foto atau hapus untuk kembali ke avatar.',
                  icon: Icons.photo_camera_outlined,
                ),
                _imagePickerCard(
                  'Foto Profil',
                  'photo',
                  _photoBytes,
                  allowRemoval: true,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey('profile-save'),
                  onPressed: _saving ? null : _saveProfile,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan Profil'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _showSevimaPortalDialog(context),
                icon: const Icon(Icons.notifications_active_rounded),
                label: const Text('Buka Portal SIAKAD & EdLink'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                key: const ValueKey('profile-settings'),
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_suggest_rounded),
                label: const Text('Pengaturan'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('profile-about'),
                onPressed: _openAbout,
                icon: const Icon(Icons.info_outline_rounded),
                label: const Text('Tentang SiPinjam FTI'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openSettings() async {
    final colors = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final screen = MediaQuery.sizeOf(dialogContext);
        final compact = screen.width < 600;
        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 40,
            vertical: compact ? 12 : 24,
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 760,
              maxHeight: screen.height * (compact ? .94 : .9),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.settings_suggest_rounded,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Pengaturan',
                          style: Theme.of(dialogContext).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup pengaturan',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _PasswordChangeCard(backend: widget.backend),
                      _AppearanceSettingsCard(
                        account: widget.account,
                        backend: widget.backend,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAbout() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AboutApplicationDialog(),
    );
  }
}

class _AboutApplicationDialog extends StatefulWidget {
  const _AboutApplicationDialog();

  @override
  State<_AboutApplicationDialog> createState() =>
      _AboutApplicationDialogState();
}

class _AboutApplicationDialogState extends State<_AboutApplicationDialog> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.width < 600;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 40,
        vertical: compact ? 12 : 24,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 650,
          maxHeight: screen.height * (compact ? .94 : .9),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tentang SiPinjam FTI',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup tentang aplikasi',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colors.primaryContainer.withValues(alpha: .8),
                            colors.surfaceContainerHighest,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: .16),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: colors.shadow.withValues(alpha: .1),
                                  blurRadius: 22,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'icon-images/logo-sipinjam-ikon.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'SiPinjam FTI',
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Sistem Informasi Peminjaman FTI',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _aboutSection(
                      context,
                      title: 'Tentang aplikasi',
                      icon: Icons.widgets_outlined,
                      child: const Text(
                        'SiPinjam FTI membantu civitas Fakultas Teknologi Informasi '
                        'mengelola inventaris dan proses peminjaman fasilitas '
                        'kampus secara digital, teratur, dan transparan.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _aboutSection(
                      context,
                      title: 'Cara kerja',
                      icon: Icons.route_outlined,
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _AboutStep(
                            number: '1',
                            text:
                                'Masuk menggunakan akun dan role yang sesuai.',
                          ),
                          _AboutStep(
                            number: '2',
                            text:
                                'Mahasiswa dan dosen menelusuri barang lalu '
                                'mengajukan peminjaman.',
                          ),
                          _AboutStep(
                            number: '3',
                            text:
                                'Administrator mengelola akun, inventaris, '
                                'persetujuan, serta pengembalian.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _aboutSection(
                      context,
                      title: 'Pembuat aplikasi',
                      icon: Icons.person_pin_circle_outlined,
                      child: const Text(
                        'M. Jamil Salam Alfaris\n'
                        'Mahasiswa Program Studi S1 Teknik Informatika\n'
                        'Fakultas Teknologi Informasi, angkatan kelas 1124B\n'
                        'Universitas Hasyim Asy’ari Tebuireng Jombang',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest.withValues(
                          alpha: .55,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                              children: [
                                const TextSpan(text: 'powered by '),
                                TextSpan(
                                  text: 'mjamilsalama',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          FutureBuilder<PackageInfo>(
                            future: _packageInfo,
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return Text(
                                  'Versi aplikasi tidak dapat dimuat: '
                                  '${snapshot.error}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.error,
                                    fontSize: 11,
                                  ),
                                );
                              }
                              if (!snapshot.hasData) {
                                return const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                );
                              }
                              final info = snapshot.data!;
                              final currentYear = DateTime.now().year;
                              return Text(
                                'Versi ${info.version} ($currentYear)',
                                key: const ValueKey('about-app-version'),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _aboutSection(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Widget child,
}) {
  final colors = Theme.of(context).colorScheme;
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 19, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        DefaultTextStyle(
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 12,
            height: 1.5,
          ),
          child: child,
        ),
      ],
    ),
  );
}

class _AboutStep extends StatelessWidget {
  const _AboutStep({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                color: colors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

// ==========================================
// WIDGET TITLES & TILES HELPER
// ==========================================
class _PageTitle extends StatelessWidget {
  const _PageTitle({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.compactTrailingOnTop = false,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool compactTrailingOnTop;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final titleText = Text(
            title,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          );
          final subtitleText = Text(
            subtitle,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          );
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleText, const SizedBox(height: 4), subtitleText],
          );
          if (trailing == null) return heading;
          if (constraints.maxWidth < 560) {
            if (compactTrailingOnTop) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: titleText),
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                  ),
                  const SizedBox(height: 4),
                  subtitleText,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: trailing),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: heading),
              trailing!,
            ],
          );
        },
      ),
    );
  }
}

class _InventoryTile extends StatelessWidget {
  const _InventoryTile({
    required this.emoji,
    this.imageUrl = '',
    required this.name,
    required this.code,
    required this.availability,
    required this.category,
    required this.conditionStatus,
    required this.durationMinutes,
    required this.available,
    required this.total,
    this.actionLabel,
    this.onAction,
    this.onViewDetails,
    this.onEdit,
    this.onDelete,
    this.onQr,
  });

  final String emoji;
  final String imageUrl;
  final String name;
  final String code;
  final String availability;
  final String category;
  final String conditionStatus;
  final int durationMinutes;
  final int available;
  final int total;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onViewDetails;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onQr;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final imageUri = Uri.tryParse(imageUrl.trim());
    final canLoadImage =
        imageUri != null &&
        imageUri.scheme == 'https' &&
        imageUri.host.isNotEmpty;
    final hasStudentAction = actionLabel != null;
    final hasAdminActions = onEdit != null || onDelete != null || onQr != null;
    final stockRatio = total > 0 ? (available / total).clamp(0.0, 1.0) : 0.0;
    final stockColor = available == 0 ? colors.error : colors.primary;
    final conditionColor = switch (conditionStatus) {
      'perlu_diperiksa' => colors.tertiary,
      'perlu_perbaikan' => colors.error,
      _ => colors.primary,
    };

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .65)),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: .06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.72,
            child: Stack(
              fit: StackFit.expand,
              children: [
                InkWell(
                  key: ValueKey('inventory-image-preview-$code'),
                  onTap: () => _showInventoryImagePreview(
                    context,
                    imageUrl: imageUrl,
                    title: name,
                    code: code,
                    emoji: emoji,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colors.primaryContainer.withValues(alpha: .82),
                          colors.surfaceContainerHighest,
                        ],
                      ),
                    ),
                    child: canLoadImage
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 720,
                            cacheHeight: 420,
                            errorBuilder: (context, error, stackTrace) =>
                                _inventoryImageFallback(colors),
                          )
                        : _inventoryImageFallback(colors),
                  ),
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: _inventoryBadge(
                    context,
                    icon: Icons.category_outlined,
                    label: category,
                  ),
                ),
                Positioned(
                  top: 14,
                  right: 14,
                  child: _inventoryBadge(
                    context,
                    icon: available > 0
                        ? Icons.check_circle_outline_rounded
                        : Icons.remove_circle_outline_rounded,
                    label: available > 0 ? 'Tersedia' : 'Habis',
                    foreground: available > 0 ? colors.primary : colors.error,
                  ),
                ),
                Positioned(
                  bottom: 14,
                  left: 14,
                  child: _inventoryBadge(
                    context,
                    icon: switch (conditionStatus) {
                      'perlu_diperiksa' => Icons.fact_check_outlined,
                      'perlu_perbaikan' => Icons.build_circle_outlined,
                      _ => Icons.verified_outlined,
                    },
                    label: inventoryConditionLabel(conditionStatus),
                    foreground: conditionColor,
                  ),
                ),
                Positioned(
                  bottom: 14,
                  right: 14,
                  child: Tooltip(
                    message: 'Perbesar gambar',
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: .93),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.zoom_out_map_rounded,
                        size: 19,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 15,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 17,
                      color: stockColor,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        availability,
                        style: TextStyle(
                          color: stockColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: stockRatio,
                    minHeight: 6,
                    backgroundColor: colors.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(stockColor),
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Icon(
                      Icons.health_and_safety_outlined,
                      size: 16,
                      color: conditionColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Kondisi barang',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      inventoryConditionLabel(conditionStatus),
                      style: TextStyle(
                        color: conditionColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Durasi pinjam',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$durationMinutes menit',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (hasStudentAction || hasAdminActions) ...[
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: colors.outlineVariant.withValues(alpha: .55),
                  ),
                  const SizedBox(height: 11),
                  if (hasStudentAction)
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onAction,
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            label: Text(actionLabel!),
                            style: FilledButton.styleFrom(
                              backgroundColor: _bluePrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        if (onViewDetails != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: ValueKey('inventory-details-$code'),
                              onPressed: onViewDetails,
                              icon: const Icon(Icons.info_outline_rounded),
                              label: const Text('Lihat detail inventaris'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.primary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) => Row(
                        children: [
                          if (constraints.maxWidth >= 320) ...[
                            Text(
                              'Aksi administrator',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                          ] else
                            const Spacer(),
                          if (onEdit != null)
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: onEdit,
                              tooltip: 'Edit barang',
                              color: _bluePrimary,
                              visualDensity: VisualDensity.compact,
                            ),
                          if (onQr != null)
                            IconButton(
                              icon: const Icon(Icons.qr_code_2_rounded),
                              onPressed: onQr,
                              tooltip: 'Tampilkan dan unduh QR barang',
                              color: _bluePrimary,
                              visualDensity: VisualDensity.compact,
                            ),
                          if (onDelete != null)
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: onDelete,
                              tooltip: 'Nonaktifkan barang',
                              color: colors.error,
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inventoryImageFallback(ColorScheme colors) {
    return Center(
      child: Text(
        emoji,
        style: TextStyle(
          fontSize: 58,
          shadows: [
            Shadow(
              color: colors.shadow.withValues(alpha: .12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inventoryBadge(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? foreground,
  }) {
    final colors = Theme.of(context).colorScheme;
    final badgeColor = foreground ?? colors.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: .93),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: .08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: badgeColor),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: badgeColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _inventoryGrid(
  BuildContext context,
  List<InventoryRecord> items,
  Widget Function(InventoryRecord item) itemBuilder,
) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1120
          ? 3
          : constraints.maxWidth >= 620
          ? 2
          : 1;
      const spacing = 16.0;
      final itemWidth =
          (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final item in items)
            SizedBox(width: itemWidth, child: itemBuilder(item)),
        ],
      );
    },
  );
}

bool _isValidInventoryImageUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

class _StorageError extends StatelessWidget {
  const _StorageError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storage_outlined, size: 48, color: _bluePrimary),
              const SizedBox(height: 16),
              const Text(
                'Sesi Akun Tidak Dapat Dimuat',
                style: TextStyle(
                  color: _navyDark,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onRetry,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
