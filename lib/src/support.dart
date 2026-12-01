part of '../main.dart';

// ==========================================
// PALET WARNA & TEMA AESTHETIC MODERN
// ==========================================
const _navyDark = Color(0xFF0A192F);
const _navyBg = Color(0xFF0F172A);
const _bluePrimary = Color(0xFF0284C7);
const _blueAccent = Color(0xFF38BDF8);
const _cyanGlow = Color(0xFF0EA5E9);
const _emeraldAccent = Color(0xFF10B981);
const _purpleAccent = Color(0xFF8B5CF6);
const _textMain = Color(0xFF0F172A);
const _textMuted = Color(0xFF64748B);
const _lineBorder = Color(0xFFE2E8F0);

String _loanBorrowerIdentity(LoanRecord loan) {
  if (loan.borrowerRole == 'dosen') {
    final identifiers = [
      if (loan.nidn.isNotEmpty) 'NIDN ${loan.nidn}',
      if (loan.nip.isNotEmpty) 'NIP ${loan.nip}',
    ];
    return ['Dosen', ...identifiers].join(' · ');
  }
  final identifiers = [
    if (loan.nim.isNotEmpty) 'NIM ${loan.nim}',
    if (loan.prodi.isNotEmpty) loan.prodi,
  ];
  return ['Mahasiswa', ...identifiers].join(' · ');
}

final _mixSurface = ContextToken<Color>(
  (context) => Theme.of(context).colorScheme.surface,
);
final _mixOutline = ContextToken<Color>(
  (context) => Theme.of(context).colorScheme.outlineVariant,
);

String _authError(Object error) {
  final rawMsg = error.toString().toLowerCase();
  if (rawMsg.contains('error sending confirmation email')) {
    return 'Supabase Auth gagal mengirim email verifikasi. Aktifkan dan '
        'periksa Custom SMTP serta alamat pengirim di Dashboard Supabase → '
        'Authentication → SMTP Settings. SMTP bawaan Supabase membatasi '
        'penerima; setelah SMTP siap, kirim ulang verifikasi.';
  }
  if (rawMsg.contains('error sending recovery email')) {
    return 'Supabase Auth gagal mengirim email reset. Aktifkan Custom SMTP '
        'dan verifikasi alamat pengirim di Dashboard Supabase → Authentication '
        '→ SMTP Settings, lalu periksa Authentication → Logs. Pastikan URL '
        'aplikasi diizinkan pada Authentication → URL Configuration.';
  }
  if (rawMsg.contains('redirect_uri_not_allowed') ||
      rawMsg.contains('redirect_to_not_allowed') ||
      (rawMsg.contains('redirect') &&
          rawMsg.contains('not allowed') &&
          rawMsg.contains('url'))) {
    return 'URL tujuan reset ditolak Supabase. Tambahkan URL aplikasi yang '
        'digunakan (termasuk skema dan port) ke Authentication → URL '
        'Configuration → Redirect URLs, lalu coba lagi.';
  }
  if (rawMsg.contains('unsupported provider') ||
      rawMsg.contains('provider is not enabled')) {
    return 'Login sosial belum diaktifkan pada Dashboard Supabase. Aktifkan '
        'provider yang dipilih di Authentication → Providers.';
  }
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'Email atau kata sandi tidak sesuai.',
      'email_exists' => 'Email sudah terdaftar.',
      'weak_password' => 'Kata sandi harus lebih kuat.',
      'validation_failed' =>
        rawMsg.contains('provider is not enabled')
            ? 'Provider login sosial belum aktif di Dashboard Supabase.'
            : error.message,
      _ => error.message,
    };
  }
  return error.toString();
}

Future<void> _launchUrlHelper(
  BuildContext context,
  String urlString,
  String label,
) async {
  final url = Uri.parse(urlString);
  try {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        _showSnackBar(context, 'Tidak dapat membuka browser untuk $label.');
      }
    }
  } catch (e) {
    if (context.mounted) {
      _showSnackBar(context, 'Membuka $label: $urlString');
    }
  }
}

