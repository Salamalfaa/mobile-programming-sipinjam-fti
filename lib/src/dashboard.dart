part of '../main.dart';

class PortalDashboard extends StatefulWidget {
  const PortalDashboard({
    required this.account,
    required this.onLogout,
    required this.backend,
    super.key,
  });

  final LocalAccount account;
  final VoidCallback onLogout;
  final AccountBackend backend;

  @override
  State<PortalDashboard> createState() => _PortalDashboardState();
}

class _PortalDashboardState extends State<PortalDashboard> {
  int _selectedIndex = 0;
  final Set<String> _visitedDestinations = {'home'};
  bool _mobileSectionHeaderVisible = true;
  List<InventoryRecord> _itemsList = [];
  StreamSubscription<List<InventoryRecord>>? _inventorySubscription;
  StreamSubscription<bool>? _schoolEmailSubscription;
  StreamSubscription<bool>? _accountActiveSubscription;
  Timer? _presenceTimer;
  String? _inventoryError;
  bool _presenceWarningShown = false;
  Uint8List? _profilePhotoBytes;
  bool _schoolEmailVerified = false;
  bool _checkingSchoolEmail = true;
  String? _schoolEmailError;
  bool _accountActive = true;
  bool _disabledDialogOpen = false;
  bool _activationDialogOpen = false;
  String? _accountStatusError;

  bool get _administrator => widget.account.role == 'admin';

  void _selectDestination(int index) {
    final destinations = _destinations;
    if (index < 0 || index >= destinations.length || index == _selectedIndex) {
      return;
    }
    setState(() {
      _selectedIndex = index;
      _visitedDestinations.add(destinations[index].id);
    });
  }

