part of '../main.dart';

class _StudentExplorePage extends StatefulWidget {
  const _StudentExplorePage({
    required this.items,
    required this.error,
    required this.onScanQr,
  });

  final List<InventoryRecord> items;
  final String? error;
  final VoidCallback onScanQr;

  @override
  State<_StudentExplorePage> createState() => _StudentExplorePageState();
}

class _StudentExplorePageState extends State<_StudentExplorePage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items
        .where(
          (item) =>
              item.name.toLowerCase().contains(_query.toLowerCase()) ||
              item.code.toLowerCase().contains(_query.toLowerCase()) ||
              item.category.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const _PageTitle(
          title: 'Temukan Inventaris Kampus',
          subtitle:
              'Pindai QR barang dari Administrator untuk mengajukan pinjaman. '
              'Kuota dan durasi ditetapkan oleh Administrator.',
        ),
        if (widget.error != null)
          _StatusStrip(title: 'Inventaris gagal dimuat', detail: widget.error!),
        TextField(
          onChanged: (val) => setState(() => _query = val),
          decoration: InputDecoration(
            hintText: 'Cari nama, kode, atau kategori barang...',
            prefixIcon: const Icon(Icons.search_rounded, color: _bluePrimary),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _query = ''),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text(
                widget.items.isEmpty
                    ? 'Belum ada inventaris yang tersedia.'
                    : 'Barang yang dicari tidak ditemukan.',
                style: const TextStyle(color: _textMuted),
              ),
            ),
          )
        else
          _inventoryGrid(
            context,
            filtered,
            (item) => _InventoryTile(
              emoji: item.emoji,
              imageUrl: item.imageUrl,
              name: item.name,
              code: item.code,
              availability: '${item.available} dari ${item.total} tersedia',
              category: item.category,
              durationMinutes: item.durationMinutes,
              available: item.available,
              total: item.total,
              actionLabel: item.available > 0
                  ? 'Pindai QR Admin'
                  : 'Stok habis',
              onAction: item.available > 0 ? widget.onScanQr : null,
            ),
          ),
      ],
    );
  }
}

// ==========================================
// PINJAMAN PAGE
// ==========================================
class _SchoolEmailRequiredPage extends StatelessWidget {
  const _SchoolEmailRequiredPage({
    required this.loading,
    required this.error,
    required this.onGoToProfile,
  });

