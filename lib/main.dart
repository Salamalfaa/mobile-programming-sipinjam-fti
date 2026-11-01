import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageByteFormat, ImageFilter;

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'backend/supabase_backend.dart';

const _appVersion = '1.0.0';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupError;
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://dgjvxojxtrmgdziitvae.supabase.co',
  );
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_OnB4GI20L4Qkhy4IYXPpbQ_Yrme7_FE',
  );
  if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
    startupError =
        'Konfigurasi Supabase belum tersedia. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL dan '
        '--dart-define=SUPABASE_PUBLISHABLE_KEY.';
  } else {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabasePublishableKey,
      );
    } on AuthException catch (error) {
      startupError = 'Supabase gagal diinisialisasi: ${error.message}';
    } on FormatException catch (error) {
      startupError = 'Konfigurasi Supabase tidak valid: ${error.message}';
    } on StateError catch (error) {
      startupError = 'Supabase gagal diinisialisasi: ${error.message}';
    }
  }
  runApp(SiPinjamApp(startupError: startupError));
}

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

class SiPinjamApp extends StatefulWidget {
  const SiPinjamApp({super.key, this.startupError, this.portalPage});

  final String? startupError;
  final Widget? portalPage;

  @override
  State<SiPinjamApp> createState() => _SiPinjamAppState();
}

class _SiPinjamAppState extends State<SiPinjamApp> {
  final _displaySettings = _DisplaySettings();

  @override
  void initState() {
    super.initState();
    unawaited(_displaySettings.load());
  }

  @override
  void dispose() {
    _displaySettings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _displaySettings,
      builder: (context, _) {
        final seed = _displaySettings.accentColor;
        final fontFamily = _displaySettings.fontFamily;
        return _DisplaySettingsScope(
          settings: _displaySettings,
          child: MaterialApp(
            title: 'SiPinjamFTI',
            debugShowCheckedModeBanner: false,
            themeMode: _displaySettings.themeMode,
            themeAnimationDuration: const Duration(milliseconds: 360),
            themeAnimationCurve: Curves.easeInOutCubicEmphasized,
            theme: _buildTheme(
              seed: seed,
              brightness: Brightness.light,
              fontFamily: fontFamily,
              backgroundChoice: _displaySettings.backgroundChoice,
            ),
            darkTheme: _buildTheme(
              seed: seed,
              brightness: Brightness.dark,
              fontFamily: fontFamily,
              backgroundChoice: _displaySettings.backgroundChoice,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(_displaySettings.fontScale),
              ),
              child: child!,
            ),
            home: _StartupGate(
              child: widget.startupError == null
                  ? widget.portalPage ?? const PortalPage()
                  : _BackendSetupRequired(message: widget.startupError!),
            ),
          ),
        );
      },
    );
  }
}

class _StartupGate extends StatefulWidget {
  const _StartupGate({required this.child});

  final Widget child;

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Timer _dismissTimer;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();
    _dismissTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  @override
  void dispose() {
    _dismissTimer.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 480),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: .985, end: 1).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
      child: _showSplash
          ? _StartupSplash(
              key: const ValueKey('startup-splash'),
              controller: _animationController,
            )
          : KeyedSubtree(
              key: const ValueKey('startup-app'),
              child: widget.child,
            ),
    );
  }
}