  @override
  void initState() {
    super.initState();
    _accountActive = widget.account.isActive;
    if (!_administrator) {
      _accountActiveSubscription = widget.backend
          .watchAccountActive(widget.account.uid)
          .listen(
            (active) {
              if (!mounted) return;
              final wasActive = _accountActive;
              setState(() {
                _accountActive = active;
                _accountStatusError = null;
              });
              if (!active && wasActive) {
                unawaited(_showDisabledAccountNotice());
              } else if (active && !wasActive) {
                if (_disabledDialogOpen) {
                  Navigator.of(context, rootNavigator: true).pop();
                }
                unawaited(_showActivationNotice());
              } else if (active && widget.account.activationNoticePending) {
                unawaited(_showActivationNotice());
              }
            },
            onError: (Object error) {
              if (mounted) {
                setState(() {
                  _accountActive = false;
                  _accountStatusError = _authError(error);
                });
              }
            },
          );
    }
    if (!_administrator && !_accountActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showDisabledAccountNotice());
      });
      return;
    }
    if (!_administrator && widget.account.activationNoticePending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showActivationNotice());
      });
    }
    unawaited(_recordPresence());
    _presenceTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_recordPresence()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          _DisplaySettingsScope.of(context)
              .loadForAccount(widget.backend, widget.account),
        );
      }
    });
    unawaited(_loadProfilePhoto());
    if (_administrator) {
      _schoolEmailVerified = true;
      _checkingSchoolEmail = false;
    } else {
      unawaited(_loadSchoolEmailStatus());
      _schoolEmailSubscription = widget.backend
          .watchVerifiedSchoolEmail(widget.account.uid)
          .listen(
            (verified) {
              if (mounted) {
                setState(() {
                  _schoolEmailVerified = verified;
                  _checkingSchoolEmail = false;
                  _schoolEmailError = null;
                });
              }
            },
            onError: (Object error) {
              if (mounted) {
                setState(() {
                  _checkingSchoolEmail = false;
                  _schoolEmailError = _authError(error);
                });
              }
            },
          );
    }
    _inventorySubscription = widget.backend.watchInventory().listen(
      (items) {
        if (mounted) {
          setState(() {
            _itemsList = items;
            _inventoryError = null;
          });
        }
      },
      onError: (Object error) {
        if (mounted) setState(() => _inventoryError = _authError(error));
      },
    );
  }

  Future<void> _recordPresence() async {
    if (!_administrator && !_accountActive) return;
    try {
      await widget.backend.recordPresence();
      _presenceWarningShown = false;
    } catch (error) {
      debugPrint('Status kehadiran belum tersimpan: $error');
      if (!mounted) return;
      if (!_presenceWarningShown) {
        _presenceWarningShown = true;
        _showSnackBar(
          context,
          'Status kehadiran belum tersimpan. Sistem akan mencoba kembali.',
        );
      }
    }
  }

  Future<void> _loadProfilePhoto() async {
    try {
      final profile = await widget.backend.loadProfile(widget.account.uid);
      final path = profile['photoUrl'] as String? ?? '';
      final bytes = await widget.backend.loadProfileImage(path);
      if (mounted) setState(() => _profilePhotoBytes = bytes);
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Foto profil tidak dapat dimuat: ${_authError(error)}',
        );
      }
    }
  }

  Future<void> _loadSchoolEmailStatus() async {
    try {
      final verified = await widget.backend.hasVerifiedSchoolEmail(
        widget.account.uid,
      );
      if (mounted) {
        setState(() {
          _schoolEmailVerified = verified;
          _checkingSchoolEmail = false;
          _schoolEmailError = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _checkingSchoolEmail = false;
          _schoolEmailError = _authError(error);
        });
      }
    }
  }

  @override
  void dispose() {
    _inventorySubscription?.cancel();
    _schoolEmailSubscription?.cancel();
    _accountActiveSubscription?.cancel();
    _presenceTimer?.cancel();
    super.dispose();
  }

  Future<void> _showDisabledAccountNotice() async {
    if (_disabledDialogOpen || !mounted || _accountActive) return;
    _disabledDialogOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.person_off_rounded,
          size: 38,
          color: Theme.of(dialogContext).colorScheme.error,
        ),
        title: const Text('Akun mahasiswa dinonaktifkan'),
        content: const Text(
          'Akses akun ini sementara dihentikan oleh Administrator. Anda tidak '
          'dapat menggunakan fitur aplikasi. Hubungi Administrator atau keluar '
          'dari akun.',
        ),
        actions: [
          FilledButton.icon(
            key: const ValueKey('disabled-account-logout'),
            onPressed: () {
              Navigator.pop(dialogContext);
              widget.onLogout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
    _disabledDialogOpen = false;
  }

  Future<void> _showActivationNotice() async {
    if (_activationDialogOpen || !mounted || !_accountActive) return;
    try {
      final shouldShow = await widget.backend.consumeActivationNotice();
      if (!mounted || !shouldShow) return;
      _activationDialogOpen = true;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(
            Icons.verified_user_rounded,
            size: 38,
            color: _emeraldAccent,
          ),
          title: const Text('Akun Anda sudah aktif'),
          content: const Text(
            'Administrator telah mengaktifkan kembali akun Anda. Semua fitur '
            'mahasiswa kini dapat digunakan.',
          ),
          actions: [
            FilledButton(
              key: const ValueKey('account-reactivated-dismiss'),
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
      _activationDialogOpen = false;
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Status aktivasi berhasil dimuat, tetapi notifikasi gagal diperiksa: '
          '${_authError(error)}',
        );
      }
    }
  }

  List<_DashboardDestination> get _destinations => _administrator
      ? const [
          _DashboardDestination(
            id: 'home',
            label: 'Beranda',
            icon: Icons.grid_view_rounded,
          ),
          _DashboardDestination(
            id: 'inventory',
            label: 'Kelola Barang',
            icon: Icons.inventory_2_rounded,
          ),
          _DashboardDestination(
            id: 'loans',
            label: 'Pinjaman',
            icon: Icons.swap_horiz_rounded,
          ),
          _DashboardDestination(
            id: 'students',
            label: 'Akun',
            icon: Icons.groups_2_rounded,
          ),
          _DashboardDestination(
            id: 'profile',
            label: 'Profil',
            icon: Icons.person_rounded,
          ),
        ]
      : const [
          _DashboardDestination(
            id: 'home',
            label: 'Beranda',
            icon: Icons.grid_view_rounded,
          ),
          _DashboardDestination(
            id: 'explore',
            label: 'Jelajahi',
            icon: Icons.search_rounded,
          ),
          _DashboardDestination(
            id: 'loans',
            label: 'Pinjaman',
            icon: Icons.swap_horiz_rounded,
          ),
          _DashboardDestination(
            id: 'confirm',
            label: 'Pindai QR',
            icon: Icons.qr_code_scanner_rounded,
          ),
          _DashboardDestination(
            id: 'profile',
            label: 'Profil',
            icon: Icons.person_rounded,
          ),
        ];

  Future<void> _saveItem(InventoryRecord item) async {
    if (item.id.isEmpty) {
      await widget.backend.createInventory(item);
    } else {
      await widget.backend.updateInventory(item);
    }
    if (mounted) {
      _showSnackBar(context, 'Barang "${item.name}" berhasil disimpan.');
    }
  }

  Future<void> _deleteItem(InventoryRecord item) async {
    try {
      await widget.backend.deactivateInventory(item.id);
      if (mounted) {
        _showSnackBar(context, 'Barang "${item.name}" dinonaktifkan.');
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Gagal menghapus barang: ${_authError(error)}');
      }
    }
  }

  Future<void> _showInventoryQr(InventoryRecord item) async {
    try {
      final token = await widget.backend.getInventoryQrToken(item.id);
      if (!mounted) return;
      final qrData = 'sipinjam:v1:item:${item.id}:$token';
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          var saving = false;
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) => AlertDialog(
              icon: const Icon(Icons.qr_code_2_rounded, size: 34),
              title: const Text('Barcode peminjaman barang'),
              content: SizedBox(
                width: 310,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${item.name} · ${item.code}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 230,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Mahasiswa memindai QR ini untuk mengajukan pinjaman. '
                      'Pengajuan tetap menunggu persetujuan Administrator.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Tutup'),
                ),
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          setDialogState(() => saving = true);
                          try {
                            final image = await QrPainter(
                              data: qrData,
                              version: QrVersions.auto,
                              gapless: true,
                            ).toImageData(1024, format: ImageByteFormat.png);
                            if (image == null) {
                              throw StateError('QR tidak dapat dibuat.');
                            }
                            final savedPath = await FileSaver.instance.saveFile(
                              name: 'QR-${item.code}',
                              bytes: image.buffer.asUint8List(),
                              fileExtension: 'png',
                              mimeType: MimeType.png,
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            if (mounted) {
                              _showSnackBar(
                                context,
                                'Gambar QR tersimpan: $savedPath',
                              );
                            }
                          } catch (error) {
                            if (dialogContext.mounted) {
                              setDialogState(() => saving = false);
                            }
                            if (mounted) {
                              _showSnackBar(
                                context,
                                'Gagal mengunduh QR: ${_authError(error)}',
                              );
                            }
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded),
                  label: Text(saving ? 'Menyimpan...' : 'Unduh gambar'),
                ),
              ],
            ),
          );
        },
      );
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'QR barang gagal dimuat: ${_authError(error)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_administrator && (!_accountActive || _accountStatusError != null)) {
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _accountStatusError == null
                            ? Icons.person_off_rounded
                            : Icons.cloud_off_rounded,
                        color: Theme.of(context).colorScheme.error,
                        size: 44,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _accountStatusError == null
                            ? 'Akun mahasiswa dinonaktifkan'
                            : 'Status akun tidak dapat diperiksa',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _accountStatusError ??
                            'Akses aplikasi dihentikan sementara oleh '
                                'Administrator. Hubungi Administrator untuk '
                                'mengaktifkan kembali akun.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: const ValueKey('disabled-account-exit'),
                        onPressed: widget.onLogout,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Keluar dari akun'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final destinations = _destinations;
    final selected = destinations[_selectedIndex];
    final desktop = MediaQuery.sizeOf(context).width >= 1100;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Row(
        children: [
          if (desktop)
            _DashboardSidebar(
              destinations: destinations,
              selectedIndex: _selectedIndex,
              administrator: _administrator,
              onSelected: _selectDestination,
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _DashboardHeader(
                    account: widget.account,
                    administrator: _administrator,
                    backend: widget.backend,
                    profilePhotoBytes: _profilePhotoBytes,
                    onLogout: widget.onLogout,
                    onOpenLoans: () => _selectDestination(
                      _destinations.indexWhere(
                        (destination) => destination.id == 'loans',
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.zero,
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeInOutCubic,
                      alignment: Alignment.topCenter,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        opacity: desktop || _mobileSectionHeaderVisible ? 1 : 0,
                        child: desktop || _mobileSectionHeaderVisible
                            ? Padding(
                                padding: EdgeInsets.fromLTRB(
                                  desktop ? 28 : 20,
                                  desktop ? 12 : 4,
                                  desktop ? 28 : 20,
                                  desktop ? 12 : 4,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 1200,
                                    ),
                                    child: _DashboardSectionHeader(
                                      administrator: _administrator,
                                      destination: selected.label,
                                      onOpenPortal: () =>
                                          _showSevimaPortalDialog(context),
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => Center(
                        child: SizedBox(
                          width: math.min(constraints.maxWidth, 1200),
                          height: constraints.maxHeight,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: desktop ? 28 : 18,
                            ),
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (notification) {
                                if (!desktop &&
                                    notification.depth == 0 &&
                                    notification is ScrollUpdateNotification) {
                                  final shouldShow =
                                      notification.metrics.pixels <= 8;
                                  if (shouldShow !=
                                      _mobileSectionHeaderVisible) {
                                    setState(
                                      () => _mobileSectionHeaderVisible =
                                          shouldShow,
                                    );
                                  }
                                }
                                return false;
                              },
                              child: ScrollConfiguration(
                                behavior: const _DashboardScrollBehavior(),
                                child: IndexedStack(
                                  index: _selectedIndex,
                                  children: [
                                    for (
                                      var index = 0;
                                      index < destinations.length;
                                      index++
                                    )
                                      KeyedSubtree(
                                        key: ValueKey(
                                          'page-${destinations[index].id}',
                                        ),
                                        child: TickerMode(
                                          enabled: index == _selectedIndex,
                                          child:
                                              _visitedDestinations.contains(
                                                destinations[index].id,
                                              )
                                              ? _buildPage(
                                                  context,
                                                  index,
                                                  active:
                                                      index == _selectedIndex,
                                                )
                                              : const SizedBox.shrink(),
                                        ),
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
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: desktop
          ? null
          : _BottomDock(
              destinations: destinations,
              selectedIndex: _selectedIndex,
              onSelected: _selectDestination,
            ),
    );
  }

  Widget _buildPage(BuildContext context, int index, {required bool active}) {
    switch (_destinations[index].id) {
      case 'home':
        return _DashboardHome(
          account: widget.account,
          administrator: _administrator,
          backend: widget.backend,
          items: _itemsList,
          active: active,
          onNavigate: (destination) {
            final index = _destinations.indexWhere(
              (entry) => entry.id == destination,
            );
            _selectDestination(index);
          },
        );
      case 'explore':
        if (!_administrator && !_schoolEmailVerified) {
          return _SchoolEmailRequiredPage(
            loading: _checkingSchoolEmail,
            error: _schoolEmailError,
            onGoToProfile: () {
              final index = _destinations.indexWhere(
                (entry) => entry.id == 'profile',
              );
              _selectDestination(index);
            },
          );
        }
        return _StudentExplorePage(
          items: _itemsList,
          error: _inventoryError,
          onScanQr: () => _selectDestination(
            _destinations.indexWhere((entry) => entry.id == 'confirm'),
          ),
        );
      case 'inventory':
        return _AdminInventoryPage(
          items: _itemsList,
          error: _inventoryError,
          backend: widget.backend,
          onSaveItem: _saveItem,
          onDeleteItem: _deleteItem,
          onShowQr: _showInventoryQr,
        );
      case 'loans':
        if (!_administrator && !_schoolEmailVerified) {
          return _SchoolEmailRequiredPage(
            loading: _checkingSchoolEmail,
            error: _schoolEmailError,
            onGoToProfile: () {
              final index = _destinations.indexWhere(
                (entry) => entry.id == 'profile',
              );
              _selectDestination(index);
            },
          );
        }
        return _LoansPage(
          administrator: _administrator,
          account: widget.account,
          backend: widget.backend,
          active: active,
        );
      case 'confirm':
        if (!_schoolEmailVerified) {
          return _SchoolEmailRequiredPage(
            loading: _checkingSchoolEmail,
            error: _schoolEmailError,
            onGoToProfile: () {
              final index = _destinations.indexWhere(
                (entry) => entry.id == 'profile',
              );
              _selectDestination(index);
            },
          );
        }
        return _StudentQrConfirmPage(
          backend: widget.backend,
          account: widget.account,
          items: _itemsList,
        );
      case 'students':
        return _AccountsPage(backend: widget.backend, active: active);
      case 'profile':
        return _ProfilePage(
          account: widget.account,
          backend: widget.backend,
          active: active,
          onPhotoChanged: (bytes) {
            if (mounted) setState(() => _profilePhotoBytes = bytes);
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _DashboardAccessActions extends StatelessWidget {
  const _DashboardAccessActions({
    required this.administrator,
    required this.onOpenPortal,
  });

  final bool administrator;
  final VoidCallback onOpenPortal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = SizedBox(
      key: const ValueKey('dashboard-access-status'),
      width: administrator ? 108 : 132,
      height: 28,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: .45),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: colors.primary.withValues(alpha: .2)),
        ),
        alignment: Alignment.center,
        child: Text(
          administrator ? 'Akses Admin Aktif' : 'Akses Mahasiswa Aktif',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.primary,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
    final portal = SizedBox(
      key: const ValueKey('dashboard-portal-link'),
      width: 146,
      height: 28,
      child: ElevatedButton.icon(
        onPressed: onOpenPortal,
        icon: const Icon(
          Icons.notifications_active_rounded,
          size: 12,
          color: Colors.amber,
        ),
        label: const Text(
          'Portal Siakad & EdLink',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _bluePrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(146, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 9),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.centerRight,
        child: constraints.maxWidth < 262
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [status, const SizedBox(height: 6), portal],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [status, const SizedBox(width: 6), portal],
              ),
      ),
    );
  }
}

class _DashboardSectionHeader extends StatelessWidget {
  const _DashboardSectionHeader({
    required this.administrator,
    required this.destination,
    required this.onOpenPortal,
  });

  final bool administrator;
  final String destination;
  final VoidCallback onOpenPortal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          administrator ? 'PORTAL ADMINISTRATOR' : 'PORTAL MAHASISWA',
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          destination.toUpperCase(),
          style: TextStyle(
            color: colors.primary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final actions = _DashboardAccessActions(
          administrator: administrator,
          onOpenPortal: onOpenPortal,
        );
        if (constraints.maxWidth < 540) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [title, const SizedBox(height: 8), actions],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: title),
            actions,
          ],
        );
      },
    );
  }
}

class _DashboardDestination {
  const _DashboardDestination({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;
  final IconData icon;
}

class _DashboardScrollBehavior extends MaterialScrollBehavior {
  const _DashboardScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return switch (getPlatform(context)) {
      TargetPlatform.iOS => const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      TargetPlatform.android => const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      _ => const ClampingScrollPhysics(),
    };
  }
}

class _DashboardSidebar extends StatelessWidget {
  const _DashboardSidebar({
    required this.destinations,
    required this.selectedIndex,
    required this.administrator,
    required this.onSelected,
  });

  final List<_DashboardDestination> destinations;
  final int selectedIndex;
  final bool administrator;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 252,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          right: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: .35),
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 20, 16, 26),
              child: _BrandHeaderCompact(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
              child: Text(
                administrator ? 'WORKSPACE ADMIN' : 'WORKSPACE MAHASISWA',
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
            for (var index = 0; index < destinations.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                child: _SidebarDestinationButton(
                  destination: destinations[index],
                  selected: index == selectedIndex,
                  onTap: () => onSelected(index),
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colors.primary,
                      colors.primary.withValues(
                        alpha: colors.brightness == Brightness.dark ? .7 : 1,
                      ),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.verified_user_rounded,
                      color: colors.onPrimary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Portal resmi FTI UNHASY',
                        style: TextStyle(
                          color: colors.onPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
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

class _SidebarDestinationButton extends StatelessWidget {
  const _SidebarDestinationButton({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _DashboardDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _DisplaySettingsScope.of(context).accentColor;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('dashboard-nav-${destination.label}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Box(
          style: BoxStyler()
              .padding(.symmetric(horizontal: 14, vertical: 13))
              .borderRadius(.circular(14))
              .color(
                selected
                    ? Theme.of(context).colorScheme.primaryContainer
                          .withValues(alpha: .58)
                    : Colors.transparent,
              ),
          child: Row(
            children: [
              Icon(
                destination.icon,
                size: 20,
                color: selected ? accent : _textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  destination.label,
                  style: TextStyle(
                    color: selected ? accent : _textMuted,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              if (selected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// HEADER DASHBOARD
class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.account,
    required this.administrator,
    required this.backend,
    required this.profilePhotoBytes,
    required this.onLogout,
    required this.onOpenLoans,
  });

  final LocalAccount account;
  final bool administrator;
  final AccountBackend backend;
  final Uint8List? profilePhotoBytes;
  final VoidCallback onLogout;
  final VoidCallback onOpenLoans;

  @override
  Widget build(BuildContext context) {
    final settings = _DisplaySettingsScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final avatar = CircleAvatar(
      radius: 19,
      backgroundColor: settings.accentColor,
      backgroundImage: profilePhotoBytes == null
          ? null
          : MemoryImage(profilePhotoBytes!),
      child: profilePhotoBytes != null
          ? null
          : Text(
              account.name.isEmpty ? '?' : account.name[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: settings.themeMode == ThemeMode.dark
              ? 'Gunakan mode terang'
              : 'Gunakan mode gelap',
          onPressed: () => _updateDisplaySettings(
            context,
            account: account,
            backend: backend,
            themeMode: settings.themeMode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark,
          ),
          icon: Icon(
            settings.themeMode == ThemeMode.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded,
            size: 19,
          ),
          style: IconButton.styleFrom(
            foregroundColor: colors.onSurface,
            backgroundColor: colors.surfaceContainerHighest,
          ),
        ),
        const SizedBox(width: 4),
        _NotificationBell(
          account: account,
          backend: backend,
          onOpenLoans: onOpenLoans,
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Keluar Portal',
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded, size: 20),
          style: IconButton.styleFrom(
            foregroundColor: colors.error,
            backgroundColor: colors.errorContainer.withValues(alpha: .55),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 520;
        final showAccountName = width >= 1100 && settings.fontScale < 1.25;
        final showOnline = width >= 850 && settings.fontScale < 1.25;
        final clockInline =
            width >= 1250 && settings.clockVisible && settings.fontScale < 1.25;
        final accountDetails = showAccountName
            ? ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        administrator
                            ? 'Administrator · FTI UNHASY'
                            : 'Mahasiswa · FTI UNHASY',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink();
        final onlineIndicator = showOnline
            ? Container(
                margin: const EdgeInsets.only(right: 14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: .2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PulsingDot(),
                    const SizedBox(width: 6),
                    Text(
                      'ONLINE',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink();

        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: .35),
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            compact ? 12 : 24,
            12,
            compact ? 12 : 20,
            12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (compact) ...[
                Row(
                  children: [
                    const Expanded(child: _BrandHeaderCompact()),
                    avatar,
                  ],
                ),
                if (settings.clockVisible) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _WibClock(compact: true)),
                      const SizedBox(width: 8),
                      actions,
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: actions),
                ],
              ] else
                Row(
                  children: [
                    const _BrandHeaderCompact(),
                    if (clockInline) ...[
                      const SizedBox(width: 18),
                      const _WibClock(),
                    ],
                    const Spacer(),
                    if (showOnline) onlineIndicator,
                    avatar,
                    accountDetails,
                    const SizedBox(width: 12),
                    actions,
                  ],
                ),
              if (!compact && !clockInline && settings.clockVisible)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _WibClock(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationBell extends StatefulWidget {
  const _NotificationBell({
    required this.account,
    required this.backend,
    required this.onOpenLoans,
  });

  final LocalAccount account;
  final AccountBackend backend;
  final VoidCallback onOpenLoans;

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell> {
  StreamSubscription<List<LoanRecord>>? _subscription;
  Timer? _timer;
  List<LoanRecord> _loans = [];
  String? _error;
  bool _receivedInitialLoans = false;
  final Set<String> _knownLoanIds = {};
  final Map<String, String> _knownLoanStatuses = {};
  final Set<String> _seenDueSoonIds = {};
  final Set<String> _seenOverdueIds = {};

  @override
  void initState() {
    super.initState();
    _subscription = widget.backend
        .watchLoans(widget.account)
        .listen(
          (loans) {
            if (mounted) {
              final isInitialUpdate = !_receivedInitialLoans;
              final newTodayLoans = loans
                  .where(
                    (loan) =>
                        !_knownLoanIds.contains(loan.id) &&
                        _isToday(loan.createdAt) &&
                        loan.status != 'rejected',
                  )
                  .toList();
              final hasStatusUpdates = loans.any((loan) {
                final previousStatus = _knownLoanStatuses[loan.id];
                return previousStatus != null && previousStatus != loan.status;
              });
              _knownLoanIds.addAll(loans.map((loan) => loan.id));
              _knownLoanStatuses.addEntries(
                loans.map((loan) => MapEntry(loan.id, loan.status)),
              );
              if (isInitialUpdate) {
                _receivedInitialLoans = true;
                _seenDueSoonIds.addAll(
                  _dueSoonFor(loans).map((loan) => loan.id),
                );
                _seenOverdueIds.addAll(
                  _overdueFor(loans).map((loan) => loan.id),
                );
              } else if ((newTodayLoans.isNotEmpty || hasStatusUpdates) &&
                  _notificationsEnabled) {
                _playNotificationSound();
              }
              setState(() {
                _loans = loans;
                _error = null;
              });
            }
          },
          onError: (Object error) {
            if (mounted) setState(() => _error = _authError(error));
          },
        );
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        _checkDeadlineSounds();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  List<LoanRecord> get _dueSoon {
    return _dueSoonFor(_loans);
  }

  List<LoanRecord> _dueSoonFor(List<LoanRecord> loans) {
    final now = DateTime.now().toUtc();
    return loans.where((loan) {
      if (loan.status != 'active' || loan.dueAt == null) return false;
      return loan.dueAt!.toUtc().difference(now) <= const Duration(minutes: 30);
    }).toList();
  }

  List<LoanRecord> _overdueFor(List<LoanRecord> loans) {
    final now = DateTime.now().toUtc();
    return loans
        .where(
          (loan) =>
              loan.status == 'active' &&
              loan.dueAt != null &&
              !loan.dueAt!.toUtc().isAfter(now),
        )
        .toList();
  }

  List<LoanRecord> get _notificationLoans {
    final now = DateTime.now().toUtc();
    final historyCutoff = now.subtract(const Duration(days: 14));
    final relevant =
        _loans.where((loan) {
          switch (loan.status) {
            case 'pending':
            case 'approved':
              return true;
            case 'active':
              final dueAt = loan.dueAt?.toUtc();
              return dueAt != null &&
                  dueAt.difference(now) <= const Duration(minutes: 30);
            case 'returned':
            case 'rejected':
              final activityAt = (loan.returnedAt ?? loan.createdAt)?.toUtc();
              return activityAt != null && !activityAt.isBefore(historyCutoff);
            default:
              return false;
          }
        }).toList()..sort(
          (a, b) =>
              _notificationTimestampFor(b)
                  .compareTo(_notificationTimestampFor(a)),
        );
    return relevant.take(12).toList();
  }

  DateTime _notificationTimestampFor(LoanRecord loan) =>
      loan.returnedAt ??
      (loan.status == 'active' ? loan.dueAt : null) ??
      loan.createdAt ??
      DateTime.fromMillisecondsSinceEpoch(0);

  bool get _notificationsEnabled =>
      _DisplaySettingsScope.of(context).notificationsEnabled;

  bool _isToday(DateTime? value) {
    if (value == null) return false;
    final local = value.toLocal();
    final now = DateTime.now();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }

  void _checkDeadlineSounds() {
    final dueSoon = _dueSoon.map((loan) => loan.id).toSet();
    final overdue = _overdueFor(_loans).map((loan) => loan.id).toSet();
    final newlyDue = dueSoon.difference(_seenDueSoonIds);
    final newlyOverdue = overdue.difference(_seenOverdueIds);
    _seenDueSoonIds.addAll(dueSoon);
    _seenOverdueIds.addAll(overdue);
    if ((newlyDue.isNotEmpty || newlyOverdue.isNotEmpty) &&
        _notificationsEnabled) {
      _playNotificationSound();
    }
  }

  void _playNotificationSound() {
    unawaited(
      SystemSound.play(SystemSoundType.alert).catchError((Object error) {
        debugPrint('Suara notifikasi tidak tersedia: $error');
      }),
    );
  }

  Future<void> _openNotifications() async {
    final settings = _DisplaySettingsScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        final pendingCount = _loans
            .where(
              (loan) => loan.status == 'pending' || loan.status == 'approved',
            )
            .length;
        final dueCount = _dueSoon.length;
        final returnedCount = _loans
            .where((loan) => loan.status == 'returned')
            .length;
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: SizedBox(
            width: 560,
            height: MediaQuery.sizeOf(dialogContext).height * .84,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: colors.primaryContainer,
                        child: Icon(
                          Icons.notifications_active_rounded,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.account.role == 'admin'
                                  ? 'Notifikasi Administrator'
                                  : 'Notifikasi Peminjaman',
                              style: TextStyle(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Status transaksi tersinkron dengan riwayat pinjaman.',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('notification-close'),
                        tooltip: 'Tutup notifikasi',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _notificationSummaryChip(
                        context: dialogContext,
                        label: 'Menunggu',
                        count: pendingCount,
                        color: Colors.orange,
                      ),
                      _notificationSummaryChip(
                        context: dialogContext,
                        label: 'Tenggat',
                        count: dueCount,
                        color: dueCount > 0 ? colors.error : colors.primary,
                      ),
                      _notificationSummaryChip(
                        context: dialogContext,
                        label: 'Selesai',
                        count: returnedCount,
                        color: _emeraldAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    key: const ValueKey('notification-setting-switch'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: const Text('Pengingat di aplikasi'),
                    subtitle: const Text(
                      'Bunyikan peringatan saat ada status baru atau tenggat mendekat.',
                    ),
                    value: settings.notificationsEnabled,
                    onChanged: (enabled) => _updateDisplaySettings(
                      dialogContext,
                      account: widget.account,
                      backend: widget.backend,
                      notificationsEnabled: enabled,
                    ),
                  ),
                  const Divider(height: 16),
                  Expanded(
                    child: _error != null
                        ? Center(
                            child: _StatusStrip(
                              title: 'Notifikasi gagal dimuat',
                              detail: _error!,
                            ),
                          )
                        : !settings.notificationsEnabled
                        ? const Center(
                            child: _StatusStrip(
                              title: 'Pengingat dinonaktifkan',
                              detail: 'Aktifkan pengingat untuk melihat aktivitas status terbaru.',
                            ),
                          )
                        : _notificationLoans.isEmpty
                        ? const Center(
                            child: _StatusStrip(
                              title: 'Belum ada notifikasi',
                              detail: 'Pengajuan, pengembalian, atau tenggat akan muncul di sini.',
                            ),
                          )
                        : ListView.separated(
                            key: const ValueKey('notification-list'),
                            itemCount: _notificationLoans.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final loan = _notificationLoans[index];
                              final color = _notificationColor(loan, colors);
                              final timestamp =
                                  loan.returnedAt ??
                                  (loan.status == 'active'
                                      ? loan.dueAt
                                      : loan.createdAt);
                              final subtitle = widget.account.role == 'admin'
                                  ? '${loan.borrowerName} · NIM ${loan.nim}\n'
                                        '${_notificationMessage(loan)}'
                                  : _notificationMessage(loan);
                              return Container(
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(17),
                                  border: Border.all(
                                    color: color.withValues(alpha: .2),
                                  ),
                                ),
                                child: Material(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(17),
                                  child: ListTile(
                                    key: ValueKey(
                                      'notification-loan-${loan.id}',
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 3,
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor: color.withValues(
                                        alpha: .12,
                                      ),
                                      child: Icon(
                                        _notificationIcon(loan),
                                        color: color,
                                        size: 19,
                                      ),
                                    ),
                                    title: Text(
                                      loan.itemName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '$subtitle\n${timestamp == null ? 'Waktu tidak tersedia' : _formatLoanDate(timestamp)}',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        height: 1.35,
                                      ),
                                    ),
                                    isThreeLine: true,
                                    trailing: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 96,
                                      ),
                                      child: Text(
                                        _notificationStatusLabel(loan),
                                        maxLines: 2,
                                        textAlign: TextAlign.end,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    onTap: () {
                                      Navigator.pop(dialogContext);
                                      widget.onOpenLoans();
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.account.role == 'admin'
                              ? 'Pengajuan menunggu, tenggat dekat, dan aktivitas 14 hari terakhir.'
                              : 'Pembaruan status transaksi dan pengingat tenggat Anda.',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        key: const ValueKey('notification-open-history'),
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          widget.onOpenLoans();
                        },
                        icon: const Icon(Icons.history_rounded, size: 18),
                        label: const Text('Riwayat'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _notificationStatusLabel(LoanRecord loan) => switch (loan.status) {
    'pending' => 'Menunggu',
    'approved' => 'Disetujui',
    'active' => _overdueFor([loan]).isNotEmpty ? 'Terlambat' : 'Dipinjam',
    'returned' => 'Dikembalikan',
    'rejected' => 'Ditolak',
    _ => loan.status,
  };

  IconData _notificationIcon(LoanRecord loan) => switch (loan.status) {
    'pending' => Icons.hourglass_top_rounded,
    'approved' => Icons.verified_outlined,
    'active' =>
      _overdueFor([loan]).isNotEmpty
          ? Icons.timer_off_outlined
          : Icons.timer_outlined,
    'returned' => Icons.assignment_turned_in_rounded,
    'rejected' => Icons.block_rounded,
    _ => Icons.notifications_outlined,
  };

  Color _notificationColor(LoanRecord loan, ColorScheme colors) =>
      switch (loan.status) {
        'pending' => Colors.orange,
        'approved' => colors.primary,
        'active' =>
          _overdueFor([loan]).isNotEmpty ? colors.error : Colors.orange,
        'returned' => _emeraldAccent,
        'rejected' => colors.error,
        _ => colors.onSurfaceVariant,
      };

  String _notificationMessage(LoanRecord loan) => switch (loan.status) {
    'pending' =>
      widget.account.role == 'admin'
          ? 'Pengajuan baru perlu ditinjau.'
          : 'Menunggu persetujuan Administrator.',
    'approved' =>
      widget.account.role == 'admin'
          ? 'Menunggu mahasiswa memindai QR serah-terima.'
          : 'Pengajuan disetujui. Silakan pindai QR serah-terima.',
    'active' =>
      _overdueFor([loan]).isNotEmpty
          ? 'Pengembalian melewati batas waktu.'
          : 'Tenggat pengembalian mendekat.',
    'returned' =>
      loan.returnedConditionStatus == null
          ? 'Pengembalian telah dicatat.'
          : 'Pengembalian dicatat · Kondisi ${inventoryConditionLabel(loan.returnedConditionStatus!)}.',
    'rejected' => 'Pengajuan peminjaman ditolak.',
    _ => 'Status peminjaman diperbarui.',
  };

  @override
  Widget build(BuildContext context) {
    final settings = _DisplaySettingsScope.of(context);
    final alerts = settings.notificationsEnabled
        ? _notificationLoans.length
        : 0;
    return IconButton(
      key: const ValueKey('notification-bell'),
      tooltip: settings.notificationsEnabled
          ? 'Notifikasi ($alerts)'
          : 'Notifikasi nonaktif',
      onPressed: _openNotifications,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            settings.notificationsEnabled
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
            size: 20,
          ),
          if (alerts > 0)
            Positioned(
              right: -7,
              top: -5,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: const BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  alerts > 9 ? '9+' : '$alerts',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
      style: IconButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
  }
}

Widget _notificationSummaryChip({
  required BuildContext context,
  required String label,
  required int count,
  required Color color,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      '$label · $count',
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
    ),
  );
}

class _WibClock extends StatefulWidget {
  const _WibClock({this.compact = false});

  final bool compact;

  @override
  State<_WibClock> createState() => _WibClockState();
}

class _WibClockState extends State<_WibClock> {
  late DateTime _now;
  late final Timer _timer;

  static const _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  static const _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _now = _currentWibTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = _currentWibTime());
    });
  }

  DateTime _currentWibTime() =>
      DateTime.now().toUtc().add(const Duration(hours: 7));

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _DisplaySettingsScope.of(context);
    final time =
        '${_twoDigits(_now.hour)}:${_twoDigits(_now.minute)}:${_twoDigits(_now.second)}';
    final date =
        '${_weekdays[_now.weekday - 1]}, ${_now.day} ${_months[_now.month - 1]} ${_now.year}';
    final dateLabel = widget.compact
        ? '${_weekdays[_now.weekday - 1].substring(0, 3)}, '
              '${_now.day} ${_months[_now.month - 1].substring(0, 3)} ${_now.year}'
        : date;
    final clockStyle = settings.clockBackgroundChoice;
    final background = switch (clockStyle) {
      'Ocean' => const Color(0xFFE0F2FE),
      'Lavender' => const Color(0xFFF3E8FF),
      'Forest' => const Color(0xFFDCFCE7),
      _ => Theme.of(context).colorScheme.surfaceContainerHighest,
    };
    final textStyle = settings.clockFontChoice == 'System'
        ? const TextStyle()
        : GoogleFonts.getFont(settings.clockFontChoice);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 10 : 14,
        vertical: widget.compact ? 7 : 8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: .35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 17,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: widget.compact ? 6 : 9),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$time WIB',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontSize:
                        (widget.compact ? 11 : 12) * settings.clockFontScale,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  dateLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize:
                        (widget.compact ? 9 : 10) * settings.clockFontScale,
                    fontWeight: FontWeight.w600,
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

String _twoDigits(int value) => value.toString().padLeft(2, '0');

class _BrandHeaderCompact extends StatelessWidget {
  const _BrandHeaderCompact();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SiPinjamLogo(size: 38),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SiPinjam FTI',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'FTI UNHASY JOMBANG',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// BOTTOM NAVIGATION DOCK FLOATING
class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_DashboardDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 82 + safeBottom,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, safeBottom + 10),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(
                    alpha: colors.brightness == Brightness.dark ? .96 : .94,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .16),
                      blurRadius: 18,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (var index = 0; index < destinations.length; index++)
                      Expanded(
                        child: _DockButton(
                          destination: destinations[index],
                          selected: index == selectedIndex,
                          onTap: () => onSelected(index),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _DashboardDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = colors.primary;
    return InkWell(
      key: ValueKey('dashboard-nav-${destination.label}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: .28),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              destination.icon,
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(height: 2),
            Text(
              destination.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                fontSize: 9,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// BERANDA DASHBOARD (HOME)
// ==========================================
class _DashboardHome extends StatefulWidget {
  const _DashboardHome({
    required this.account,
    required this.administrator,
    required this.backend,
    required this.items,
    required this.active,
    required this.onNavigate,
  });

  final LocalAccount account;
  final bool administrator;
  final AccountBackend backend;
  final List<InventoryRecord> items;
  final bool active;
  final ValueChanged<String> onNavigate;

  @override
  State<_DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<_DashboardHome>
    with SingleTickerProviderStateMixin {
  StreamSubscription<List<LoanRecord>>? _loanSubscription;
  StreamSubscription<List<LocalAccount>>? _profileSubscription;
  List<LoanRecord> _loans = [];
  int _studentCount = 0;
  int _administratorCount = 0;
  String? _loansError;
  String? _profilesError;
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _loanSubscription = widget.backend
        .watchLoans(widget.account)
        .listen(
          (loans) {
            if (mounted) {
              setState(() {
                _loans = loans;
                _loansError = null;
              });
            }
          },
          onError: (Object error) {
            if (mounted) setState(() => _loansError = _authError(error));
          },
        );
    if (widget.administrator) {
      _profileSubscription = widget.backend.watchProfiles().listen(
        (profiles) {
          if (mounted) {
            setState(() {
              _studentCount = profiles
                  .where((profile) => profile.role == 'mhs')
                  .length;
              _administratorCount = profiles
                  .where((profile) => profile.role == 'admin')
                  .length;
              _profilesError = null;
            });
          }
        },
        onError: (Object error) {
          if (mounted) {
            setState(() => _profilesError = _authError(error));
          }
        },
      );
    }
    if (!widget.active) _pauseSubscriptions();
  }

  @override
  void didUpdateWidget(covariant _DashboardHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      _resumeSubscriptions();
    } else {
      _pauseSubscriptions();
    }
  }

  void _pauseSubscriptions() {
    _loanSubscription?.pause();
    _profileSubscription?.pause();
  }

  void _resumeSubscriptions() {
    _loanSubscription?.resume();
    _profileSubscription?.resume();
  }

  @override
  void dispose() {
    _loanSubscription?.cancel();
    _profileSubscription?.cancel();
    _entranceController.dispose();
    super.dispose();
  }

  Widget _entrance({
    required double start,
    required double end,
    required Widget child,
  }) {
    final animation = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstName = widget.account.name.trim().split(' ').first;
    final wide = MediaQuery.sizeOf(context).width > 850;
    final activeLoans = _loans
        .where((loan) => loan.status == 'active')
        .toList();
    final overdueLoans = activeLoans.where((loan) {
      final dueAt = loan.dueAt;
      return dueAt != null && dueAt.isBefore(DateTime.now());
    }).length;
    final availableUnits = widget.items.fold<int>(
      0,
      (total, item) => total + item.available,
    );
    final stats = widget.administrator
        ? [
            _StatData(
              title: 'Jenis Barang',
              value: '${widget.items.length}',
              icon: Icons.inventory_2_rounded,
              color: _bluePrimary,
            ),
            _StatData(
              title: 'Sedang Dipinjam',
              value: '${activeLoans.length}',
              icon: Icons.swap_horiz_rounded,
              color: _emeraldAccent,
            ),
            _StatData(
              title: 'Lewat Tenggat',
              value: '$overdueLoans',
              icon: Icons.timer_off_rounded,
              color: overdueLoans > 0 ? Colors.redAccent : Colors.orange,
            ),
            _StatData(
              title: 'Akun Mahasiswa',
              value: '$_studentCount',
              icon: Icons.groups_2_rounded,
              color: _purpleAccent,
            ),
          ]
        : [
            _StatData(
              title: 'Unit Tersedia',
              value: '$availableUnits',
              icon: Icons.inventory_2_rounded,
              color: _bluePrimary,
            ),
            _StatData(
              title: 'Jenis Barang',
              value: '${widget.items.length}',
              icon: Icons.category_rounded,
              color: _purpleAccent,
            ),
            _StatData(
              title: 'Pinjaman Aktif',
              value: '${activeLoans.length}',
              icon: Icons.swap_horiz_rounded,
              color: _emeraldAccent,
            ),
            _StatData(
              title: 'Lewat Tenggat',
              value: '$overdueLoans',
              icon: Icons.timer_off_rounded,
              color: overdueLoans > 0 ? Colors.redAccent : Colors.orange,
            ),
          ];

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _entrance(
          start: 0,
          end: .58,
          child: _HeroBanner(
            administrator: widget.administrator,
            firstName: firstName,
            onExplore: () =>
                widget.onNavigate(widget.administrator ? 'loans' : 'explore'),
            onManage: () =>
                widget.onNavigate(widget.administrator ? 'inventory' : 'loans'),
          ),
        ),
        const SizedBox(height: 16),
        if (_loansError != null || _profilesError != null) ...[
          _ConnectionWarning(
            detail: [
              if (_profilesError != null) 'Ringkasan akun: $_profilesError',
              if (_loansError != null) 'Ringkasan pinjaman: $_loansError',
              'Data terakhir tetap ditampilkan. Sistem mencoba kembali otomatis.',
            ].join(' '),
          ),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 4 : 2;
            return GridView.count(
              crossAxisCount: columns,
              crossAxisSpacing: constraints.maxWidth < 360 ? 8 : 12,
              mainAxisSpacing: constraints.maxWidth < 360 ? 8 : 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisExtent: constraints.maxWidth < 360 ? 144 : 132,
              children: [
                for (var index = 0; index < stats.length; index++)
                  _entrance(
                    start: .12 + index * .06,
                    end: .68 + index * .06,
                    child: _StatCard(
                      key: ValueKey('overview-stat-${stats[index].title}'),
                      data: stats[index],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        if (widget.administrator) ...[
          _entrance(
            start: .28,
            end: .76,
            child: _AccountDistributionCard(
              administratorCount: _administratorCount,
              studentCount: _studentCount,
            ),
          ),
          const SizedBox(height: 20),
        ],
        _entrance(
          start: .34,
          end: .8,
          child: _StatusStrip(
            title: widget.administrator
                ? 'Pusat pengelolaan administrator'
                : 'Ruang layanan mahasiswa',
            detail: widget.administrator
                ? 'Kelola inventaris, peminjaman, dan akun mahasiswa melalui akses administrator.'
                : 'Jelajahi inventaris, ajukan peminjaman, dan pantau tenggat pengembalian.',
          ),
        ),
        const SizedBox(height: 20),
        _entrance(
          start: .42,
          end: .9,
          child: Text(
            'Fitur & Akses Portal',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.administrator && wide)
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.inventory_2_rounded,
                  title: 'Kelola Inventaris (Admin)',
                  detail: 'Tambah, edit, atau hapus data barang kampus.',
                  onTap: () => widget.onNavigate('inventory'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.groups_2_rounded,
                  title: 'Data Mahasiswa Terdaftar',
                  detail: 'Lihat daftar akun dan status mahasiswa FTI.',
                  onTap: () => widget.onNavigate('students'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Peminjaman aktif',
                  detail: 'Pantau batas waktu dan konfirmasi pengembalian.',
                  onTap: () => widget.onNavigate('loans'),
                ),
              ),
            ],
          )
        else if (widget.administrator)
          Column(
            children: [
              _QuickActionCard(
                icon: Icons.inventory_2_rounded,
                title: 'Kelola Inventaris',
                detail: 'Tambah, edit, atau hapus barang FTI.',
                onTap: () => widget.onNavigate('inventory'),
              ),
              const SizedBox(height: 10),
              _QuickActionCard(
                icon: Icons.swap_horiz_rounded,
                title: 'Peminjaman aktif',
                detail: 'Pantau tenggat dan konfirmasi pengembalian.',
                onTap: () => widget.onNavigate('loans'),
              ),
              const SizedBox(height: 10),
              _QuickActionCard(
                icon: Icons.groups_2_rounded,
                title: 'Kelola akun',
                detail: 'Buat akun dan tinjau profil mahasiswa.',
                onTap: () => widget.onNavigate('students'),
              ),
            ],
          )
        else
          Column(
            children: [
              _QuickActionCard(
                icon: Icons.search_rounded,
                title: 'Jelajahi & Pinjam Barang',
                detail: 'Cari alat, proyektor, kunci lab, dan ajukan pinjaman.',
                onTap: () => widget.onNavigate('explore'),
              ),
              const SizedBox(height: 10),
              _QuickActionCard(
                icon: Icons.swap_horiz_rounded,
                title: 'Pinjaman Saya',
                detail: 'Lihat status dan waktu pengembalian barang.',
                onTap: () => widget.onNavigate('loans'),
              ),
            ],
          ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.administrator,
    required this.firstName,
    required this.onExplore,
    required this.onManage,
  });

  final bool administrator;
  final String firstName;
  final VoidCallback onExplore;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Box(
      style: BoxStyler()
          .padding(.all(compact ? 20 : 30))
          .borderRadius(.circular(28))
          .linearGradient(
            colors: const [
              Color(0xFF10213B),
              Color(0xFF173451),
              Color(0xFF0F4564),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
          .shadow(
            .color(
              Colors.black.withValues(alpha: .2),
            ).blurRadius(25).offset(x: 0, y: 10),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Box(
            style: BoxStyler()
                .padding(.symmetric(horizontal: 12, vertical: 7))
                .borderRadius(.circular(20))
                .color(Colors.white.withValues(alpha: .12)),
            child: StyledText(
              'SELAMAT DATANG DI SIPINJAM FTI UNHASY',
              style: TextStyler()
                  .color(const Color(0xFF7DD3FC))
                  .fontSize(10)
                  .fontWeight(.w800)
                  .letterSpacing(.8),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Halo, $firstName! Selamat Datang.',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 22 : 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Anda dapat menjelajahi barang inventaris Fakultas Teknologi Informasi UNHASY sekaligus mengelola data barang dan mahasiswa.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onExplore,
                icon: Icon(
                  administrator
                      ? Icons.swap_horiz_rounded
                      : Icons.search_rounded,
                  size: 18,
                ),
                label: Text(
                  administrator ? 'Lihat Peminjaman' : 'Jelajahi Barang',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _bluePrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onManage,
                icon: Icon(
                  administrator
                      ? Icons.inventory_2_outlined
                      : Icons.swap_horiz_rounded,
                  size: 18,
                ),
                label: Text(
                  administrator ? 'Kelola Inventaris' : 'Pinjaman Saya',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatData {
  const _StatData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data, super.key});

  final _StatData data;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Box(
      style: BoxStyler()
          .padding(.all(18))
          .color(_mixSurface())
          .borderRadius(.circular(22))
          .border(.color(_mixOutline()))
          .shadow(
            .color(
              Colors.black.withValues(alpha: .035),
            ).blurRadius(16).offset(x: 0, y: 6),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Box(
            style: BoxStyler()
                .padding(.all(10))
                .borderRadius(.circular(14))
                .color(data.color.withValues(alpha: .12)),
            child: Icon(data.icon, size: 20, color: data.color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.value,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountDistributionCard extends StatelessWidget {
  const _AccountDistributionCard({
    required this.administratorCount,
    required this.studentCount,
  });

  final int administratorCount;
  final int studentCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = administratorCount + studentCount;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: .05),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          final chart = SizedBox(
            width: compact ? 172 : 190,
            height: compact ? 172 : 190,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _AccountDonutPainter(
                      administratorCount: administratorCount,
                      studentCount: studentCount,
                      administratorColor: _bluePrimary,
                      studentColor: _purpleAccent,
                      trackColor: colors.surfaceContainerHighest,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$total',
                      key: const ValueKey('overview-account-total'),
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 32,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Total akun',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
          final legend = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AccountRoleLegend(
                title: 'Administrator',
                detail: 'Akun pengelola sistem',
                count: administratorCount,
                color: _bluePrimary,
                key: const ValueKey('overview-account-admin'),
              ),
              const SizedBox(height: 12),
              _AccountRoleLegend(
                title: 'Mahasiswa',
                detail: 'Akun mahasiswa terdaftar',
                count: studentCount,
                color: _purpleAccent,
                key: const ValueKey('overview-account-student'),
              ),
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer.withValues(alpha: .7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.donut_large_rounded,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Komposisi akun terdaftar',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Perbandingan role Administrator dan Mahasiswa.',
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
              const SizedBox(height: 20),
              if (compact) ...[
                Center(child: chart),
                const SizedBox(height: 12),
                legend,
              ] else
                Row(
                  children: [
                    chart,
                    const SizedBox(width: 24),
                    Expanded(child: legend),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                'Diagram menunjukkan jumlah seluruh akun yang terdaftar '
                'berdasarkan role. Total merupakan penjumlahan akun '
                'Administrator dan Mahasiswa.',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountRoleLegend extends StatelessWidget {
  const _AccountRoleLegend({
    required this.title,
    required this.detail,
    required this.count,
    required this.color,
    super.key,
  });

  final String title;
  final String detail;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountDonutPainter extends CustomPainter {
  const _AccountDonutPainter({
    required this.administratorCount,
    required this.studentCount,
    required this.administratorColor,
    required this.studentColor,
    required this.trackColor,
  });

  final int administratorCount;
  final int studentCount;
  final Color administratorColor;
  final Color studentColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = math.min(size.width, size.height) * .12;
    final bounds = Offset.zero & size;
    final arcBounds = bounds.deflate(strokeWidth / 2);
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcBounds, 0, math.pi * 2, false, trackPaint);

    final total = administratorCount + studentCount;
    if (total == 0) return;

    final gap = total > 1 ? .07 : 0.0;
    final availableSweep = math.pi * 2 - gap;
    final adminSweep = availableSweep * administratorCount / total;
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    var start = -math.pi / 2;
    if (administratorCount > 0) {
      arcPaint.color = administratorColor;
      canvas.drawArc(arcBounds, start, adminSweep, false, arcPaint);
      start += adminSweep + gap;
    }
    if (studentCount > 0) {
      arcPaint.color = studentColor;
      canvas.drawArc(
        arcBounds,
        start,
        availableSweep - adminSweep,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AccountDonutPainter oldDelegate) =>
      oldDelegate.administratorCount != administratorCount ||
      oldDelegate.studentCount != studentCount ||
      oldDelegate.administratorColor != administratorColor ||
      oldDelegate.studentColor != studentColor ||
      oldDelegate.trackColor != trackColor;
}

class _ConnectionWarning extends StatelessWidget {
  const _ConnectionWarning({required this.detail});

  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(
          alpha: colors.brightness == Brightness.dark ? .34 : .62,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.error.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_off_rounded, color: colors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Koneksi API sedang terganggu',
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontSize: 11,
                    height: 1.4,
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

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(
          alpha: colors.brightness == Brightness.dark ? .24 : .55,
        ),
        border: Border.all(color: colors.primary.withValues(alpha: .2)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: colors.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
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

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _bluePrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: _bluePrimary, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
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
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// INVENTORY MANAGEMENT
// ==========================================