  final bool loading;
  final String? error;
  final VoidCallback onGoToProfile;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  loading ? Icons.hourglass_top_rounded : Icons.lock_outline,
                  size: 42,
                  color: _bluePrimary,
                ),
                const SizedBox(height: 14),
                Text(
                  loading
                      ? 'Memeriksa verifikasi email mahasiswa...'
                      : 'Daftar peminjaman belum tersedia',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error ??
                      'Hubungkan dan verifikasi email mahasiswa resmi '
                          '@mhs.unhasy.ac.id di menu Profil untuk melihat pinjaman dan '
                          'mengajukan peminjaman barang.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _textMuted, height: 1.5),
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: onGoToProfile,
                  icon: const Icon(Icons.person_outline_rounded),
                  label: const Text('Buka Profil'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoansPage extends StatefulWidget {
  const _LoansPage({
    required this.administrator,
    required this.account,
    required this.backend,
  });

  final bool administrator;
  final LocalAccount account;
  final AccountBackend backend;

  @override
  State<_LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<_LoansPage> {
  StreamSubscription<List<LoanRecord>>? _subscription;
  StreamSubscription<List<LocalAccount>>? _profileSubscription;
  Timer? _clock;
  List<LoanRecord> _loans = [];
  final Map<String, LocalAccount> _borrowerProfiles = {};
  final Map<String, Uint8List> _borrowerPhotos = {};
  final Map<String, String> _borrowerPhotoPaths = {};
  final Set<String> _loadingBorrowerPhotos = {};
  String? _error;
  final Set<String> _returning = {};
  final Set<String> _approving = {};
  final Set<String> _savingNotes = {};
  final Set<String> _deleting = {};

  @override
  void initState() {
    super.initState();
    _subscription = widget.backend
        .watchLoans(widget.account)
        .listen(
          (loans) {
            if (mounted) {
              setState(() {
                _loans = loans;
                _error = null;
              });
              _loadCurrentBorrowerPhotos();
            }
          },
          onError: (Object error) {
            if (mounted) setState(() => _error = _authError(error));
          },
        );
    if (widget.administrator) {
      _profileSubscription = widget.backend.watchProfiles().listen(
        (profiles) {
          if (!mounted) return;
          setState(() {
            final currentIds = profiles.map((profile) => profile.uid).toSet();
            _borrowerPhotos.removeWhere((uid, _) => !currentIds.contains(uid));
            _borrowerPhotoPaths.removeWhere(
              (uid, _) => !currentIds.contains(uid),
            );
            _borrowerProfiles
              ..clear()
              ..addEntries(
                profiles.map((profile) => MapEntry(profile.uid, profile)),
              );
            for (final profile in profiles) {
              if (_borrowerPhotoPaths[profile.uid] != profile.photoPath) {
                _borrowerPhotos.remove(profile.uid);
                _borrowerPhotoPaths[profile.uid] = profile.photoPath;
              }
              if (profile.photoPath.isEmpty) {
                _borrowerPhotos.remove(profile.uid);
              }
            }
          });
          _loadCurrentBorrowerPhotos();
        },
        onError: (Object error) {
          debugPrint('Profil peminjam gagal dimuat: $error');
        },
      );
    }
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _profileSubscription?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _loadBorrowerPhoto(LocalAccount profile) async {
    _loadingBorrowerPhotos.add(profile.uid);
    try {
      final bytes = await widget.backend.loadProfileImage(profile.photoPath);
      if (mounted &&
          bytes != null &&
          _borrowerProfiles[profile.uid]?.photoPath == profile.photoPath) {
        setState(() => _borrowerPhotos[profile.uid] = bytes);
      }
    } catch (error) {
      debugPrint('Foto peminjam ${profile.uid} gagal dimuat: $error');
    } finally {
      _loadingBorrowerPhotos.remove(profile.uid);
      final currentProfile = _borrowerProfiles[profile.uid];
      if (mounted &&
          currentProfile != null &&
          currentProfile.photoPath.isNotEmpty &&
          currentProfile.photoPath != profile.photoPath) {
        unawaited(_loadBorrowerPhoto(currentProfile));
      }
    }
  }

  void _loadCurrentBorrowerPhotos() {
    if (!widget.administrator) return;
    final borrowerIds = _loans.map((loan) => loan.uid).toSet();
    for (final uid in borrowerIds) {
      final profile = _borrowerProfiles[uid];
      if (profile != null &&
          profile.photoPath.isNotEmpty &&
          !_borrowerPhotos.containsKey(uid) &&
          !_loadingBorrowerPhotos.contains(uid)) {
        unawaited(_loadBorrowerPhoto(profile));
      }
    }
  }

  String _wibDate(DateTime? value) {
    if (value == null) return 'Waktu tidak tersedia';
    final date = value.toUtc().add(const Duration(hours: 7));
    final months = const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}, '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')} WIB';
  }

  String _countdown(DateTime? dueAt) {
    if (dueAt == null) return 'Waktu pengembalian belum ditentukan';
    final remaining = dueAt.toUtc().difference(DateTime.now().toUtc());
    if (remaining.isNegative || remaining.inSeconds == 0) {
      return 'Waktu pinjam telah berakhir';
    }
    final hours = remaining.inHours.toString().padLeft(2, '0');
    final minutes = remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return 'Sisa waktu $hours:$minutes:$seconds';
  }

  Future<void> _returnLoan(LoanRecord loan) async {
    setState(() => _returning.add(loan.id));
    try {
      await widget.backend.markLoanReturned(loan.id);
      if (mounted) {
        _showSnackBar(
          context,
          'Pengembalian ${loan.itemName} berhasil dicatat.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Gagal mencatat pengembalian: ${_authError(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _returning.remove(loan.id));
    }
  }

  Future<void> _deleteLoan(LoanRecord loan) async {
    if (!widget.administrator ||
        (loan.status != 'returned' && loan.status != 'rejected')) {
      return;
    }
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierLabel: 'Konfirmasi hapus riwayat pinjaman',
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .56),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final colors = Theme.of(dialogContext).colorScheme;
        return SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: .7),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .24),
                          blurRadius: 30,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: colors.errorContainer,
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: colors.error,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Hapus riwayat pinjaman?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Riwayat ${loan.itemName} milik ${loan.borrowerName} '
                          'akan dihapus permanen. Stok barang tidak berubah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const ValueKey('loan-delete-cancel'),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('Tidak, batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey('loan-delete-confirm'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.error,
                                  foregroundColor: colors.onError,
                                ),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Ya, hapus'),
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
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curve,
          child: ScaleTransition(
            scale: Tween<double>(begin: .9, end: 1).animate(curve),
            child: child,
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting.add(loan.id));
    try {
      await widget.backend.deleteLoanRecord(loan.id);
      if (mounted) _showSnackBar(context, 'Riwayat peminjaman dihapus.');
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Riwayat gagal dihapus: ${_authError(error)}');
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(loan.id));
    }
  }

  Future<void> _editLoanNote(LoanRecord loan) async {
    final controller = TextEditingController(text: loan.note);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var saving = false;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Catatan peminjaman'),
            content: TextField(
              controller: controller,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              maxLength: 1000,
              decoration: const InputDecoration(
                hintText: 'Tulis instruksi pengembalian untuk mahasiswa...',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() => saving = true);
                        setState(() => _savingNotes.add(loan.id));
                        try {
                          await widget.backend.updateLoanNote(
                            loan.id,
                            controller.text.trim(),
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          if (mounted) {
                            _showSnackBar(
                              context,
                              'Catatan peminjaman berhasil disimpan.',
                            );
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
                          }
                          if (mounted) {
                            _showSnackBar(
                              context,
                              'Catatan gagal disimpan: ${_authError(error)}',
                            );
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _savingNotes.remove(loan.id));
                          }
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan catatan'),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
  }

  Future<void> _approveLoan(LoanRecord loan) async {
    setState(() => _approving.add(loan.id));
    try {
      final token = await widget.backend.approveLoan(loan.id);
      if (mounted) await _showLoanQr(loan, token);
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Persetujuan gagal: ${_authError(error)}');
      }
    } finally {
      if (mounted) setState(() => _approving.remove(loan.id));
    }
  }

  Future<void> _showSavedQr(LoanRecord loan) async {
    try {
      final token = await widget.backend.approveLoan(loan.id);
      if (mounted) await _showLoanQr(loan, token);
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'QR tidak tersedia: ${_authError(error)}');
      }
    }
  }

  Future<void> _showLoanQr(LoanRecord loan, String token) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.qr_code_2_rounded, size: 34),
        title: const Text('Konfirmasi peminjaman'),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${loan.borrowerName} · ${loan.itemName}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
              ),
              const SizedBox(height: 12),
              const Text(
                'QR berlaku 15 menit dan hanya dapat dipakai satu kali. '
                'Minta mahasiswa memindainya dari menu Konfirmasi QR.',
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
        ],
      ),
    );
  }

  Future<void> _rejectLoan(LoanRecord loan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tolak pengajuan?'),
        content: Text(
          'Pengajuan ${loan.itemName} oleh ${loan.borrowerName} akan ditolak dan stok dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.backend.rejectLoan(loan.id);
      if (mounted) _showSnackBar(context, 'Pengajuan peminjaman ditolak.');
    } catch (error) {
      if (mounted) {
        _showSnackBar(context, 'Penolakan gagal: ${_authError(error)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PageTitle(
          title: 'Status Peminjaman',
          subtitle: widget.administrator
              ? 'Pantau peminjam dan catat pengembalian barang FTI.'
              : 'Pantau batas waktu pengembalian barang yang Anda pinjam.',
        ),
        if (_error != null)
          _StatusStrip(title: 'Peminjaman gagal dimuat', detail: _error!),
        if (_loans.isEmpty && _error == null)
          const _StatusStrip(
            title: 'Belum ada peminjaman',
            detail: 'Transaksi peminjaman akan muncul di halaman ini.',
          ),
        for (final loan in _loans)
          _LoanRecordCard(
            loan: loan,
            administrator: widget.administrator,
            countdown: _countdown(loan.dueAt),
            dueDate: _wibDate(loan.dueAt),
            isReturning: _returning.contains(loan.id),
            isApproving: _approving.contains(loan.id),
            isSavingNote: _savingNotes.contains(loan.id),
            isDeleting: _deleting.contains(loan.id),
            borrowerProfile: widget.administrator
                ? _borrowerProfiles[loan.uid]
                : null,
            borrowerPhoto: _borrowerPhotos[loan.uid],
            onEditNote: widget.administrator ? () => _editLoanNote(loan) : null,
            onApprove: widget.administrator && loan.status == 'pending'
                ? () => _approveLoan(loan)
                : null,
            onShowQr: widget.administrator && loan.status == 'approved'
                ? () => _showSavedQr(loan)
                : null,
            onReject:
                widget.administrator &&
                    (loan.status == 'pending' || loan.status == 'approved')
                ? () => _rejectLoan(loan)
                : null,
            onReturn: loan.status == 'active' && widget.administrator
                ? () => _returnLoan(loan)
                : null,
            onDelete:
                widget.administrator &&
                    (loan.status == 'returned' || loan.status == 'rejected')
                ? () => _deleteLoan(loan)
                : null,
          ),
      ],
    );
  }
}

