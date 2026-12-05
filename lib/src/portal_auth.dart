part of '../main.dart';

class PortalPage extends StatefulWidget {
  const PortalPage({super.key, this.backend});

  final AccountBackend? backend;

  @override
  State<PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<PortalPage> {
  late final AccountBackend _backend =
      widget.backend ?? createDefaultAccountBackend();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  late Future<void> _accountsFuture;
  int _accountLoadGeneration = 0;
  final _appLinks = AppLinks();
  final _processedRecoveryLinks = <String>{};
  StreamSubscription<Uri>? _appLinkSubscription;
  StreamSubscription<void>? _authSubscription;
  StreamSubscription<void>? _passwordRecoverySubscription;
  LocalAccount? _signedIn;
  String _role = 'mhs';
  final _authCardKey = GlobalKey();
  bool _registering = false;
  bool _busy = false;
  bool _passwordRecovery = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.backend == null) {
      _appLinkSubscription = _appLinks.uriLinkStream.listen(
        (uri) => unawaited(_handlePasswordRecoveryLink(uri)),
        onError: (Object error) {
          if (mounted) {
            _showSnackBar(
              context,
              'Tautan aplikasi tidak dapat dibuka: $error',
            );
          }
        },
      );
    }
    _accountsFuture = _loadInitialState();
    final callbackError = kIsWeb
        ? Uri.base.queryParameters['error_code']
        : null;
    if (callbackError == 'flow_state_already_used') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showSnackBar(
            context,
            'Proses login sosial ini sudah digunakan. Kembali ke halaman '
            'login lalu mulai login Google/GitHub lagi tanpa memuat ulang '
            'halaman callback.',
          );
        }
      });
    } else if (kIsWeb &&
        Uri.base.queryParameters['type'] == 'recovery' &&
        Uri.base.queryParameters.containsKey('error_code')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showSnackBar(
            context,
            'Tautan reset tidak dapat digunakan atau sudah kedaluwarsa. '
            'Minta tautan reset baru dan buka di browser yang sama.',
          );
        }
      });
    }
    _authSubscription = _backend.watchAuthState().listen((_) {
      _refreshAccount();
    });
    _passwordRecoverySubscription = _backend.watchPasswordRecovery().listen((
      _,
    ) {
      if (mounted) setState(() => _passwordRecovery = true);
    });
  }

  Future<void> _loadInitialState() async {
    if (widget.backend == null) {
      final initialLink = await _appLinks.getInitialLink();
      if (initialLink != null) {
        await _handlePasswordRecoveryLink(initialLink);
      }
    }
    final recoveryRestored = await _backend.restorePendingPasswordRecovery();
    if (recoveryRestored && mounted) {
      setState(() => _passwordRecovery = true);
    }
    await _loadAccounts();
  }

  Future<void> _handlePasswordRecoveryLink(Uri uri) async {
    if (!_processedRecoveryLinks.add(uri.toString())) return;
    try {
      final isRecoveryLink = await _backend.handlePasswordRecoveryLink(uri);
      if (isRecoveryLink && mounted) {
        setState(() => _passwordRecovery = true);
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Tautan reset tidak dapat digunakan atau sudah kedaluwarsa. '
          'Minta tautan reset baru. (${_authError(error)})',
        );
      }
    }
  }

  Future<void> _loadAccounts() async {
    final generation = ++_accountLoadGeneration;
    try {
      final account = await _backend.currentAccount();
      if (mounted && generation == _accountLoadGeneration) {
        setState(() {
          _signedIn = account;
          _loadError = null;
        });
      }
    } catch (error) {
      if (mounted && generation == _accountLoadGeneration) {
        setState(() => _loadError = 'Backend tidak dapat dibuka: $error');
      }
      rethrow;
    }
  }

  void _refreshAccount({bool clearAccount = false}) {
    if (!mounted) return;
    final refresh = _loadAccounts();
    setState(() {
      if (clearAccount) _signedIn = null;
      _accountsFuture = refresh;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _appLinkSubscription?.cancel();
    _authSubscription?.cancel();
    _passwordRecoverySubscription?.cancel();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showSnackBar(context, 'Masukkan email dan kata sandi terlebih dahulu.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _accountsFuture;
      if (!mounted) return;
      if (_registering) {
        final name = _nameController.text.trim();
        if (name.isEmpty || password.length < 6) {
          _showSnackBar(
            context,
            'Isi nama lengkap dan kata sandi minimal 6 karakter.',
          );
          return;
        }
        final account = await _backend.registerStudent(email, password, name);
        if (!mounted) return;
        setState(() {
          _signedIn = account;
          _role = account.role;
          _registering = false;
        });
        _showSnackBar(context, 'Pendaftaran berhasil! Selamat datang $name');
      } else {
        final account = await _backend.signIn(email, password, _role);
        if (!mounted) return;
        setState(() => _signedIn = account);
        _showSnackBar(context, 'Berhasil masuk ke SiPinjam FTI');
      }
    } catch (error) {
      if (error is RegistrationRequiresVerification) {
        setState(() => _registering = false);
        _showSnackBar(context, error.message);
      } else {
        _showSnackBar(context, 'Gagal memproses akun: ${_authError(error)}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueWithGithub() async {
    await _continueWithSocialProvider('GitHub', _backend.signInWithGithub);
  }

  Future<void> _continueWithSocialProvider(
    String provider,
    Future<LocalAccount?> Function() signIn,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var account = await signIn();
      account ??= await _backend.currentAccount();
      if (mounted && account != null) {
        setState(() {
          _role = account!.role;
          _signedIn = account;
        });
        _showSnackBar(context, 'Login $provider berhasil.');
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Login $provider gagal: ${_authError(error)}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveNewPassword(String password) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _backend.updatePassword(password);
      final account = await _backend.currentAccount();
      if (account == null) {
        throw StateError(
          'Sesi pemulihan berakhir. Buka kembali tautan reset dari email.',
        );
      }
      if (!mounted) return;
      setState(() {
        _passwordRecovery = false;
        _signedIn = account;
        _role = account.role;
        _passwordController.clear();
        _accountsFuture = Future<void>.value();
      });
      _showSnackBar(
        context,
        'Kata sandi berhasil diperbarui. Anda masuk sebagai '
        '${switch (account.role) {
          'admin' => 'Administrator',
          'dosen' => 'Dosen',
          _ => 'Mahasiswa',
        }}.',
      );
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal memperbarui kata sandi: ${_authError(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelPasswordRecovery() async {
    try {
      await LoanPushNotifications.instance.unregisterCurrentDevice();
      await _backend.signOut();
      if (!mounted) return;
      setState(() {
        _passwordRecovery = false;
        _signedIn = null;
        _accountsFuture = Future<void>.value();
      });
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal keluar dari sesi reset: ${_authError(error)}',
        );
      }
    }
  }

  Future<void> _sendPasswordReset() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup formulir reset kata sandi',
      barrierColor: Colors.black.withValues(alpha: .58),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogContext, animation, secondaryAnimation) =>
          _PasswordResetDialog(
            initialEmail: _emailController.text.trim(),
            onSubmit: (email) async {
              try {
                await _backend.sendPasswordReset(email);
                if (!mounted) return null;
                _emailController.text = email;
                _showSnackBar(
                  context,
                  'Jika email terdaftar, tautan reset akan dikirim ke $email. '
                  'Periksa Inbox dan Spam; jika tidak masuk, hubungi '
                  'administrator.',
                );
                return null;
              } catch (error) {
                return 'Reset kata sandi gagal: ${_authError(error)}';
              }
            },
          ),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: .94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await LoanPushNotifications.instance.unregisterCurrentDevice();
      await _backend.signOut();
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Keluar gagal: ${_authError(error)}');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _signedIn = null;
      _role = 'mhs';
      _registering = false;
      _passwordController.clear();
    });
    _showSnackBar(context, 'Anda telah keluar dari akun.');
  }

  @override
  Widget build(BuildContext context) {
    if (_passwordRecovery) {
      return _PasswordRecoveryPage(
        busy: _busy,
        onSubmit: _saveNewPassword,
        onCancel: _cancelPasswordRecovery,
      );
    }
    return FutureBuilder<void>(
      future: _accountsFuture,
      builder: (context, snapshot) {
        if (_signedIn case final account?) {
          return PortalDashboard(
            account: account,
            onLogout: _logout,
            backend: _backend,
          );
        }
        if (snapshot.hasError) {
          return _StorageError(
            message: _loadError ?? 'Data lokal tidak dapat dibuka.',
            onRetry: () => setState(() {
              _loadError = null;
              _accountsFuture = _loadAccounts();
            }),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: _navyBg,
            body: Center(child: CircularProgressIndicator(color: _blueAccent)),
          );
        }
        return _LandingPage(
          emailController: _emailController,
          passwordController: _passwordController,
          nameController: _nameController,
          role: _role,
          registering: _registering,
          busy: _busy,
          onRoleChanged: (role) => setState(() => _role = role),
          onRegisterChanged: (value) => setState(() {
            _registering = value;
            if (value) _role = 'mhs';
          }),
          onSubmit: _submit,
          onGithub: _continueWithGithub,
          onPasswordReset: _sendPasswordReset,
          authCardKey: _authCardKey,
        );
      },
    );
  }
}

