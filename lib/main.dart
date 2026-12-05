import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageByteFormat, ImageFilter;

import 'package:app_links/app_links.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mix/mix.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'backend/supabase_backend.dart';
import 'notifications/loan_local_notifications.dart';
import 'notifications/loan_push_notifications.dart';

part 'src/support.dart';
part 'src/app_shell.dart';
part 'src/portal_auth.dart';
part 'src/landing_page.dart';
part 'src/dashboard.dart';
part 'src/admin_inventory.dart';
part 'src/student_loans.dart';
part 'src/accounts.dart';
part 'src/profile.dart';

bool get usesLaravelApiForCurrentPlatform =>
    kIsWeb ||
    (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.windows);

AccountBackend createDefaultAccountBackend({SupabaseClient? supabaseClient}) {
  if (!usesLaravelApiForCurrentPlatform) {
    return SupabaseAccountBackend(client: supabaseClient);
  }
  return LaravelAccountBackend();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LoanPushNotifications.initializeFirebaseIfConfigured();
  String? startupError;
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://dgjvxojxtrmgdziitvae.supabase.co',
  );
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_OnB4GI20L4Qkhy4IYXPpbQ_Yrme7_FE',
  );
  final apiConfigurationError = usesLaravelApiForCurrentPlatform
      ? validateLaravelApiBaseUrl(laravelApiBaseUrl, requireHttps: !kDebugMode)
      : null;
  if (usesLaravelApiForCurrentPlatform && laravelApiBaseUrl.isEmpty) {
    startupError =
        'URL Laravel API untuk platform ini belum tersedia. Jalankan aplikasi '
        'dengan --dart-define=LARAVEL_API_URL=https://alamat-api-anda/api/v1. '
        'Android dan Windows menggunakan Supabase secara langsung.';
  } else if (apiConfigurationError != null) {
    startupError = apiConfigurationError;
  } else if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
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