class _StudentQrConfirmPage extends StatefulWidget {
  const _StudentQrConfirmPage({
    required this.backend,
    required this.account,
    required this.items,
  });

  final AccountBackend backend;
  final LocalAccount account;
  final List<InventoryRecord> items;

  @override
  State<_StudentQrConfirmPage> createState() => _StudentQrConfirmPageState();
}

class _StudentQrConfirmPageState extends State<_StudentQrConfirmPage> {
  bool _scanning = false;

  Future<void> _scanQr() async {
    final token = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pindai QR administrator'),
        content: SizedBox(
          width: 360,
          height: 400,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: MobileScanner(
              onDetect: (capture) {
                final raw = capture.barcodes
                    .map((barcode) => barcode.rawValue)
                    .whereType<String>()
                    .firstOrNull;
                if (raw != null && dialogContext.mounted) {
                  Navigator.pop(dialogContext, raw);
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (token == null || !mounted) return;
    setState(() => _scanning = true);
    try {
      final segments = token.split(':');
      if (segments.length == 5 &&
          segments[0] == 'sipinjam' &&
          segments[1] == 'v1' &&
          segments[2] == 'item') {
        final item = widget.items
            .where((candidate) => candidate.id == segments[3])
            .firstOrNull;
        if (item == null) {
          throw StateError(
            'Barang QR tidak ditemukan atau sudah tidak aktif. Muat ulang daftar barang.',
          );
        }
        await widget.backend.requestLoan(item, segments[4]);
        if (mounted) {
          _showSnackBar(
            context,
            'Pengajuan "${item.name}" terkirim. Tunggu persetujuan Administrator.',
          );
        }
      } else {
        await widget.backend.confirmLoanQr(token);
        if (mounted) {
          _showSnackBar(
            context,
            'QR valid. Pinjaman mulai dihitung dan tenggat telah aktif.',
          );
        }
      }
    } catch (error) {
      if (mounted) {
        _showSnackBar(
          context,
          'Konfirmasi peminjaman gagal: ${_authError(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: colors.primaryContainer,
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: colors.primary,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Pinjam dan konfirmasi dengan QR',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pindai QR barang dari Administrator untuk mengajukan pinjaman. '
                    'Setelah disetujui, pindai QR penyerahan dari Administrator '
                    'agar timer pengembalian mulai berjalan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _scanning ? null : _scanQr,
                    icon: _scanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.camera_alt_rounded),
                    label: Text(_scanning ? 'Memproses...' : 'Pindai QR'),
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

class _LoanRecordCard extends StatelessWidget {
  const _LoanRecordCard({
    required this.loan,
    required this.administrator,
    required this.countdown,
    required this.dueDate,
    required this.isReturning,
    required this.isApproving,
    required this.isSavingNote,
    required this.isDeleting,
    required this.borrowerProfile,
    required this.borrowerPhoto,
    required this.onEditNote,
    required this.onApprove,
    required this.onShowQr,
    required this.onReject,
    required this.onReturn,
    required this.onDelete,
  });

  final LoanRecord loan;
  final bool administrator;
  final String countdown;
  final String dueDate;
  final bool isReturning;
  final bool isApproving;
  final bool isSavingNote;
  final bool isDeleting;
  final LocalAccount? borrowerProfile;
  final Uint8List? borrowerPhoto;
  final VoidCallback? onEditNote;
  final VoidCallback? onApprove;
  final VoidCallback? onShowQr;
  final VoidCallback? onReject;
  final VoidCallback? onReturn;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = loan.status == 'active';
    final overdue = active && countdown == 'Waktu pinjam telah berakhir';
    final statusColor = switch (loan.status) {
      'pending' => Colors.orange,
      'approved' => colors.primary,
      'active' => overdue ? Colors.redAccent : _emeraldAccent,
      'rejected' => colors.error,
      'returned' => colors.onSurfaceVariant,
      _ => colors.onSurfaceVariant,
    };
    final statusLabel = switch (loan.status) {
      'pending' => 'Menunggu persetujuan',
      'approved' => 'Menunggu scan QR',
      'active' => overdue ? 'Terlambat' : 'Dipinjam',
      'returned' => 'Dikembalikan',
      'rejected' => 'Ditolak',
      _ => loan.status,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: overdue
              ? Colors.redAccent.withValues(alpha: 0.5)
              : colors.outlineVariant.withValues(alpha: .65),
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: .04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .65),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.inventory_2_outlined, color: colors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.itemName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Kode barang · ${loan.itemCode}',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  statusLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (administrator) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: .5),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: colors.primaryContainer,
                    foregroundImage: borrowerPhoto == null
                        ? null
                        : MemoryImage(borrowerPhoto!),
                    child: borrowerPhoto == null
                        ? Icon(Icons.person_outline, color: colors.primary)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          borrowerProfile?.name.isNotEmpty == true
                              ? borrowerProfile!.name
                              : loan.borrowerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (borrowerProfile?.email.isNotEmpty == true) ...[
                          const SizedBox(height: 2),
                          Text(
                            borrowerProfile!.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          'NIM ${loan.nim} · ${loan.prodi}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (borrowerProfile == null)
                    Tooltip(
                      message: 'Data akun tidak tersedia; informasi pada transaksi tetap ditampilkan.',
                      child: Icon(
                        Icons.info_outline_rounded,
                        color: colors.onSurfaceVariant,
                        size: 18,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 15),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _loanDetailChip(
                context,
                Icons.event_available_outlined,
                loan.startedAt == null
                    ? 'Belum mulai'
                    : 'Mulai · ${_formatLoanDate(loan.startedAt!)}',
              ),
              if (loan.dueAt != null)
                _loanDetailChip(
                  context,
                  Icons.schedule_rounded,
                  'Batas · $dueDate',
                  foreground: overdue ? colors.error : null,
                ),
              if (loan.returnedAt != null)
                _loanDetailChip(
                  context,
                  Icons.assignment_turned_in_outlined,
                  'Dikembalikan · ${_formatLoanDate(loan.returnedAt!)}',
                  foreground: _emeraldAccent,
                ),
            ],
          ),
          if (loan.status == 'pending' || loan.status == 'approved')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                loan.status == 'pending'
                    ? 'Stok sementara diamankan sampai admin meninjau.'
                    : 'Pinjaman mulai dihitung setelah mahasiswa memindai QR.',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ),
          if (active)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                overdue
                    ? '$countdown. Mohon segera kembalikan barang dan hubungi administrator.'
                    : countdown,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          if (loan.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Catatan: ${loan.note}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          if (onApprove != null ||
              onShowQr != null ||
              onReject != null ||
              onEditNote != null ||
              onDelete != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onReject != null)
                    TextButton.icon(
                      onPressed: onReject,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Tolak'),
                    ),
                  if (onApprove != null)
                    FilledButton.icon(
                      onPressed: isApproving ? null : onApprove,
                      icon: isApproving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('Setujui & tampilkan QR'),
                    ),
                  if (onShowQr != null)
                    OutlinedButton.icon(
                      onPressed: onShowQr,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('Tampilkan / perbarui QR'),
                    ),
                  if (onEditNote != null)
                    OutlinedButton.icon(
                      onPressed: isSavingNote ? null : onEditNote,
                      icon: isSavingNote
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Edit catatan'),
                    ),
                  if (onDelete != null)
                    OutlinedButton.icon(
                      key: const ValueKey('loan-delete-action'),
                      onPressed: isDeleting ? null : onDelete,
                      icon: isDeleting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Hapus riwayat'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.error,
                        side: BorderSide(
                          color: colors.error.withValues(alpha: .5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (onReturn != null)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilledButton.icon(
                  onPressed: isReturning ? null : onReturn,
                  icon: isReturning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.assignment_turned_in_outlined),
                  label: const Text('Catat Pengembalian'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _loanDetailChip(
  BuildContext context,
  IconData icon,
  String label, {
  Color? foreground,
}) {
  final colors = Theme.of(context).colorScheme;
  final color = foreground ?? colors.onSurfaceVariant;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: colors.surfaceContainerHighest.withValues(alpha: .6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 11, height: 1.2)),
      ],
    ),
  );
}

String _formatLoanDate(DateTime value) {
  final date = value.toUtc().add(const Duration(hours: 7));
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year} ${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')} WIB';
}

// ==========================================
// DATA MAHASISWA PAGE (ADMIN)
// ==========================================