class _PasswordRecoveryPage extends StatefulWidget {
  const _PasswordRecoveryPage({
    required this.busy,
    required this.onSubmit,
    required this.onCancel,
  });

  final bool busy;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;

  @override
  State<_PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<_PasswordRecoveryPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _showPassword = false;
  bool _showConfirmation = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_navyBg, Color(0xFF142D50), Color(0xFF0B1628)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .94, end: 1),
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
                builder: (context, scale, child) => Opacity(
                  opacity: scale.clamp(0, 1),
                  child: Transform.scale(scale: scale, child: child),
                ),
                child: Card(
                  elevation: 22,
                  shadowColor: Colors.black.withValues(alpha: .28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: BorderSide(color: Colors.white.withValues(alpha: .7)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _bluePrimary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              Icons.lock_reset_rounded,
                              color: _bluePrimary,
                              size: 38,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'SI PINJAM FTI UNHASY',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _bluePrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Buat Kata Sandi Baru',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _navyDark,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Permintaan Anda telah diverifikasi. Buat kata sandi '
                            'baru yang kuat untuk mengamankan kembali akun.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _textMuted, height: 1.5),
                          ),
                          const SizedBox(height: 22),
                          TextFormField(
                            key: const ValueKey('recovery-password'),
                            controller: _password,
                            obscureText: !_showPassword,
                            decoration: InputDecoration(
                              labelText: 'Kata sandi baru',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              helperText: 'Gunakan minimal 8 karakter.',
                              suffixIcon: IconButton(
                                tooltip: _showPassword
                                    ? 'Sembunyikan kata sandi'
                                    : 'Tampilkan kata sandi',
                                onPressed: () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => (value?.length ?? 0) < 8
                                ? 'Gunakan minimal 8 karakter.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const ValueKey('recovery-confirmation'),
                            controller: _confirmation,
                            obscureText: !_showConfirmation,
                            decoration: InputDecoration(
                              labelText: 'Ulangi kata sandi baru',
                              prefixIcon: const Icon(
                                Icons.verified_user_outlined,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _showConfirmation
                                    ? 'Sembunyikan kata sandi'
                                    : 'Tampilkan kata sandi',
                                onPressed: () => setState(
                                  () => _showConfirmation = !_showConfirmation,
                                ),
                                icon: Icon(
                                  _showConfirmation
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => value != _password.text
                                ? 'Kata sandi belum sama.'
                                : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton(
                            key: const ValueKey('recovery-submit'),
                            onPressed: widget.busy ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _bluePrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(50),
                            ),
                            child: widget.busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Simpan Kata Sandi Baru'),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Pastikan kata sandi baru berbeda dari kata sandi lama '
                            'dan jangan bagikan kepada siapa pun.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                          TextButton(
                            onPressed: widget.busy ? null : widget.onCancel,
                            child: const Text('Batal dan keluar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.onSubmit(_password.text);
    }
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({
    required this.initialEmail,
    required this.onSubmit,
  });

  final String initialEmail;
  final Future<String?> Function(String email) onSubmit;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  String? _errorMessage;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 36,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.center,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _bluePrimary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: _bluePrimary,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Reset kata sandi',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Masukkan email akun Anda pada setiap role. Jika email '
                    'memang terdaftar, Sistem Sipinjam FTI ini akan mengirim tautan aman untuk '
                    'membuat kata sandi baru.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          'icon-images/logo-sipinjam-ikon.png',
                          width: 24,
                          height: 24,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'powered by mjamilsalama',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  TextFormField(
                    key: const ValueKey('password-reset-email'),
                    controller: _emailController,
                    autofocus: true,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _sending ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'Email akun',
                      hintText: 'nama@email.com',
                      prefixIcon: const Icon(Icons.email_outlined),
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)
                          ? null
                          : 'Masukkan alamat email yang valid.';
                    },
                  ),
                  if (_errorMessage case final error?) ...[
                    const SizedBox(height: 10),
                    Text(
                      error,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _sending
                              ? null
                              : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('password-reset-submit'),
                          onPressed: _sending ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: _bluePrimary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Kirim tautan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _sending = true;
      _errorMessage = null;
    });
    try {
      final error = await widget.onSubmit(
        _emailController.text.trim().toLowerCase(),
      );
      if (!mounted) return;
      if (error case final message?) {
        setState(() {
          _errorMessage = message;
          _sending = false;
        });
        return;
      }
      Navigator.of(context).pop();
    } finally {
      if (mounted && _sending) setState(() => _sending = false);
    }
  }
}

// ==========================================
// ANIMATED LANDING PAGE WITH AUTO POPUP
// ==========================================