class _StartupSplash extends StatelessWidget {
  const _StartupSplash({required this.controller, super.key});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;
    final progress = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF071426), Color(0xFF0F2743), Color(0xFF0B172A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: size.height * .14,
              left: -size.width * .2,
              child: _SplashGlow(
                size: size.width * .75,
                color: _bluePrimary.withValues(alpha: .19),
              ),
            ),
            Positioned(
              right: -size.width * .22,
              bottom: size.height * .12,
              child: _SplashGlow(
                size: size.width * .8,
                color: _purpleAccent.withValues(alpha: .14),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 28 : 40,
                      vertical: 28,
                    ),
                    child: Column(
                      children: [
                        const Spacer(),
                        AnimatedBuilder(
                          animation: progress,
                          builder: (context, child) => Opacity(
                            opacity: progress.value,
                            child: Transform.translate(
                              offset: Offset(0, 12 * (1 - progress.value)),
                              child: Transform.scale(
                                scale: .88 + .12 * progress.value,
                                child: child,
                              ),
                            ),
                          ),
                          child: Container(
                            width: compact ? 116 : 132,
                            height: compact ? 116 : 132,
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(34),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .75),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _blueAccent.withValues(alpha: .23),
                                  blurRadius: 48,
                                  spreadRadius: 4,
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .22),
                                  blurRadius: 26,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Image.asset(
                                "online-website/Universitas Hasyim Asy'ari.png",
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.account_balance_rounded,
                                  color: _bluePrimary,
                                  size: 56,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        FadeTransition(
                          opacity: progress,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, .12),
                              end: Offset.zero,
                            ).animate(progress),
                            child: Column(
                              children: [
                                Text(
                                  'SiPinjamFTI',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 30 : 34,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -.8,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'PORTAL PEMINJAMAN FASILITAS KAMPUS',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: .68),
                                    fontSize: compact ? 9 : 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 42),
                        SizedBox(
                          width: compact ? 190 : 220,
                          child: AnimatedBuilder(
                            animation: progress,
                            builder: (context, _) => ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: LinearProgressIndicator(
                                value: progress.value,
                                minHeight: 4,
                                backgroundColor: Colors.white.withValues(
                                  alpha: .13,
                                ),
                                valueColor: const AlwaysStoppedAnimation(
                                  _blueAccent,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FadeTransition(
                          opacity: progress,
                          child: Text(
                            'Menyiapkan ruang peminjaman Anda...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .6),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Spacer(),
                        FadeTransition(
                          opacity: progress,
                          child: Column(
                            children: [
                              Text(
                                'VERSI $_appVersion',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .52),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: .56),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  children: const [
                                    TextSpan(text: 'powered by '),
                                    TextSpan(
                                      text: 'mjamilsalama',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashGlow extends StatelessWidget {
  const _SplashGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: color, blurRadius: size * .55, spreadRadius: 8),
          ],
        ),
      ),
    );
  }
}

ThemeData _buildTheme({
  required Color seed,
  required Brightness brightness,
  required String? fontFamily,
  required String backgroundChoice,
}) {
  final dark = brightness == Brightness.dark;
  final background = switch ((dark, backgroundChoice)) {
    (true, 'Lavender') => const Color(0xFF171126),
    (true, 'Forest') => const Color(0xFF0B1A16),
    (true, _) => const Color(0xFF0B1220),
    (false, 'Lavender') => const Color(0xFFF5F3FF),
    (false, 'Forest') => const Color(0xFFF0FDF4),
    _ => const Color(0xFFF1F5F9),
  };
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: dark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
    ),
    scaffoldBackgroundColor: background,
    fontFamily: fontFamily == null
        ? null
        : GoogleFonts.getFont(fontFamily).fontFamily,
    visualDensity: VisualDensity.standard,
    dividerColor: dark ? const Color(0xFF273449) : _lineBorder,
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF111827) : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: dark ? const Color(0xFF273449) : _lineBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1F2937) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF374151) : _lineBorder,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF374151) : _lineBorder,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: seed, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF1F2937) : _navyDark,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

class _DisplaySettings extends ChangeNotifier {
  static const fontChoices = [
    'System',
    'Roboto',
    'Lato',
    'Open Sans',
    'Montserrat',
    'Poppins',
    'Merriweather',
    'Source Code Pro',
  ];

  ThemeMode themeMode = ThemeMode.light;
  String fontChoice = 'System';
  double fontScale = 1;
  String backgroundChoice = 'Ocean';
  bool notificationsEnabled = true;
  bool clockVisible = true;
  String clockFontChoice = 'System';
  double clockFontScale = 1;
  String clockBackgroundChoice = 'Surface';
  String? loadError;
  bool _loaded = false;

  String? get fontFamily => fontChoice == 'System' ? null : fontChoice;

  Color get accentColor => switch (backgroundChoice) {
    'Lavender' => const Color(0xFF7C3AED),
    'Forest' => const Color(0xFF059669),
    _ => _bluePrimary,
  };

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final mode = preferences.getString('display.theme');
      final font = preferences.getString('display.font');
      final scale = preferences.getDouble('display.fontScale');
      final background = preferences.getString('display.background');
      themeMode = mode == 'dark' ? ThemeMode.dark : ThemeMode.light;
      fontChoice = fontChoices.contains(font) ? font! : 'System';
      fontScale = scale != null && scale >= .85 && scale <= 1.25 ? scale : 1;
      backgroundChoice =
          const ['Ocean', 'Lavender', 'Forest'].contains(background)
          ? background!
          : 'Ocean';
      notificationsEnabled =
          preferences.getBool('display.notificationsEnabled') ?? true;
      clockVisible = preferences.getBool('display.clockVisible') ?? true;
      final clockFont = preferences.getString('display.clockFont');
      clockFontChoice = fontChoices.contains(clockFont) ? clockFont! : 'System';
      final clockScale = preferences.getDouble('display.clockFontScale');
      clockFontScale =
          clockScale != null && clockScale >= .8 && clockScale <= 1.6
          ? clockScale
          : 1;
      final clockBackground = preferences.getString('display.clockBackground');
      clockBackgroundChoice =
          const [
            'Surface',
            'Ocean',
            'Lavender',
            'Forest',
          ].contains(clockBackground)
          ? clockBackground!
          : 'Surface';
    } catch (error) {
      loadError = 'Pengaturan tampilan gagal dimuat: $error';
    }
    notifyListeners();
  }

  Future<void> update({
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
    if (themeMode != null) this.themeMode = themeMode;
    if (fontChoice != null) this.fontChoice = fontChoice;
    if (fontScale != null) this.fontScale = fontScale;
    if (backgroundChoice != null) this.backgroundChoice = backgroundChoice;
    if (notificationsEnabled != null) {
      this.notificationsEnabled = notificationsEnabled;
    }
    if (clockVisible != null) this.clockVisible = clockVisible;
    if (clockFontChoice != null) this.clockFontChoice = clockFontChoice;
    if (clockFontScale != null) this.clockFontScale = clockFontScale;
    if (clockBackgroundChoice != null) {
      this.clockBackgroundChoice = clockBackgroundChoice;
    }
    notifyListeners();
    if (!persist) return;

    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'display.theme',
      this.themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    await preferences.setString('display.font', this.fontChoice);
    await preferences.setDouble('display.fontScale', this.fontScale);
    await preferences.setString('display.background', this.backgroundChoice);
    await preferences.setBool(
      'display.notificationsEnabled',
      this.notificationsEnabled,
    );
    await preferences.setBool('display.clockVisible', this.clockVisible);
    await preferences.setString('display.clockFont', this.clockFontChoice);
    await preferences.setDouble('display.clockFontScale', this.clockFontScale);
    await preferences.setString(
      'display.clockBackground',
      this.clockBackgroundChoice,
    );
  }

  void applyMap(Map<String, dynamic>? values) {
    if (values == null) return;
    final mode = values['theme'];
    themeMode = mode == 'dark' ? ThemeMode.dark : ThemeMode.light;
    final font = values['font'];
    fontChoice = fontChoices.contains(font) ? font as String : 'System';
    final scale = (values['fontScale'] as num?)?.toDouble();
    fontScale = scale != null && scale >= .85 && scale <= 1.25 ? scale : 1;
    final background = values['background'];
    backgroundChoice =
        const ['Ocean', 'Lavender', 'Forest'].contains(background)
        ? background as String
        : 'Ocean';
    notificationsEnabled = values['notificationsEnabled'] as bool? ?? true;
    clockVisible = values['clockVisible'] as bool? ?? true;
    final clockFont = values['clockFont'];
    clockFontChoice = fontChoices.contains(clockFont)
        ? clockFont as String
        : 'System';
    final clockScale = (values['clockFontScale'] as num?)?.toDouble();
    clockFontScale = clockScale != null && clockScale >= .8 && clockScale <= 1.6
        ? clockScale
        : 1;
    final clockBackground = values['clockBackground'];
    clockBackgroundChoice =
        const [
          'Surface',
          'Ocean',
          'Lavender',
          'Forest',
        ].contains(clockBackground)
        ? clockBackground as String
        : 'Surface';
    notifyListeners();
  }

  Map<String, dynamic> toMap() => {
    'theme': themeMode == ThemeMode.dark ? 'dark' : 'light',
    'font': fontChoice,
    'fontScale': fontScale,
    'background': backgroundChoice,
    'notificationsEnabled': notificationsEnabled,
    'clockVisible': clockVisible,
    'clockFont': clockFontChoice,
    'clockFontScale': clockFontScale,
    'clockBackground': clockBackgroundChoice,
  };

  Future<void> loadForAccount(
    AccountBackend backend,
    LocalAccount account,
  ) async {
    try {
      final profile = await backend.loadProfile(account.uid);
      final raw = profile['display_preferences'];
      applyMap(raw is Map<String, dynamic> ? raw : const {});
    } catch (error) {
      loadError = 'Preferensi akun gagal dimuat: $error';
      notifyListeners();
    }
  }
}

class _DisplaySettingsScope extends InheritedWidget {
  const _DisplaySettingsScope({required this.settings, required super.child});

  final _DisplaySettings settings;

  static _DisplaySettings of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_DisplaySettingsScope>()!
      .settings;

  @override
  bool updateShouldNotify(_DisplaySettingsScope oldWidget) =>
      settings != oldWidget.settings;
}

class _BackendSetupRequired extends StatelessWidget {
  const _BackendSetupRequired({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navyBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: _bluePrimary,
                      size: 34,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Backend belum siap',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(message),
                    const SizedBox(height: 14),
                    const Text(
                      'Atur SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY untuk project Supabase, '
                      'lalu jalankan kembali aplikasi. Akun demo lokal tidak digunakan.',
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

// ==========================================
// ACCOUNT ENTRY
// ==========================================
// ==========================================
// PORTAL PAGE (STATEFUL ENTRY)
// ==========================================
class PortalPage extends StatefulWidget {
  const PortalPage({super.key, this.backend});

  final AccountBackend? backend;

  @override
  State<PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<PortalPage> {
  late final AccountBackend _backend =
      widget.backend ?? SupabaseAccountBackend();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  late Future<void> _accountsFuture;
  int _accountLoadGeneration = 0;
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
    final recoveryRestored = await _backend.restorePendingPasswordRecovery();
    if (recoveryRestored && mounted) {
      setState(() => _passwordRecovery = true);
    }
    await _loadAccounts();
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
          _role = 'mhs';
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

  Future<void> _continueWithGoogle() async {
    await _continueWithSocialProvider('Google', _backend.signInWithGoogle);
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
        '${account.role == 'admin' ? 'Administrator' : 'Mahasiswa'}.',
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
          onGoogle: _continueWithGoogle,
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
                    'Masukkan email akun Administrator atau Mahasiswa. Jika '
                    'email terdaftar, Supabase akan mengirim tautan aman untuk '
                    'membuat kata sandi baru.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 13,
                      height: 1.55,
                    ),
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
class _LandingPage extends StatefulWidget {
  const _LandingPage({
    required this.emailController,
    required this.passwordController,
    required this.nameController,
    required this.role,
    required this.registering,
    required this.busy,
    required this.onRoleChanged,
    required this.onRegisterChanged,
    required this.onSubmit,
    required this.onGithub,
    required this.onGoogle,
    required this.onPasswordReset,
    required this.authCardKey,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController nameController;
  final String role;
  final bool registering;
  final bool busy;
  final ValueChanged<String> onRoleChanged;
  final ValueChanged<bool> onRegisterChanged;
  final VoidCallback onSubmit;
  final VoidCallback onGithub;
  final VoidCallback onGoogle;
  final VoidCallback onPasswordReset;
  final GlobalKey authCardKey;

  @override
  State<_LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<_LandingPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _bgAnimController;

  @override
  void initState() {
    super.initState();
    _bgAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
  }

  @override
  void dispose() {
    _bgAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navyBg,
      body: Stack(
        children: [
          // Background Aesthetic Glowing Mesh Particles
          AnimatedBuilder(
            animation: _bgAnimController,
            builder: (context, child) {
              final val = _bgAnimController.value;
              return CustomPaint(
                size: Size.infinite,
                painter: _HeroMeshPainter(progress: val),
              );
            },
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 960;
                final compact = constraints.maxWidth <= 600;
                final authCard = _AuthCard(
                  key: widget.authCardKey,
                  emailController: widget.emailController,
                  passwordController: widget.passwordController,
                  nameController: widget.nameController,
                  role: widget.role,
                  registering: widget.registering,
                  busy: widget.busy,
                  onRoleChanged: widget.onRoleChanged,
                  onRegisterChanged: widget.onRegisterChanged,
                  onSubmit: widget.onSubmit,
                  onGithub: widget.onGithub,
                  onGoogle: widget.onGoogle,
                  onPasswordReset: widget.onPasswordReset,
                );
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: wide ? 32 : (compact ? 16 : 24),
                          vertical: compact ? 12 : 20,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _entrance(
                              start: 0,
                              end: .42,
                              child: _LandingHeader(
                                onSignIn: () {
                                  final target =
                                      widget.authCardKey.currentContext;
                                  if (target != null) {
                                    Scrollable.ensureVisible(
                                      target,
                                      duration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      alignment: .8,
                                    );
                                  }
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (wide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: _entrance(
                                      start: .2,
                                      end: .72,
                                      child: const _HeroContent(),
                                    ),
                                  ),
                                  const SizedBox(width: 48),
                                  SizedBox(
                                    width: 440,
                                    child: _entrance(
                                      start: .38,
                                      end: .9,
                                      child: authCard,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Column(
                                children: [
                                  _entrance(
                                    start: .2,
                                    end: .72,
                                    child: const _HeroContent(),
                                  ),
                                  const SizedBox(height: 28),
                                  _entrance(
                                    start: .38,
                                    end: .9,
                                    child: authCard,
                                  ),
                                ],
                              ),
                            const SizedBox(height: 24),
                            _entrance(
                              start: .58,
                              end: 1,
                              child: const _FtiWebsiteBanner(),
                            ),
                            const SizedBox(height: 32),
                            _entrance(
                              start: .72,
                              end: 1,
                              child: const _LandingFooter(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _entrance({
    required double start,
    required double end,
    required Widget child,
  }) {
    final animation = CurvedAnimation(
      parent: _bgAnimController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }
}

// Background Mesh Animation Painter
class _HeroMeshPainter extends CustomPainter {
  _HeroMeshPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = _bluePrimary.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 90);

    final paint2 = Paint()
      ..color = _cyanGlow.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 110);

    final paint3 = Paint()
      ..color = _purpleAccent.withValues(alpha: 0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 100);

    final dx1 = size.width * (0.2 + 0.15 * math.sin(progress * math.pi * 2));
    final dy1 = size.height * (0.2 + 0.1 * math.cos(progress * math.pi * 2));

    final dx2 = size.width * (0.8 - 0.2 * math.cos(progress * math.pi * 2));
    final dy2 = size.height * (0.6 + 0.15 * math.sin(progress * math.pi * 2));

    final dx3 = size.width * (0.5 + 0.1 * math.sin(progress * math.pi * 2));
    final dy3 = size.height * (0.85 - 0.1 * math.cos(progress * math.pi * 2));

    canvas.drawCircle(Offset(dx1, dy1), size.width * 0.3, paint1);
    canvas.drawCircle(Offset(dx2, dy2), size.width * 0.35, paint2);
    canvas.drawCircle(Offset(dx3, dy3), size.width * 0.25, paint3);
  }

  @override
  bool shouldRepaint(covariant _HeroMeshPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// ==========================================
// BANNER UTAMA DENGAN AKSES LAYANAN SEVIMA & FTI
// ==========================================
class _FtiWebsiteBanner extends StatelessWidget {
  const _FtiWebsiteBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F2B48), Color(0xFF1E426D), Color(0xFF0F3B5F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _blueAccent.withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _blueAccent.withValues(alpha: 0.15),
            blurRadius: 25,
            spreadRadius: 2,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final content = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.start,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _emeraldAccent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: _emeraldAccent.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PulsingDot(),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'PORTAL AKADEMIK RESMI',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Color(0xFF6EE7B7),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'UNHASY Tebuireng Jombang',
                          style: TextStyle(
                            color: _blueAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Akses Layanan Siakad Cloud, EdLink Daring & FTI UNHASY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Akses portal SEVIMA Platforms untuk KRS/KHS Nilai, '
                      'EdLink untuk perkuliahan daring, maupun ujian UTS dan '
                      'UAS, dan Website Resmi Fakultas Teknologi Informasi '
                      'UNHASY Tebuireng Jombang.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Quick Action Shortcuts Inside Banner
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _QuickBannerChip(
                          icon: Icons.school_rounded,
                          label: 'Siakad Cloud',
                          color: _blueAccent,
                          onTap: () => _launchUrlHelper(
                            context,
                            'https://unhasy.siakadcloud.com/gate/login',
                            'Siakad Cloud UNHASY',
                          ),
                        ),
                        _QuickBannerChip(
                          icon: Icons.laptop_chromebook_rounded,
                          label: 'EdLink SEVIMA',
                          color: _emeraldAccent,
                          onTap: () => _launchUrlHelper(
                            context,
                            'https://edlink.id/login?r=%2Fclasses&sso_attempt=1',
                            'EdLink SEVIMA',
                          ),
                        ),
                        _QuickBannerChip(
                          icon: Icons.language_rounded,
                          label: 'Website FTI',
                          color: _purpleAccent,
                          onTap: () => _launchUrlHelper(
                            context,
                            'https://fti.unhasy.ac.id/',
                            'Website FTI UNHASY',
                          ),
                        ),
                      ],
                    ),
                  ],
                );

                return content;
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickBannerChip extends StatelessWidget {
  const _QuickBannerChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.open_in_new, color: color, size: 10),
          ],
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: const BoxDecoration(
        color: _emeraldAccent,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: _emeraldAccent, blurRadius: 6, spreadRadius: 2),
        ],
      ),
    );
  }
}

// ==========================================
// LANDING HEADER
// ==========================================
class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width <= 640;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (compact) Expanded(child: _Brand(compact: true)) else _Brand(),
          if (!compact)
            Row(
              children: [
                ElevatedButton(
                  onPressed: onSignIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bluePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Portal Pengguna ↗'),
                ),
              ],
            )
          else
            Row(
              children: [
                IconButton.filled(
                  tooltip: 'Masuk ke portal',
                  onPressed: onSignIn,
                  icon: const Icon(Icons.login),
                  style: IconButton.styleFrom(backgroundColor: _bluePrimary),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class GitHubLogoIcon extends StatelessWidget {
  const GitHubLogoIcon({
    super.key,
    this.size = 20,
    this.color = const Color(0xFF24292F),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GitHubLogoPainter(color: color)),
    );
  }
}

class _GitHubLogoPainter extends CustomPainter {
  const _GitHubLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final scale = size.width / 24.0;
    canvas.scale(scale, scale);

    final path = Path()
      ..moveTo(12, 0)
      ..cubicTo(5.37, 0, 0, 5.37, 0, 12)
      ..cubicTo(0, 17.31, 3.435, 21.795, 8.205, 23.385)
      ..cubicTo(8.805, 23.49, 9.03, 23.13, 9.03, 22.815)
      ..cubicTo(9.03, 22.53, 9.015, 21.585, 9.015, 20.58)
      ..cubicTo(6, 21.135, 5.22, 19.845, 4.98, 19.17)
      ..cubicTo(4.845, 18.825, 4.26, 17.76, 3.75, 17.475)
      ..cubicTo(3.33, 17.25, 2.73, 16.695, 3.735, 16.68)
      ..cubicTo(4.68, 16.665, 5.355, 17.55, 5.58, 17.91)
      ..cubicTo(6.66, 19.725, 8.385, 19.215, 9.075, 18.9)
      ..cubicTo(9.18, 18.12, 9.495, 17.595, 9.84, 17.295)
      ..cubicTo(7.17, 16.995, 4.38, 15.96, 4.38, 11.37)
      ..cubicTo(4.38, 10.065, 4.845, 8.985, 5.61, 8.145)
      ..cubicTo(5.49, 7.845, 5.07, 6.615, 5.73, 4.965)
      ..cubicTo(5.73, 4.965, 6.735, 4.65, 9.03, 6.195)
      ..cubicTo(9.99, 5.925, 11.01, 5.79, 12.03, 5.79)
      ..cubicTo(13.05, 5.79, 14.07, 5.925, 15.03, 6.195)
      ..cubicTo(17.325, 4.635, 18.33, 4.965, 18.33, 4.965)
      ..cubicTo(18.99, 6.615, 18.57, 7.845, 18.45, 8.145)
      ..cubicTo(19.215, 8.985, 19.68, 10.05, 19.68, 11.37)
      ..cubicTo(19.68, 15.975, 16.875, 16.995, 14.205, 17.295)
      ..cubicTo(14.64, 17.67, 15.015, 18.39, 15.015, 19.515)
      ..cubicTo(15.015, 21.12, 15, 22.41, 15, 22.815)
      ..cubicTo(15, 23.13, 15.225, 23.505, 15.825, 23.385)
      ..cubicTo(20.565, 21.795, 24, 17.31, 24, 12)
      ..cubicTo(24, 5.37, 18.63, 0, 12, 0)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GitHubLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SiPinjamLogo extends StatelessWidget {
  const _SiPinjamLogo({this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: _blueAccent.withValues(alpha: 0.3),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.11),
          ),
        ],
      ),
      child: Image.asset(
        "online-website/Universitas Hasyim Asy'ari.png",
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.account_balance, color: _bluePrimary),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SiPinjamLogo(size: compact ? 42 : 52),
        SizedBox(width: compact ? 10 : 14),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SiPinjam FTI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 16 : 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                'UNIVERSITAS HASYIM ASY’ARI',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: compact ? 9 : 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroContent extends StatelessWidget {
  const _HeroContent();

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 14,
              vertical: compact ? 7 : 8,
            ),
            decoration: BoxDecoration(
              color: _blueAccent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: _blueAccent.withValues(alpha: 0.4)),
            ),
            child: const Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Icon(Icons.stars_rounded, color: _blueAccent, size: 16),
                Text(
                  'LAYANAN DIGITAL PERLENGKAPAN KAMPUS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _blueAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 16 : 20),
          Text.rich(
            TextSpan(
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 31 : 42,
                height: 1.1,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.5,
              ),
              children: [
                TextSpan(text: 'Pinjam Fasilitas FTI, '),
                TextSpan(
                  text: 'Praktis & Terdata.',
                  style: TextStyle(
                    color: _blueAccent,
                    shadows: [Shadow(color: _blueAccent, blurRadius: 20)],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          Text(
            'Portal peminjaman fasilitas dan barang inventaris resmi Fakultas Teknologi Informasi UNHASY Tebuireng Jombang. Mahasiswa & Admin dapat mengelola peminjaman dalam satu tempat.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: compact ? 14 : 15,
              height: 1.6,
            ),
          ),
          SizedBox(height: compact ? 20 : 28),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _FeatureCard(
                icon: Icons.inventory_2_rounded,
                title: 'Inventaris Terdata',
                description:
                    'Cek daftar barang & ketersediaan secara langsung.',
                width: _featureCardWidth(context, compact),
              ),
              _FeatureCard(
                icon: Icons.electric_bolt_rounded,
                title: 'Akses Lengkap',
                description:
                    'Mahasiswa dapat mengakses fitur kelola inventaris.',
                width: _featureCardWidth(context, compact),
              ),
              _FeatureCard(
                icon: Icons.verified_rounded,
                title: 'Resmi FTI UNHASY',
                description: 'Terhubung dengan ekosistem kampus Tebuireng.',
                width: _featureCardWidth(context, compact),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.width,
  });

  final IconData icon;
  final String title;
  final String description;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _blueAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: _blueAccent, size: 20),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

double _featureCardWidth(BuildContext context, bool compact) {
  if (!compact) return 200;
  return ((MediaQuery.sizeOf(context).width - 64) / 2)
      .clamp(124, 200)
      .toDouble();
}

// ==========================================
// KARTU AUTHENTIKASI (MASUK / DAFTAR)
// ==========================================
class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.emailController,
    required this.passwordController,
    required this.nameController,
    required this.role,
    required this.registering,
    required this.busy,
    required this.onRoleChanged,
    required this.onRegisterChanged,
    required this.onSubmit,
    required this.onGithub,
    required this.onGoogle,
    required this.onPasswordReset,
    super.key,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController nameController;
  final String role;
  final bool registering;
  final bool busy;
  final ValueChanged<String> onRoleChanged;
  final ValueChanged<bool> onRegisterChanged;
  final VoidCallback onSubmit;
  final VoidCallback onGithub;
  final VoidCallback onGoogle;
  final VoidCallback onPasswordReset;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width <= 600;
    return Container(
      padding: EdgeInsets.all(compact ? 18 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE8EEF5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 34,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Column(
              key: ValueKey(registering),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  registering ? 'Pendaftaran Mahasiswa' : 'Selamat Datang',
                  style: const TextStyle(
                    color: _navyDark,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  registering
                      ? 'Buat akun mahasiswa untuk mengakses seluruh portal.'
                      : 'Masuk ke SiPinjam FTI UNHASY Tebuireng Jombang.',
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _AuthTab(
                  title: 'Masuk',
                  selected: !registering,
                  onTap: () => onRegisterChanged(false),
                ),
                _AuthTab(
                  title: 'Daftar Mahasiswa',
                  selected: registering,
                  onTap: () => onRegisterChanged(true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              reverseDuration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  sizeFactor: animation,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              ),
              child: registering
                  ? Column(
                      key: const ValueKey('register-fields'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _FieldLabel('Nama Lengkap (sesuai KTM)'),
                        TextField(
                          controller: nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Masukkan nama Anda',
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    )
                  : Column(
                      key: const ValueKey('login-roles'),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _RoleButton(
                                label: 'Administrator',
                                detail: 'Akses administrator',
                                icon: Icons.shield_rounded,
                                selected: role == 'admin',
                                onTap: () => onRoleChanged('admin'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _RoleButton(
                                label: 'Mahasiswa',
                                detail: 'Akses mahasiswa',
                                icon: Icons.school_rounded,
                                selected: role == 'mhs',
                                onTap: () => onRoleChanged('mhs'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),
          ),
          const _FieldLabel('Email Akun'),
          TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'nama@email.com'),
          ),
          const SizedBox(height: 14),
          const _FieldLabel('Kata Sandi'),
          TextField(
            controller: passwordController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: registering
                  ? 'Minimal 6 karakter'
                  : 'Masukkan kata sandi',
            ),
            onSubmitted: (_) => onSubmit(),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            key: const ValueKey('auth-submit'),
            onPressed: busy ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: _bluePrimary,
              foregroundColor: Colors.white,
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(registering ? 'Buat Akun Mahasiswa' : 'Masuk Portal'),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  sizeFactor: animation,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              ),
              child: !registering && role == 'mhs'
                  ? Column(
                      key: const ValueKey('social-sign-in'),
                      children: [
                        const _DividerLabel(),
                        OutlinedButton(
                          key: const ValueKey('sign-in-google'),
                          onPressed: busy ? null : onGoogle,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            foregroundColor: _navyDark,
                            side: const BorderSide(color: _lineBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'G',
                                key: ValueKey('google-logo'),
                                style: TextStyle(
                                  color: Color(0xFF4285F4),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Lanjutkan dengan Google',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const ValueKey('sign-in-github'),
                          onPressed: busy ? null : onGithub,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            foregroundColor: _navyDark,
                            side: const BorderSide(color: _lineBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GitHubLogoIcon(
                                key: ValueKey('github-logo'),
                                size: 20,
                                color: Color(0xFF24292F),
                              ),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Lanjutkan dengan GitHub',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('no-social-sign-in'),
                      width: double.infinity,
                    ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: !registering
                ? Align(
                    key: const ValueKey('password-reset-link'),
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : onPasswordReset,
                      child: const Text('Lupa kata sandi?'),
                    ),
                  )
                : const SizedBox(
                    key: ValueKey('no-password-reset-link'),
                    width: double.infinity,
                  ),
          ),
          if (!registering) const SizedBox(height: 6),
          Text(
            registering
                ? 'Pendaftaran membuat akun Mahasiswa. Akun Administrator hanya dibuat oleh administrator yang berwenang.'
                : 'Gunakan akun kampus yang telah terdaftar. Tidak ada akun demo pada sistem ini.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthTab extends StatelessWidget {
  const _AuthTab({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOutCubic,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _navyDark.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  title,
                  style: TextStyle(
                    color: selected ? _bluePrimary : _textMuted,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({
    required this.label,
    required this.detail,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String detail;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? _bluePrimary.withValues(alpha: 0.08) : Colors.white,
          border: Border.all(
            color: selected ? _bluePrimary : _lineBorder,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: selected ? _bluePrimary : _textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? _bluePrimary : _textMain,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _textMuted, fontSize: 9),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      label,
      style: const TextStyle(
        color: _textMain,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
  );
}

class _DividerLabel extends StatelessWidget {
  const _DividerLabel();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: _lineBorder)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'atau masuk via',
              style: TextStyle(color: _textMuted, fontSize: 11),
            ),
          ),
          Expanded(child: Divider(color: _lineBorder)),
        ],
      ),
    );
  }
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            '© ${DateTime.now().year} SiPinjam FTI UNHASY · Universitas Hasyim Asy\'ari Tebuireng Jombang',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// PORTAL DASHBOARD (SETELAH MASUK)
// ==========================================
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
              onSelected: (index) => setState(() => _selectedIndex = index),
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
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 360),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    final eased = CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeOutCubic,
                                      reverseCurve: Curves.easeInCubic,
                                    );
                                    return FadeTransition(
                                      opacity: eased,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, .018),
                                          end: Offset.zero,
                                        ).animate(eased),
                                        child: ScaleTransition(
                                          scale: Tween<double>(
                                            begin: .99,
                                            end: 1,
                                          ).animate(eased),
                                          child: child,
                                        ),
                                      ),
                                    );
                                  },
                                  child: KeyedSubtree(
                                    key: ValueKey('page-$_selectedIndex'),
                                    child: _buildPage(context),
                                  ),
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
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
    );
  }

  Widget _buildPage(BuildContext context) {
    switch (_destinations[_selectedIndex].id) {
      case 'home':
        return _DashboardHome(
          account: widget.account,
          administrator: _administrator,
          backend: widget.backend,
          items: _itemsList,
          onNavigate: (destination) {
            final index = _destinations.indexWhere(
              (entry) => entry.id == destination,
            );
            if (index >= 0) setState(() => _selectedIndex = index);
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
              if (index >= 0) setState(() => _selectedIndex = index);
            },
          );
        }
        return _StudentExplorePage(
          items: _itemsList,
          error: _inventoryError,
          onScanQr: () => setState(
            () => _selectedIndex = _destinations.indexWhere(
              (entry) => entry.id == 'confirm',
            ),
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
              if (index >= 0) setState(() => _selectedIndex = index);
            },
          );
        }
        return _LoansPage(
          administrator: _administrator,
          account: widget.account,
          backend: widget.backend,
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
              if (index >= 0) setState(() => _selectedIndex = index);
            },
          );
        }
        return _StudentQrConfirmPage(
          backend: widget.backend,
          account: widget.account,
          items: _itemsList,
        );
      case 'students':
        return _AccountsPage(backend: widget.backend);
      case 'profile':
        return _ProfilePage(
          account: widget.account,
          backend: widget.backend,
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
      color: selected ? accent.withValues(alpha: .1) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('dashboard-nav-${destination.label}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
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
  });

  final LocalAccount account;
  final bool administrator;
  final AccountBackend backend;
  final Uint8List? profilePhotoBytes;
  final VoidCallback onLogout;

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
        _NotificationBell(account: account, backend: backend),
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
  const _NotificationBell({required this.account, required this.backend});

  final LocalAccount account;
  final AccountBackend backend;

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
              _knownLoanIds.addAll(loans.map((loan) => loan.id));
              if (isInitialUpdate) {
                _receivedInitialLoans = true;
                _seenDueSoonIds.addAll(
                  _dueSoonFor(loans).map((loan) => loan.id),
                );
                _seenOverdueIds.addAll(
                  _overdueFor(loans).map((loan) => loan.id),
                );
              } else if (widget.account.role == 'admin' &&
                  newTodayLoans.isNotEmpty &&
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

  List<LoanRecord> get _todayLoans {
    return _loans
        .where((loan) => _isToday(loan.createdAt) && loan.status != 'rejected')
        .toList();
  }

  List<LoanRecord> get _notificationLoans {
    if (widget.account.role != 'admin') return _dueSoon;
    final unique = <String, LoanRecord>{
      for (final loan in [..._todayLoans, ..._dueSoon]) loan.id: loan,
    };
    return unique.values.toList();
  }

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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Notifikasi SiPinjam'),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pengingat di aplikasi'),
                subtitle: const Text(
                  'Tampilkan aktivitas pinjaman hari ini dan tenggat 30 menit '
                  'ke depan, serta bunyikan peringatan saat aplikasi terbuka.',
                ),
                value: settings.notificationsEnabled,
                onChanged: (enabled) => _updateDisplaySettings(
                  dialogContext,
                  account: widget.account,
                  backend: widget.backend,
                  notificationsEnabled: enabled,
                ),
              ),
              if (_error != null)
                _StatusStrip(title: 'Notifikasi gagal dimuat', detail: _error!)
              else if (!settings.notificationsEnabled)
                const _StatusStrip(
                  title: 'Pengingat dinonaktifkan',
                  detail: 'Aktifkan toggle untuk menampilkan aktivitas dan tenggat.',
                )
              else if (_notificationLoans.isEmpty)
                const _StatusStrip(
                  title: 'Belum ada aktivitas atau pengingat',
                  detail: 'Peminjaman hari ini dan tenggat mendekat akan muncul di sini.',
                )
              else
                for (final loan in _notificationLoans)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      loan.status == 'active' &&
                              loan.dueAt != null &&
                              !loan.dueAt!.toUtc().isAfter(
                                DateTime.now().toUtc(),
                              )
                          ? Icons.timer_off_outlined
                          : widget.account.role == 'admin'
                          ? Icons.inventory_2_outlined
                          : Icons.timer_outlined,
                      color:
                          loan.status == 'active' &&
                              loan.dueAt != null &&
                              !loan.dueAt!.toUtc().isAfter(
                                DateTime.now().toUtc(),
                              )
                          ? Colors.red
                          : widget.account.role == 'admin'
                          ? _bluePrimary
                          : Colors.orange,
                    ),
                    title: Text(loan.itemName),
                    subtitle: Text(
                      widget.account.role == 'admin'
                          ? '${loan.borrowerName} · NIM ${loan.nim}'
                                '${loan.dueAt == null ? '' : ' · ${loan.dueAt!.toLocal()}'}'
                          : loan.dueAt != null &&
                                !loan.dueAt!.toUtc().isAfter(
                                  DateTime.now().toUtc(),
                                )
                          ? 'Terlambat mengembalikan · ${loan.dueAt!.toLocal()}'
                          : 'Segera kembalikan · ${loan.dueAt!.toLocal()}',
                    ),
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

  @override
  Widget build(BuildContext context) {
    final settings = _DisplaySettingsScope.of(context);
    final alerts = settings.notificationsEnabled
        ? _notificationLoans.length
        : 0;
    return IconButton(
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
                  '$alerts',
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
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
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
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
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
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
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
    required this.onNavigate,
  });

  final LocalAccount account;
  final bool administrator;
  final AccountBackend backend;
  final List<InventoryRecord> items;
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
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    )..forward();
    _loanSubscription = widget.backend
        .watchLoans(widget.account)
        .listen(
          (loans) {
            if (mounted) setState(() => _loans = loans);
          },
          onError: (Object error) {
            if (mounted) {
              _showSnackBar(context, 'Ringkasan pinjaman gagal dimuat: $error');
            }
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
            });
          }
        },
        onError: (Object error) {
          if (mounted) {
            _showSnackBar(context, 'Ringkasan akun gagal dimuat: $error');
          }
        },
      );
    }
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 18 : 26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0F3854)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _blueAccent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _blueAccent.withValues(alpha: 0.4)),
            ),
            child: const Text(
              'SELAMAT DATANG DI SIPINJAM FTI UNHASY',
              style: TextStyle(
                color: _blueAccent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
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
class _AdminInventoryPage extends StatelessWidget {
  const _AdminInventoryPage({
    required this.items,
    required this.error,
    required this.backend,
    required this.onSaveItem,
    required this.onDeleteItem,
    required this.onShowQr,
  });

  final List<InventoryRecord> items;
  final String? error;
  final AccountBackend backend;
  final Future<void> Function(InventoryRecord) onSaveItem;
  final Future<void> Function(InventoryRecord) onDeleteItem;
  final Future<void> Function(InventoryRecord) onShowQr;

  Future<void> _confirmDeactivation(
    BuildContext context,
    InventoryRecord item,
  ) async {
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierLabel: 'Konfirmasi nonaktifkan barang',
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .55),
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
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: colors.error,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Nonaktifkan barang?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '"${item.name}" tidak akan tampil lagi sebagai '
                          'inventaris aktif. Anda yakin ingin melanjutkan?',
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
                                key: const ValueKey('inventory-delete-cancel'),
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Tidak, batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                key: const ValueKey('inventory-delete-confirm'),
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Ya, nonaktifkan'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.error,
                                  foregroundColor: colors.onError,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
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
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: .9, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (confirmed == true) await onDeleteItem(item);
  }

  Future<void> _showItemDialog(
    BuildContext context, {
    InventoryRecord? item,
  }) async {
    final emojiCtrl = TextEditingController(text: item?.emoji ?? '📦');
    final nameCtrl = TextEditingController(text: item?.name ?? '');
    final codeCtrl = TextEditingController(text: item?.code ?? '');
    final categoryCtrl = TextEditingController(text: item?.category ?? '');
    final totalCtrl = TextEditingController(text: '${item?.total ?? 1}');
    final durationCtrl = TextEditingController(
      text: '${item?.durationMinutes ?? 60}',
    );
    final noteCtrl = TextEditingController(text: item?.returnNote ?? '');
    final imageUrlCtrl = TextEditingController(text: item?.imageUrl ?? '');
    Uint8List? imageBytes;
    String imageContentType = 'image/jpeg';
    var saving = false;
    var pickingImage = false;
    var removeImage = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final screenSize = MediaQuery.sizeOf(ctx);
          final compact = screenSize.width < 600;
          final colors = Theme.of(ctx).colorScheme;
          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              Future<void> pickImage() async {
                setDialogState(() => pickingImage = true);
                try {
                  final selected = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 86,
                    maxWidth: 1800,
                  );
                  if (selected == null) return;
                  if (!ctx.mounted) return;
                  final contentType =
                      selected.mimeType ??
                      switch (selected.name.toLowerCase().split('.').last) {
                        'png' => 'image/png',
                        'webp' => 'image/webp',
                        _ => 'image/jpeg',
                      };
                  if (!const {
                    'image/jpeg',
                    'image/png',
                    'image/webp',
                  }.contains(contentType)) {
                    _showSnackBar(
                      ctx,
                      'Gunakan gambar berformat JPG, PNG, atau WebP.',
                    );
                    return;
                  }
                  final bytes = await selected.readAsBytes();
                  if (!ctx.mounted) return;
                  if (bytes.length >= 5 * 1024 * 1024) {
                    _showSnackBar(ctx, 'Ukuran gambar harus kurang dari 5 MB.');
                    return;
                  }
                  setDialogState(() {
                    imageBytes = bytes;
                    imageContentType = contentType;
                    removeImage = false;
                    imageUrlCtrl.clear();
                  });
                } catch (error) {
                  if (ctx.mounted) {
                    _showSnackBar(
                      ctx,
                      'Gambar gagal dipilih: ${_authError(error)}',
                    );
                  }
                } finally {
                  if (ctx.mounted) {
                    setDialogState(() => pickingImage = false);
                  }
                }
              }

              Future<void> saveItem() async {
                final total = int.tryParse(totalCtrl.text.trim());
                final duration = int.tryParse(durationCtrl.text.trim());
                final imageUrl = imageUrlCtrl.text.trim();
                final validImageUrl = _isValidInventoryImageUrl(imageUrl);
                if (nameCtrl.text.trim().isEmpty ||
                    codeCtrl.text.trim().isEmpty ||
                    total == null ||
                    total < 1 ||
                    duration == null ||
                    duration < 5 ||
                    duration > 1440) {
                  _showSnackBar(
                    ctx,
                    'Isi nama, kode, jumlah minimal 1, dan durasi 5–1440 menit.',
                  );
                  return;
                }
                if (imageBytes == null &&
                    imageUrl.isNotEmpty &&
                    (!validImageUrl || imageUrl.length > 2048)) {
                  _showSnackBar(
                    ctx,
                    'Gunakan URL HTTPS langsung ke gambar (maksimal 2048 karakter), '
                    'bukan tautan halaman berbagi.',
                  );
                  return;
                }

                setDialogState(() => saving = true);
                String? uploadedUrl;
                try {
                  var finalImageUrl = removeImage ? '' : imageUrl;
                  if (imageBytes != null) {
                    uploadedUrl = await backend.uploadInventoryImage(
                      imageBytes!,
                      contentType: imageContentType,
                    );
                    finalImageUrl = uploadedUrl;
                  }
                  await onSaveItem(
                    InventoryRecord(
                      id: item?.id ?? '',
                      emoji: emojiCtrl.text.trim().isEmpty
                          ? '📦'
                          : emojiCtrl.text.trim(),
                      name: nameCtrl.text.trim(),
                      code: codeCtrl.text.trim(),
                      category: categoryCtrl.text.trim().isEmpty
                          ? 'Umum'
                          : categoryCtrl.text.trim(),
                      total: total,
                      available: item?.available ?? total,
                      durationMinutes: duration,
                      returnNote: noteCtrl.text.trim(),
                      active: true,
                      imageUrl: finalImageUrl,
                    ),
                  );
                  if (item?.imageUrl.isNotEmpty == true &&
                      item!.imageUrl != finalImageUrl) {
                    try {
                      await backend.deleteInventoryImage(item.imageUrl);
                    } catch (error) {
                      if (ctx.mounted) {
                        _showSnackBar(
                          ctx,
                          'Barang tersimpan, tetapi gambar lama gagal dihapus: '
                          '${_authError(error)}',
                        );
                      }
                    }
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (error) {
                  if (uploadedUrl != null) {
                    try {
                      await backend.deleteInventoryImage(uploadedUrl);
                    } catch (cleanupError) {
                      if (ctx.mounted) {
                        _showSnackBar(
                          ctx,
                          'Gagal menyimpan barang: ${_authError(error)}. '
                          'Gambar yang terunggah juga gagal dibersihkan: '
                          '${_authError(cleanupError)}',
                        );
                      }
                      return;
                    }
                  }
                  if (ctx.mounted) {
                    setDialogState(() => saving = false);
                    _showSnackBar(
                      ctx,
                      'Gagal menyimpan barang: ${_authError(error)}',
                    );
                  }
                }
              }

              Widget labeledField({
                required String label,
                required Widget field,
                String? helper,
              }) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 6),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 12,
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
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }

              final imagePreview = imageBytes != null
                  ? Image.memory(imageBytes!, fit: BoxFit.contain)
                  : _isValidInventoryImageUrl(imageUrlCtrl.text.trim())
                  ? Image.network(
                      imageUrlCtrl.text.trim(),
                      fit: BoxFit.contain,
                      cacheWidth: 768,
                      cacheHeight: 768,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.broken_image_outlined,
                        size: 36,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 36,
                      color: colors.onSurfaceVariant,
                    );

              return Dialog(
                insetPadding: EdgeInsets.symmetric(
                  horizontal: compact ? 14 : 32,
                  vertical: 20,
                ),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 760,
                    maxHeight: math.max(260, screenSize.height - 40),
                  ),
                  child: Material(
                    color: colors.surface,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            compact ? 18 : 26,
                            18,
                            14,
                            14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item == null
                                          ? 'Tambah barang'
                                          : 'Edit barang',
                                      style: Theme.of(ctx).textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Atur identitas, jumlah, durasi, dan foto inventaris.',
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tutup',
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(ctx),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: Theme.of(ctx).dividerColor),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(compact ? 18 : 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final narrow = constraints.maxWidth < 560;
                                    final imageSection = Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceContainerLow,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: Theme.of(ctx).dividerColor,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            'Foto barang',
                                            style: TextStyle(
                                              color: colors.onSurface,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Pilih berkas JPG, PNG, WebP atau tempel tautan HTTPS.',
                                            style: TextStyle(
                                              color: colors.onSurfaceVariant,
                                              fontSize: 11,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Container(
                                            height: 150,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  colors
                                                      .surfaceContainerHighest,
                                                  colors.primaryContainer
                                                      .withValues(alpha: .3),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: Center(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                child: imagePreview,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed:
                                                    saving || pickingImage
                                                    ? null
                                                    : pickImage,
                                                icon: pickingImage
                                                    ? const SizedBox(
                                                        width: 16,
                                                        height: 16,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      )
                                                    : const Icon(
                                                        Icons
                                                            .upload_file_rounded,
                                                      ),
                                                label: Text(
                                                  pickingImage
                                                      ? 'Memuat...'
                                                      : 'Pilih berkas',
                                                ),
                                              ),
                                              if (imageBytes != null ||
                                                  imageUrlCtrl.text.isNotEmpty)
                                                TextButton.icon(
                                                  onPressed: saving
                                                      ? null
                                                      : () {
                                                          setDialogState(() {
                                                            imageBytes = null;
                                                            imageUrlCtrl
                                                                .clear();
                                                            removeImage = true;
                                                          });
                                                        },
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                  ),
                                                  label: const Text(
                                                    'Hapus foto',
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                    final imageUrlField = labeledField(
                                      label: 'Tautan gambar',
                                      helper: 'Opsional. Gunakan tautan HTTPS langsung ke berkas gambar; halaman berbagi tidak didukung.',
                                      field: TextField(
                                        key: const ValueKey(
                                          'inventory-image-url',
                                        ),
                                        controller: imageUrlCtrl,
                                        enabled: !saving && imageBytes == null,
                                        keyboardType: TextInputType.url,
                                        onChanged: (value) => setDialogState(
                                          () => removeImage = value
                                              .trim()
                                              .isEmpty,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText:
                                              'https://contoh.com/gambar.jpg',
                                          prefixIcon: Icon(Icons.link_rounded),
                                        ),
                                      ),
                                    );
                                    if (narrow) {
                                      return Column(
                                        children: [
                                          imageSection,
                                          const SizedBox(height: 14),
                                          imageUrlField,
                                        ],
                                      );
                                    }
                                    return Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: imageSection),
                                        const SizedBox(width: 16),
                                        Expanded(child: imageUrlField),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 4),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final columns = constraints.maxWidth >= 560
                                        ? 2
                                        : 1;
                                    final fields = <Widget>[
                                      labeledField(
                                        label: 'Ikon (emoji)',
                                        field: TextField(
                                          controller: emojiCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: '📦',
                                            prefixIcon: Icon(
                                              Icons.emoji_emotions_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Nama barang',
                                        field: TextField(
                                          key: const ValueKey('inventory-name'),
                                          controller: nameCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: 'Contoh: Proyektor',
                                            prefixIcon: Icon(
                                              Icons.inventory_2_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Kode barang',
                                        field: TextField(
                                          controller: codeCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: 'Contoh: BRG-008',
                                            prefixIcon: Icon(
                                              Icons.qr_code_2_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Kategori',
                                        field: TextField(
                                          controller: categoryCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: 'Contoh: Elektronik',
                                            prefixIcon: Icon(
                                              Icons.category_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Jumlah total barang',
                                        field: TextField(
                                          controller: totalCtrl,
                                          enabled: !saving,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            hintText: 'Minimal 1',
                                            prefixIcon: Icon(
                                              Icons.numbers_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Durasi pinjam (menit)',
                                        helper: 'Rentang 5–1440 menit.',
                                        field: TextField(
                                          controller: durationCtrl,
                                          enabled: !saving,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            hintText: '60',
                                            prefixIcon: Icon(
                                              Icons.schedule_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Catatan pengembalian',
                                        field: TextField(
                                          controller: noteCtrl,
                                          enabled: !saving,
                                          maxLines: 3,
                                          decoration: const InputDecoration(
                                            hintText: 'Instruksi atau kondisi saat dikembalikan',
                                            alignLabelWithHint: true,
                                            prefixIcon: Icon(
                                              Icons.notes_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ];
                                    if (columns == 1) {
                                      return Column(children: fields);
                                    }
                                    return Wrap(
                                      spacing: 16,
                                      runSpacing: 0,
                                      children: [
                                        for (
                                          var index = 0;
                                          index < fields.length;
                                          index++
                                        )
                                          SizedBox(
                                            width:
                                                (constraints.maxWidth - 16) / 2,
                                            child: fields[index],
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: Theme.of(ctx).dividerColor),
                        Padding(
                          padding: EdgeInsets.all(compact ? 16 : 22),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final cancel = OutlinedButton(
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Batal'),
                              );
                              final save = FilledButton.icon(
                                onPressed: saving ? null : saveItem,
                                icon: saving
                                    ? const SizedBox(
                                        width: 17,
                                        height: 17,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.save_outlined),
                                label: Text(
                                  saving ? 'Menyimpan...' : 'Simpan barang',
                                ),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              );
                              return Row(
                                children: [
                                  Expanded(child: cancel),
                                  const SizedBox(width: 12),
                                  Expanded(child: save),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      emojiCtrl.dispose();
      nameCtrl.dispose();
      codeCtrl.dispose();
      categoryCtrl.dispose();
      totalCtrl.dispose();
      durationCtrl.dispose();
      noteCtrl.dispose();
      imageUrlCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PageTitle(
          title: 'Kelola Inventaris FTI',
          subtitle:
              'Atur kuota, durasi, kode barcode, dan catatan pengembalian.',
          trailing: ElevatedButton.icon(
            onPressed: () => _showItemDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Tambah Barang'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _bluePrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        if (error != null)
          _StatusStrip(title: 'Inventaris gagal dimuat', detail: error!),
        const SizedBox(height: 10),
        if (items.isEmpty && error == null)
          const _StatusStrip(
            title: 'Inventaris masih kosong',
            detail: 'Tambahkan inventaris untuk mulai menerima peminjaman.',
          ),
        if (items.isNotEmpty)
          _inventoryGrid(
            context,
            items,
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
              onEdit: () => _showItemDialog(context, item: item),
              onDelete: () => _confirmDeactivation(context, item),
              onQr: () => onShowQr(item),
            ),
          ),
      ],
    );
  }
}

// ==========================================
// JELAJAHI BARANG (STUDENT EXPLORE)
// ==========================================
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
class _StudentsPage extends StatelessWidget {
  const _StudentsPage({
    super.key,
    required this.backend,
    required this.roleFilter,
    this.onManageOptions,
  });

  final AccountBackend backend;
  final String roleFilter;
  final VoidCallback? onManageOptions;

  Future<void> _showStudentProfile(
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
                            'Biodata Mahasiswa',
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
                              key: 'student-profile-photo-preview',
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
                        for (final detail in const [
                          ('NIM', 'nim', Icons.numbers_rounded),
                          ('Program studi', 'prodi', Icons.school_outlined),
                          (
                            'Angkatan / semester',
                            'angkatan',
                            Icons.event_outlined,
                          ),
                          ('Kode kelas', 'kelas', Icons.class_outlined),
                          ('Alamat', 'alamat', Icons.location_on_outlined),
                        ])
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(detail.$3, color: _bluePrimary),
                            title: Text(detail.$1),
                            subtitle: Text(value(detail.$2)),
                          ),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          nextActive ? Icons.person_outline_rounded : Icons.person_off_rounded,
          color: nextActive
              ? _emeraldAccent
              : Theme.of(context).colorScheme.error,
        ),
        title: Text(
          nextActive ? 'Aktifkan kembali akun?' : 'Nonaktifkan akun?',
        ),
        content: Text(
          nextActive
              ? 'Akun ${account.name} dapat masuk kembali setelah diaktifkan.'
              : 'Akun ${account.name} tidak dapat masuk lagi. Riwayat akun tetap tersimpan. Pastikan tidak ada pinjaman yang belum selesai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextActive ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await backend.setAccountActive(account.uid, nextActive);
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

  Future<void> _deleteStudentAccount(
    BuildContext context,
    LocalAccount account,
  ) async {
    var emailMatches = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          icon: Icon(
            Icons.person_remove_alt_1_rounded,
            color: Theme.of(dialogContext).colorScheme.error,
          ),
          title: const Text('Hapus akun mahasiswa?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Akun ${account.email} akan dihapus permanen dari Supabase Authentication dan profilnya. Riwayat pinjaman yang sudah selesai tetap tersimpan tanpa nama, NIM, atau program studi. Pinjaman yang belum selesai harus diselesaikan terlebih dahulu.',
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
      final warning = await backend.deleteStudentAccount(account.uid);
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
    final accountDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          account.name,
          style: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          account.email,
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
        ),
        if (account.role == 'mhs')
          Text(
            account.schoolEmailVerified
                ? 'Email mahasiswa: ${account.schoolEmail}'
                : 'Email mahasiswa belum diverifikasi',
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
        const SizedBox(height: 7),
        _AdminPresenceBadge(lastSeenAt: lastSeen, online: online),
      ],
    );
    final roleChip = Chip(
      visualDensity: VisualDensity.compact,
      label: Text(
        account.role == 'admin'
            ? 'Administrator'
            : account.isActive
            ? 'Mahasiswa · Aktif'
            : 'Mahasiswa · Nonaktif',
      ),
    );
    final avatar = _AccountAvatar(account: account, backend: backend);
    final actions = Wrap(
      spacing: 0,
      children: [
        if (account.role == 'mhs')
          IconButton(
            key: ValueKey('edit-student-academics-${account.uid}'),
            tooltip: 'Edit data akademik',
            onPressed: () => _editStudentAcademics(context, account),
            icon: const Icon(Icons.edit_note_rounded, color: _bluePrimary),
          ),
        if (account.role == 'mhs')
          IconButton(
            key: ValueKey('view-student-profile-${account.uid}'),
            tooltip: 'Lihat biodata mahasiswa',
            onPressed: () => _showStudentProfile(context, account),
            icon: const Icon(Icons.badge_outlined, color: _bluePrimary),
          ),
        if (account.role == 'mhs')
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
        if (account.role == 'mhs')
          IconButton(
            key: ValueKey('delete-student-account-${account.uid}'),
            tooltip: 'Hapus akun mahasiswa secara permanen',
            onPressed: () => _deleteStudentAccount(context, account),
            icon: Icon(Icons.delete_outline_rounded, color: colors.error),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final identity = Row(
          children: [
            avatar,
            const SizedBox(width: 14),
            Expanded(child: accountDetails),
          ],
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: constraints.maxWidth < 640
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identity,
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [roleChip, actions],
                    ),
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
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PageTitle(
          title: isStudentList
              ? 'Kelola Akun Mahasiswa'
              : 'Kelola Akun Administrator',
          subtitle: isStudentList
              ? 'Tinjau email kampus tertaut, akun GitHub, dan data akademik.'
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
        StreamBuilder<List<LocalAccount>>(
          stream: backend.watchProfiles(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _StatusStrip(
                title: 'Daftar akun gagal dimuat',
                detail: _authError(snapshot.error!),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final accounts = snapshot.data!
                .where((account) => account.role == roleFilter)
                .toList();
            if (accounts.isEmpty) {
              return const _StatusStrip(
                title: 'Belum ada akun pada kategori ini',
                detail: 'Akun yang sesuai akan muncul di daftar ini.',
              );
            }
            return Column(
              children: [
                for (final account in accounts) _accountCard(context, account),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AccountsPage extends StatefulWidget {
  const _AccountsPage({required this.backend});

  final AccountBackend backend;

  @override
  State<_AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<_AccountsPage> {
  String _role = 'mhs';

  Future<void> _manageProfileOptions() async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _StudentProfileOptionsDialog(backend: widget.backend),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 620) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('account-tab-students'),
                        onPressed: () => setState(() => _role = 'mhs'),
                        icon: const Icon(Icons.school_outlined),
                        label: const Text(
                          'Mahasiswa',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _role == 'mhs'
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('account-tab-administrators'),
                        onPressed: () => setState(() => _role = 'admin'),
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text(
                          'Administrator',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _role == 'admin'
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SegmentedButton<String>(
                key: const ValueKey('account-role-segments'),
                segments: const [
                  ButtonSegment(
                    value: 'mhs',
                    icon: Icon(Icons.school_outlined),
                    label: Text('Kelola Akun Mahasiswa'),
                  ),
                  ButtonSegment(
                    value: 'admin',
                    icon: Icon(Icons.admin_panel_settings_outlined),
                    label: Text('Kelola Akun Administrator'),
                  ),
                ],
                selected: {_role},
                onSelectionChanged: (selection) =>
                    setState(() => _role = selection.first),
              ),
            );
          },
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _StudentsPage(
              key: ValueKey(_role),
              backend: widget.backend,
              roleFilter: _role,
              onManageOptions: _manageProfileOptions,
            ),
          ),
        ),
      ],
    );
  }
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
                              'Tambahkan akun mahasiswa atau administrator.',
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
                    icon: Icons.notifications_active_outlined,
                    title: 'Notifikasi tenggat',
                    subtitle: 'Pengingat pinjaman mendekati batas waktu',
                    value: settings.notificationsEnabled,
                    onChanged: (enabled) =>
                        _update(context, notificationsEnabled: enabled),
                  ),
                  const SizedBox(height: 6),
                  _SettingsSwitchTile(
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

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({
    required this.account,
    required this.backend,
    required this.onPhotoChanged,
  });

  final LocalAccount account;
  final AccountBackend backend;
  final ValueChanged<Uint8List?> onPhotoChanged;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  final _name = TextEditingController();
  final _schoolEmail = TextEditingController();
  final _nim = TextEditingController();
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
    if (widget.account.role == 'mhs') {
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
      _profileOptions = await widget.backend.loadStudentProfileOptions();
      _nim.text = profile['nim'] as String? ?? '';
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
    final administrator = widget.account.role == 'admin';
    final requiredFields = administrator
        ? [_name]
        : [_name, _nim, _prodi, _angkatan, _kelas, _alamat];
    if (requiredFields.any((field) => field.text.trim().isEmpty)) {
      _showSnackBar(
        context,
        administrator
            ? 'Isi nama lengkap administrator.'
            : 'Lengkapi semua data profil mahasiswa.',
      );
      return;
    }
    if (!administrator &&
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
    if (!administrator && _ktmBytes == null && _ktmUrl.isEmpty) {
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
      if (_ktmChanged && _ktmBytes != null) {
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
      if (!administrator) {
        fields.addAll({
          'nim': _nim.text.trim(),
          'prodi': _prodi.text.trim(),
          'angkatan': _angkatan.text.trim(),
          'kelas': _kelas.text.trim(),
          'ktmUrl': nextKtmUrl,
        });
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
    final administrator = widget.account.role == 'admin';
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const _PageTitle(
          title: 'Profil Pengguna',
          subtitle: 'Kelola identitas akun dan validasi mahasiswa.',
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
                    CircleAvatar(
                      radius: 31,
                      backgroundColor: _bluePrimary,
                      backgroundImage: _photoBytes == null
                          ? null
                          : MemoryImage(_photoBytes!),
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
                    ),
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
                              administrator ? 'ADMINISTRATOR' : 'MAHASISWA',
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
                    : 'Akses Mahasiswa Aktif',
                detail: administrator
                    ? 'Akun ini dapat mengelola inventaris, peminjaman, dan akun pengguna.'
                    : 'Lengkapi data dan unggah KTM agar dapat mengajukan peminjaman.',
              ),
              if (_error != null)
                _StatusStrip(title: 'Profil gagal dimuat', detail: _error!),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (!administrator && !_loading)
                const _ProfileSectionHeading(
                  title: 'Verifikasi email mahasiswa',
                  subtitle: 'Tautkan email resmi mahasiswa Universitas Hasyim Asy’ari.',
                  icon: Icons.verified_user_outlined,
                ),
              if (!administrator && !_loading) ...[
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
            ],
          ),
        ),
        const SizedBox(height: 14),
        _PasswordChangeCard(backend: widget.backend),
        _AppearanceSettingsCard(
          account: widget.account,
          backend: widget.backend,
        ),
      ],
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
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
              ),
            ],
          );
          if (trailing == null) return heading;
          if (constraints.maxWidth < 560) {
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
    required this.durationMinutes,
    required this.available,
    required this.total,
    this.actionLabel,
    this.onAction,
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
  final int durationMinutes;
  final int available;
  final int total;
  final String? actionLabel;
  final VoidCallback? onAction;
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
                      Icons.schedule_rounded,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Durasi pinjam',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$durationMinutes menit',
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
                    )
                  else
                    Row(
                      children: [
                        Text(
                          'Aksi administrator',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