Future<void> _showImagePreview(
  BuildContext context, {
  required Uint8List bytes,
  required String title,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Tutup pratinjau $title',
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: .64),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final colors = Theme.of(dialogContext).colorScheme;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 900,
                  maxHeight: 760,
                ),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .7),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .28),
                        blurRadius: 36,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                        child: Row(
                          children: [
                            Icon(Icons.image_outlined, color: colors.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            IconButton.filledTonal(
                              key: const ValueKey(
                                'profile-image-preview-close',
                              ),
                              tooltip: 'Tutup pratinjau',
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                colors.surfaceContainerHighest,
                                colors.surfaceContainerLow,
                                colors.primaryContainer.withValues(alpha: .45),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: InteractiveViewer(
                              minScale: 1,
                              maxScale: 4,
                              child: Image.memory(
                                bytes,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    Center(
                                      child: Text(
                                        'Foto tidak dapat ditampilkan.',
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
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
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: .88, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

Future<void> _showInventoryImagePreview(
  BuildContext context, {
  required String imageUrl,
  required String title,
  required String code,
  required String emoji,
}) {
  final uri = Uri.tryParse(imageUrl.trim());
  final canLoadImage =
      uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  return showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Tutup gambar $title',
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: .68),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final colors = Theme.of(dialogContext).colorScheme;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 920,
                  maxHeight: 780,
                ),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .7),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .3),
                        blurRadius: 38,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    code,
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton.filledTonal(
                              key: const ValueKey(
                                'inventory-image-preview-close',
                              ),
                              tooltip: 'Tutup gambar',
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                colors.surfaceContainerHighest,
                                colors.surfaceContainerLow,
                                colors.primaryContainer.withValues(alpha: .42),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: InteractiveViewer(
                              minScale: 1,
                              maxScale: 4,
                              child: canLoadImage
                                  ? Image.network(
                                      imageUrl,
                                      fit: BoxFit.contain,
                                      cacheWidth: 1400,
                                      cacheHeight: 1200,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              _inventoryPreviewFallback(
                                                colors,
                                                emoji,
                                              ),
                                    )
                                  : _inventoryPreviewFallback(colors, emoji),
                            ),
                          ),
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
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: .86, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

Widget _inventoryPreviewFallback(ColorScheme colors, String emoji) {
  return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 76)),
        const SizedBox(height: 12),
        Text(
          'Gambar tidak dapat dimuat',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

void _showSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: _navyDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
}

Future<void> _updateDisplaySettings(
  BuildContext context, {
  LocalAccount? account,
  AccountBackend? backend,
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
}) async {
  try {
    final settings = _DisplaySettingsScope.of(context);
    await settings.update(
      themeMode: themeMode,
      fontChoice: fontChoice,
      fontScale: fontScale,
      backgroundChoice: backgroundChoice,
      notificationsEnabled: notificationsEnabled,
      clockVisible: clockVisible,
      clockFontChoice: clockFontChoice,
      clockFontScale: clockFontScale,
      clockBackgroundChoice: clockBackgroundChoice,
      persist: persist && (account == null || backend == null),
    );
    if (persist && account != null && backend != null) {
      await backend.saveDisplayPreferences(account.uid, settings.toMap());
    }
  } catch (error) {
    if (context.mounted) {
      _showSnackBar(context, 'Pengaturan belum tersimpan: $error');
    }
  }
}

// ==========================================
// POPUP NOTIFIKASI PORTAL SEVIMA & UNHASY
// ==========================================
void _showSevimaPortalDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0F2B48)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: _blueAccent.withValues(alpha: 0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: _blueAccent.withValues(alpha: 0.25),
                blurRadius: 35,
                spreadRadius: 2,
                offset: const Offset(0, 15),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Badge Notification
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _blueAccent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: _blueAccent.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Icon(
                              Icons.notifications_active_rounded,
                              color: Colors.amber,
                              size: 16,
                            ),
                            Text(
                              'PORTAL AKADEMIK UNHASY & SEVIMA',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _blueAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Pusat Akses Layanan Digital UNHASY',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pilih portal resmi Universitas Hasyim Asy\'ari Tebuireng Jombang yang ingin Anda akses:',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Card 1: Siakad Cloud UNHASY
                      const _PortalActionCard(
                        icon: Icons.school_rounded,
                        accentColor: _blueAccent,
                        title: 'Siakad Cloud UNHASY',
                        badgeText: 'SEVIMA Platform',
                        subtitle: 'Sistem Informasi Akademik Resmi UNHASY',
                        url: 'https://unhasy.siakadcloud.com/gate/login',
                      ),
                      const SizedBox(height: 12),
                      // Card 2: EdLink Pembelajaran Daring
                      const _PortalActionCard(
                        icon: Icons.laptop_chromebook_rounded,
                        accentColor: _emeraldAccent,
                        title: 'EdLink SEVIMA (Kuliah Daring)',
                        badgeText: 'Pembelajaran Online',
                        subtitle: 'Platform Perkuliahan & Elearning Daring',
                        url: 'https://edlink.id/login?r=%2Fclasses&sso_attempt=1',
                      ),
                      const SizedBox(height: 12),
                      // Card 3: Website Resmi FTI UNHASY
                      const _PortalActionCard(
                        icon: Icons.language_rounded,
                        accentColor: _purpleAccent,
                        title: 'Website Resmi FTI UNHASY',
                        badgeText: 'Fakultas Teknologi Informasi',
                        subtitle: 'Berita, Jurusan, Pengumuman & Akademik FTI',
                        url: 'https://fti.unhasy.ac.id/',
                      ),
                      const SizedBox(height: 22),
                      // Button Close / Continue
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _bluePrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Lanjutkan ke Portal SiPinjam FTI ➔',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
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
  );
}

class _PortalActionCard extends StatelessWidget {
  const _PortalActionCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.badgeText,
    required this.subtitle,
    required this.url,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String badgeText;
  final String subtitle;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _launchUrlHelper(context, url, title),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.4),
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
