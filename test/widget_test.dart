import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventoryfti/main.dart';
import 'package:inventoryfti/backend/supabase_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> _openPortal(WidgetTester tester) async {
  await tester.pumpAndSettle();
  expect(find.text('Lanjutkan dengan GitHub'), findsOneWidget);
}

Future<void> _openAdminAccounts(
  WidgetTester tester,
  _FakeBackend backend,
) async {
  await tester.pumpWidget(
    SiPinjamApp(portalPage: PortalPage(backend: backend)),
  );
  await tester.pumpAndSettle();
  await _openPortal(tester);
  await tester.ensureVisible(find.text('Administrator').first);
  await tester.tap(find.text('Administrator').first);
  await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
  await tester.enterText(find.byType(TextField).at(1), 'admin123');
  await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
  await tester.tap(find.byKey(const ValueKey('auth-submit')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('dashboard-nav-Akun')));
  await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Loan records include the requested schedule dates', () {
    final loan = LoanRecord.fromDocument({
      'requested_use_date': '2026-12-01',
      'requested_return_date': '2026-12-03',
      'returned_condition_status': 'perlu_diperiksa',
      'return_inspection_note': 'Perlu membersihkan lensa.',
    });

    expect(loan.requestedUseDate, DateTime(2026, 12, 1));
    expect(loan.requestedReturnDate, DateTime(2026, 12, 3));
    expect(loan.returnedConditionStatus, 'perlu_diperiksa');
    expect(loan.returnInspectionNote, 'Perlu membersihkan lensa.');
  });

  test(
    'Android and Windows use Supabase directly while Linux uses Laravel',
    () {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = previousPlatform;
      });

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final supabaseClient = SupabaseClient(
        'https://test-project.supabase.co',
        'test-publishable-key',
      );
      expect(usesLaravelApiForCurrentPlatform, isFalse);
      expect(
        createDefaultAccountBackend(supabaseClient: supabaseClient),
        isA<SupabaseAccountBackend>(),
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(usesLaravelApiForCurrentPlatform, isFalse);
      expect(
        createDefaultAccountBackend(supabaseClient: supabaseClient),
        isA<SupabaseAccountBackend>(),
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(usesLaravelApiForCurrentPlatform, isTrue);
    },
  );

  test('Laravel API URL validation distinguishes debug and release URLs', () {
    expect(
      validateLaravelApiBaseUrl(
        'https://sipinjam.example/api/v1',
        requireHttps: true,
      ),
      isNull,
    );
    expect(
      validateLaravelApiBaseUrl(
        'http://192.168.1.10:8000/api/v1',
        requireHttps: true,
      ),
      contains('HTTPS'),
    );
    expect(
      validateLaravelApiBaseUrl(
        'http://10.0.2.2:8000/api/v1',
        requireHttps: false,
      ),
      isNull,
    );
    expect(
      validateLaravelApiBaseUrl('https://sipinjam.example', requireHttps: true),
      contains('/api/v1'),
    );
  });

  testWidgets('Startup splash transitions into the login portal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const packageInfoChannel = MethodChannel(
      'dev.fluttercommunity.plus/package_info',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(packageInfoChannel, (_) async {
      return {
        'appName': 'SiPinjam FTI',
        'packageName': 'inventoryfti',
        'version': '1.0.5',
        'buildNumber': '6',
        'buildSignature': '',
        'installerStore': null,
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(packageInfoChannel, null),
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('SiPinjam FTI'), findsOneWidget);
    expect(find.text('VERSI 1.0.5 (${DateTime.now().year})'), findsOneWidget);
    expect(find.textContaining('mjamilsalama'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'icon-images/logo-sipinjam-ikon.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Selamat Datang'), findsNothing);

    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Startup splash fits a short viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 370);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Landing page logs in to local administrator account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(app.themeAnimationDuration, const Duration(milliseconds: 360));
    expect(app.themeAnimationCurve, Curves.easeInOutCubicEmphasized);
    await _openPortal(tester);

    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('PORTAL ADMINISTRATOR'), findsOneWidget);
    expect(find.textContaining('Halo, Admin TU FTI!'), findsOneWidget);
    await tester.tap(find.byTooltip('Gunakan mode gelap'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Gunakan mode terang'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Keluar Portal'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Keluar'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('PORTAL ADMINISTRATOR'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Kelola Barang')));
    await tester.pumpAndSettle();
    expect(find.text('Kelola Inventaris FTI'), findsOneWidget);
  });

  testWidgets('Mobile dashboard aligns administrator home actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    final exploreButton = find.widgetWithText(
      ElevatedButton,
      'Lihat Peminjaman',
    );
    final manageButton = find.widgetWithText(
      OutlinedButton,
      'Kelola Inventaris',
    );
    expect(exploreButton, findsOneWidget);
    expect(manageButton, findsOneWidget);
    expect(tester.getSize(exploreButton).width, lessThan(250));
    expect(
      tester.getSize(exploreButton).width,
      closeTo(tester.getSize(manageButton).width, 1),
    );
    expect(
      tester.getRect(manageButton).left,
      greaterThan(tester.getRect(exploreButton).right),
    );
    expect(
      tester.getRect(manageButton).top,
      closeTo(tester.getRect(exploreButton).top, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Successful student registration opens the student dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    await tester.tap(find.text('Daftar Mahasiswa'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Mahasiswa Baru');
    await tester.enterText(
      find.byType(TextField).at(1),
      'mahasiswa.baru@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(2), 'password123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
    expect(find.text('PORTAL ADMINISTRATOR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Lecturer login opens the lecturer dashboard without student gate',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
      );
      await _openPortal(tester);
      await tester.tap(find.text('Dosen').first);
      await tester.enterText(
        find.byType(TextField).at(0),
        'dosen@unhasy.ac.id',
      );
      await tester.enterText(find.byType(TextField).at(1), 'dosen12345');
      await tester.tap(find.byKey(const ValueKey('auth-submit')));
      await tester.pumpAndSettle();

      expect(find.text('PORTAL DOSEN'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
      await tester.pumpAndSettle();
      expect(find.textContaining('email mahasiswa'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-nidn')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-nip')), findsOneWidget);
      expect(find.text('Foto KTM'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Logout requires confirmation before signing out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Keluar Portal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar').last);
    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Administrator can edit personal profile details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      profilePhotoPath: 'admin-test/photo.jpg',
      loadProfileImageBytes: true,
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-pick-photo')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-remove-photo')), findsOneWidget);
    expect(find.text('Foto KTM'), findsNothing);
    final imagePreview = find.byKey(
      const ValueKey('profile-image-preview-photo'),
    );
    await tester.ensureVisible(imagePreview);
    await tester.tap(imagePreview);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('profile-image-preview-close')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('profile-image-preview-close')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('profile-image-preview-close')),
      findsNothing,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-remove-photo')),
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('profile-remove-photo')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('profile-remove-photo')));
    await tester.enterText(
      find.byKey(const ValueKey('profile-name')),
      'Administrator FTI',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-address')),
      'Jombang',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(backend.savedProfileFields?['name'], 'Administrator FTI');
    expect(backend.savedProfileFields?['alamat'], 'Jombang');
    expect(backend.savedProfileFields?['photoUrl'], '');
    expect(backend.deletedProfileImage, 'admin-test/photo.jpg');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Visited navigation pages respond immediately and keep state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _openAdminAccounts(tester, _FakeBackend());
    await tester.tap(find.byKey(const ValueKey('account-tab-admin')));
    await tester.pump();

    expect(find.byKey(const ValueKey('account-tab-admin')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pump();
    expect(find.text('Profil Pengguna'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
    await tester.pump();
    expect(find.byKey(const ValueKey('account-tab-admin')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile password change updates the authenticated account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('profile-save')), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1400));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('profile-settings')));
    await tester.tap(find.byKey(const ValueKey('profile-settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-new-password')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-new-password')),
      'newpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-confirm-password')),
      'newpass123',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-change-password')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-change-password')));
    await tester.pumpAndSettle();

    expect(backend.updatedPassword, 'newpass123');
    expect(
      find.text('Kata sandi berhasil diperbarui di Supabase.'),
      findsOneWidget,
    );
  });

  testWidgets('Administrator account list shows online and offline presence', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      profilePhotoPath: 'student-test/photo.jpg',
      adminPhotoPath: 'admin-test/photo.jpg',
      loadProfileImageBytes: true,
      adminLastSeenAt: DateTime.now(),
      offlineAdminLastSeenAt: DateTime.now().subtract(
        const Duration(minutes: 8),
      ),
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Akun')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('account-tab-admin')));
    await tester.pumpAndSettle();
    expect(find.text('ONLINE'), findsWidgets);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.textContaining('Terakhir online'), findsWidgets);
    expect(find.text('Belum pernah online'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('account-avatar-admin-test')));
    await tester.pumpAndSettle();
    expect(find.text('Foto profil Admin TU FTI'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-image-preview-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-tab-mhs')));
    await tester.pumpAndSettle();
    expect(find.text('Belum pernah online'), findsOneWidget);
    expect(find.text('Email mahasiswa belum diverifikasi'), findsOneWidget);
    final avatar = find.byKey(const ValueKey('account-avatar-student-test'));
    await tester.tap(avatar);
    await tester.pumpAndSettle();
    expect(find.text('Foto profil Mahasiswa FTI'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('profile-image-preview-close')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('profile-image-preview-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('Administrator can see student online and last-seen status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      studentLastSeenAt: DateTime.now(),
      offlineStudentLastSeenAt: DateTime.now().subtract(
        const Duration(minutes: 8),
      ),
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Akun')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('account-tab-mhs')));
    await tester.pumpAndSettle();
    expect(find.text('Mahasiswa FTI'), findsOneWidget);
    expect(find.text('Mahasiswa Offline'), findsOneWidget);
    expect(find.text('ONLINE'), findsWidgets);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.textContaining('Terakhir online'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator can view student biodata and class details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final backend = _FakeBackend(
      profilePhotoPath: 'student-test/photo.jpg',
      profileKtmPath: 'student-test/ktm.jpg',
      loadProfileImageBytes: true,
    );
    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-tab-mhs')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('view-student-profile-student-test')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Biodata Mahasiswa'), findsOneWidget);
    expect(find.text('Teknik Informatika'), findsOneWidget);
    expect(find.text('1124B'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('managed-account-profile-photo-preview')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Foto profil Mahasiswa FTI'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-image-preview-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('student-ktm-photo-preview')));
    await tester.pumpAndSettle();
    expect(find.text('Foto KTM Mahasiswa FTI'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-image-preview-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator can view lecturer biodata without an ID card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final backend = _FakeBackend(
      profilePhotoPath: 'lecturer-test/photo.jpg',
      profileKtmPath: 'lecturer-test/should-not-be-shown.jpg',
      loadProfileImageBytes: true,
    );
    await _openAdminAccounts(tester, backend);
    await tester.tap(find.byKey(const ValueKey('account-tab-dosen')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('view-lecturer-profile-lecturer-test')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Biodata Dosen'), findsOneWidget);
    expect(find.text('01234567'), findsOneWidget);
    expect(find.text('198001012010011001'), findsOneWidget);
    expect(find.text('Foto KTM'), findsNothing);
    expect(
      find.byKey(const ValueKey('managed-account-profile-photo-preview')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Portal access labels fit on desktop for administrator role', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    final portalRect = tester.getRect(
      find.byKey(const ValueKey('dashboard-portal-link')),
    );
    final statusRect = tester.getRect(
      find.byKey(const ValueKey('dashboard-access-status')),
    );
    final titleRect = tester.getRect(find.text('PORTAL ADMINISTRATOR'));
    expect(portalRect.height, statusRect.height);
    expect(portalRect.height, 28);
    expect(portalRect.width, 170);
    expect(statusRect.width, 154);
    expect((portalRect.top - titleRect.top).abs(), lessThan(2));
  });

  testWidgets('Student must scan an administrator QR to request an item', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      inventory: const [
        InventoryRecord(
          id: 'projector-1',
          emoji: '📽️',
          name: 'Proyektor',
          code: 'INV-001',
          category: 'Elektronik',
          conditionStatus: 'perlu_diperiksa',
          total: 2,
          available: 1,
          durationMinutes: 120,
          returnNote: 'Kembalikan ke ruang alat setelah digunakan.',
          active: true,
          imageUrl: 'invalid-image-url',
        ),
        InventoryRecord(
          id: 'camera-1',
          emoji: '📷',
          name: 'Kamera',
          code: 'INV-002',
          category: 'Laboratorium',
          conditionStatus: 'perlu_perbaikan',
          total: 1,
          available: 0,
          durationMinutes: 60,
          returnNote: '',
          active: true,
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await _openPortal(tester);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Jelajahi')));
    await tester.pumpAndSettle();

    expect(find.text('Pindai QR Admin'), findsOneWidget);
    expect(find.text('Stok habis'), findsWidgets);
    expect(find.text('Perlu diperiksa'), findsWidgets);
    expect(find.text('Perlu perbaikan'), findsWidgets);
    expect(find.text('Ajukan Pinjam'), findsNothing);
    expect(find.byTooltip('Edit barang'), findsNothing);
    expect(find.byTooltip('Nonaktifkan barang'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('student-inventory-category-Elektronik')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Proyektor'), findsOneWidget);
    expect(find.text('Kamera'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('student-inventory-available-only')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pindai QR Admin'), findsOneWidget);
    expect(find.text('Stok habis'), findsOneWidget);
    final detailsButton = find.byKey(
      const ValueKey('inventory-details-INV-001'),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(detailsButton);
    await tester.pumpAndSettle();
    expect(find.text('Informasi lengkap inventaris'), findsOneWidget);
    expect(find.text('1 dari 2 unit tersedia'), findsOneWidget);
    expect(
      find.text('Maksimal 120 menit setelah QR serah-terima dipindai'),
      findsOneWidget,
    );
    expect(
      find.text('Kembalikan ke ruang alat setelah digunakan.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('inventory-details-close')));
    await tester.pumpAndSettle();
    final imagePreview = find.byKey(
      const ValueKey('inventory-image-preview-INV-001'),
    );
    await tester.tap(imagePreview);
    await tester.pumpAndSettle();
    expect(find.text('Proyektor'), findsWidgets);
    expect(
      find.byKey(const ValueKey('inventory-image-preview-close')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('inventory-image-preview-close')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('student-inventory-clear-filters')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('student-inventory-out-of-stock')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Proyektor'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('student-inventory-clear-filters')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pindai QR Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Pinjam dan konfirmasi dengan QR'), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-use-date-picker')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('loan-return-date-picker')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('loan-use-date-picker')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Pilih tanggal'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets(
    'Inventory editor is spacious and deactivation requires confirm',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final item = InventoryRecord(
        id: 'camera-1',
        emoji: '📷',
        name: 'Kamera',
        code: 'BRG-001',
        category: 'Elektronik',
        total: 2,
        available: 2,
        durationMinutes: 60,
        returnNote: '',
        active: true,
        imageUrl: '',
      );
      final backend = _FakeBackend(inventory: [item]);

      await tester.pumpWidget(
        SiPinjamApp(portalPage: PortalPage(backend: backend)),
      );
      await _openPortal(tester);
      await tester.tap(find.text('Administrator').first);
      await tester.enterText(
        find.byType(TextField).at(0),
        'admin@unhasy.ac.id',
      );
      await tester.enterText(find.byType(TextField).at(1), 'admin123');
      await tester.tap(find.byKey(const ValueKey('auth-submit')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('dashboard-nav-Kelola Barang')),
      );
      await tester.pumpAndSettle();
      expect(find.text('📷'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Edit barang'), findsOneWidget);
      expect(find.byTooltip('Tampilkan dan unduh QR barang'), findsOneWidget);
      expect(find.byTooltip('Nonaktifkan barang'), findsOneWidget);
      final inventoryImage = find.byKey(
        const ValueKey('inventory-image-preview-BRG-001'),
      );
      await tester.ensureVisible(inventoryImage);
      await tester.tap(inventoryImage);
      await tester.pumpAndSettle();
      expect(find.text('Kamera'), findsWidgets);
      expect(
        find.byKey(const ValueKey('inventory-image-preview-close')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('inventory-image-preview-close')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah Barang'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah barang'), findsOneWidget);
      expect(find.text('Tautan gambar'), findsOneWidget);
      expect(find.byKey(const ValueKey('inventory-name')), findsOneWidget);
      expect(find.byKey(const ValueKey('inventory-condition')), findsOneWidget);
      final dialogRect = tester.getRect(find.byType(Dialog));
      expect(dialogRect.width, greaterThan(700));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Batal').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit barang'));
      await tester.pumpAndSettle();
      final conditionField = find.byKey(const ValueKey('inventory-condition'));
      await tester.ensureVisible(conditionField);
      await tester.tap(conditionField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perlu perbaikan').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan barang'));
      await tester.tap(find.text('Simpan barang'));
      await tester.pumpAndSettle();
      expect(
        backend.updatedInventory.single.conditionStatus,
        'perlu_perbaikan',
      );
      final conditionFilter = find.byKey(
        const ValueKey('admin-inventory-condition-filter'),
      );
      await tester.tap(conditionFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perlu perbaikan').last);
      await tester.pumpAndSettle();
      expect(find.text('Kamera'), findsNothing);
      expect(find.text('Tidak ada barang yang cocok'), findsOneWidget);
      await tester.tap(conditionFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semua kondisi').last);
      await tester.pumpAndSettle();
      expect(find.text('Kamera'), findsOneWidget);

      await tester.tap(find.byTooltip('Nonaktifkan barang'));
      await tester.pumpAndSettle();
      expect(find.text('Nonaktifkan barang?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('inventory-delete-cancel')));
      await tester.pumpAndSettle();
      expect(backend.deactivatedInventoryIds, isEmpty);

      await tester.tap(find.byTooltip('Nonaktifkan barang'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('inventory-delete-confirm')));
      await tester.pumpAndSettle();
      expect(backend.deactivatedInventoryIds, ['camera-1']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Student account is restricted to the student role', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      loans: [
        LoanRecord(
          id: 'student-returned-loan',
          uid: 'student-test',
          itemId: 'item-1',
          itemName: 'Proyektor',
          itemCode: 'PRJ-01',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: DateTime.now().subtract(const Duration(hours: 1)),
          dueAt: DateTime.now(),
          createdAt: DateTime.now(),
          returnedAt: DateTime.now(),
          status: 'returned',
          note: '',
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    await tester.tap(find.text('Administrator').first);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('PORTAL ADMINISTRATOR'), findsNothing);

    await tester.tap(find.text('Mahasiswa').first);
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Jelajahi')));
    await tester.pumpAndSettle();
    expect(find.text('Temukan Inventaris Kampus'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pumpAndSettle();
    expect(find.text('Proyektor'), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-delete-action')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();
    expect(find.text('Simpan Profil'), findsOneWidget);
    expect(find.text('Foto KTM'), findsOneWidget);
  });

  testWidgets('Disabled student is locked until administrator reactivates it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      studentActive: false,
      deactivationReason: 'Akun dibatasi untuk verifikasi data.',
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.tap(find.text('Mahasiswa').first);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Akun mahasiswa dinonaktifkan'), findsWidgets);
    expect(find.byKey(const ValueKey('disabled-account-exit')), findsOneWidget);
    expect(find.text('Akun dibatasi untuk verifikasi data.'), findsOneWidget);

    await backend.setAccountActive('student-test', true);
    await tester.pumpAndSettle();
    expect(find.text('Akun Anda sudah aktif'), findsNothing);
    expect(find.byKey(const ValueKey('disabled-account-exit')), findsNothing);
    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
  });

  testWidgets(
    'Administrator account page separates roles and offers academic options',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final backend = _FakeBackend();

      await _openAdminAccounts(tester, backend);
      expect(find.text('Kelola Akun Mahasiswa'), findsWidgets);
      expect(
        find.byKey(const ValueKey('manage-student-profile-options')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('account-tab-admin')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('manage-student-profile-options')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('account-tab-mhs')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('manage-student-profile-options')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pilihan data akademik'), findsOneWidget);
      expect(find.text('Program studi'), findsOneWidget);
    },
  );

  testWidgets('Account search finds matching users across every role', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _openAdminAccounts(tester, _FakeBackend());
    await tester.enterText(
      find.byKey(const ValueKey('account-search')),
      'Admin TU FTI',
    );
    await tester.pumpAndSettle();

    expect(find.text('Hasil Pencarian Akun'), findsOneWidget);
    expect(find.text('Admin TU FTI'), findsWidgets);
    expect(find.text('Mahasiswa FTI'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator can add academic options without a false error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await _openAdminAccounts(tester, backend);
    await tester.tap(
      find.byKey(const ValueKey('manage-student-profile-options')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-student-profile-option')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Sistem Informasi');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(backend.savedStudentOptionKind, 'prodi');
    expect(backend.savedStudentOptionValue, 'Sistem Informasi');
    expect(find.textContaining('Pilihan gagal disimpan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Student profile photo removal is persisted', (tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      profilePhotoPath: 'student-test/photo.jpg',
      profileKtmPath: 'student-test/ktm.jpg',
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Mahasiswa').first);
    await tester.tap(find.text('Mahasiswa').first);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(backend.presenceUpdates, greaterThan(0));
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-remove-photo')),
    );
    await tester.tap(find.byKey(const ValueKey('profile-remove-photo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Foto profil akan dihapus'), findsOneWidget);
    await tester.ensureVisible(find.text('Simpan Profil'));
    await tester.tap(find.text('Simpan Profil'));
    await tester.pumpAndSettle();

    expect(backend.savedProfileFields?['photoUrl'], '');
    expect(backend.deletedProfileImage, 'student-test/photo.jpg');
    expect(find.textContaining('Foto profil akan dihapus'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile save failure does not delete the current photo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      profilePhotoPath: 'admin-test/photo.jpg',
      profileSaveError: true,
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-remove-photo')),
    );
    await tester.tap(find.byKey(const ValueKey('profile-remove-photo')));
    await tester.enterText(
      find.byKey(const ValueKey('profile-name')),
      'Administrator FTI',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-address')),
      'Jombang',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('profile-save')));
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(backend.deletedProfileImage, isNull);
    expect(
      find.textContaining('Status pembaruan database belum dapat dipastikan'),
      findsOneWidget,
    );
  });

  testWidgets('Account loading errors are shown instead of a login screen', (
    tester,
  ) async {
    final backend = _FakeBackend(
      accountLoadError: StateError('Profil akun tidak ditemukan.'),
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sesi Akun Tidak Dapat Dimuat'), findsOneWidget);
    expect(find.textContaining('Profil akun tidak ditemukan.'), findsOneWidget);
  });

  testWidgets('Unverified school email does not show the loan list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(schoolEmailVerified: false);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Mahasiswa').first);
    await tester.tap(find.text('Mahasiswa').first);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pumpAndSettle();

    expect(find.text('Daftar peminjaman belum tersedia'), findsOneWidget);
    expect(find.text('Belum ada peminjaman'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Jelajahi')));
    await tester.pumpAndSettle();
    expect(find.text('Daftar peminjaman belum tersedia'), findsOneWidget);
    expect(find.text('Temukan Inventaris Kampus'), findsNothing);
    expect(find.text('LCD Proyektor EPSON'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('verify-student-email')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('school-email-field')),
      'mahasiswa@fti.sch.id',
    );
    await tester.tap(find.byKey(const ValueKey('verify-student-email')));
    await tester.pumpAndSettle();
    expect(backend.requestedSchoolEmail, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('school-email-field')),
      'mahasiswa@fti.mhs.unhasy.ac.id',
    );
    await tester.tap(find.byKey(const ValueKey('verify-student-email')));
    await tester.pumpAndSettle();
    expect(backend.requestedSchoolEmail, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('school-email-field')),
      'mahasiswa@mhs.unhasy.ac.id',
    );
    await tester.tap(find.byKey(const ValueKey('verify-student-email')));
    await tester.pumpAndSettle();
    expect(backend.requestedSchoolEmail, 'mahasiswa@mhs.unhasy.ac.id');
    backend.schoolEmailVerificationError = StateError(
      'unexpected_failure: Error sending confirmation email',
    );
    await tester.tap(find.byKey(const ValueKey('verify-student-email')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Custom SMTP'), findsOneWidget);
    expect(find.textContaining('penerima'), findsOneWidget);

    backend.verifySchoolEmail();
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Email mahasiswa terverifikasi.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('verify-student-email')), findsNothing);
  });

  testWidgets('Password recovery link opens the new-password form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();
    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    backend.emitPasswordRecovery();
    await tester.pumpAndSettle();
    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('recovery-password')),
      'newpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recovery-confirmation')),
      'newpass123',
    );
    await tester.tap(find.byKey(const ValueKey('recovery-submit')));
    await tester.pumpAndSettle();

    expect(backend.updatedPassword, 'newpass123');
    expect(backend.signOutCalls, 0);
    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
  });

  testWidgets('Password recovery routes administrator to its dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      pendingPasswordRecovery: true,
      recoveryAdministrator: true,
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('recovery-password')),
      'adminpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recovery-confirmation')),
      'adminpass123',
    );
    await tester.tap(find.byKey(const ValueKey('recovery-submit')));
    await tester.pumpAndSettle();

    expect(backend.updatedPassword, 'adminpass123');
    expect(backend.signOutCalls, 0);
    expect(find.text('PORTAL ADMINISTRATOR'), findsOneWidget);
  });

  testWidgets('Password recovery restores after app startup callback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(pendingPasswordRecovery: true);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
    expect(find.text('Selamat Datang'), findsNothing);
  });

  testWidgets('Password reset targets student and administrator emails', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    await tester.enterText(
      find.byType(TextField).at(0),
      'Mahasiswa@unhasy.ac.id',
    );
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();

    final emailField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('password-reset-email')),
    );
    expect(emailField.controller?.text, 'Mahasiswa@unhasy.ac.id');
    expect(
      find.text(
        'Masukkan email akun Anda pada setiap role. Jika email '
        'memang terdaftar, Sistem Sipinjam FTI ini akan mengirim tautan aman untuk '
        'membuat kata sandi baru.',
      ),
      findsOneWidget,
    );
    expect(find.text('powered by mjamilsalama'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('password-reset-submit')));
    await tester.pumpAndSettle();

    expect(backend.requestedPasswordResetEmail, 'mahasiswa@unhasy.ac.id');
    expect(
      find.text(
        'Jika email terdaftar, tautan reset akan dikirim ke '
        'mahasiswa@unhasy.ac.id. Periksa Inbox dan Spam; jika tidak masuk, '
        'hubungi administrator.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@gmail.com');
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    backend.passwordResetError = StateError(
      '{"code":"unexpected_failure","message":"Error sending recovery email"}',
    );
    await tester.tap(find.byKey(const ValueKey('password-reset-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('gagal mengirim email reset'), findsOneWidget);
    expect(find.textContaining('unexpected_failure'), findsNothing);

    expect(backend.requestedPasswordResetEmail, 'admin@gmail.com');

    backend.passwordResetError = StateError(
      'redirect_uri_not_allowed: Redirect URL is not allowed',
    );
    await tester.tap(find.byKey(const ValueKey('password-reset-submit')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('URL tujuan reset ditolak Supabase'),
      findsOneWidget,
    );
    expect(find.textContaining('Redirect URLs'), findsOneWidget);
  });

  testWidgets('GitHub login displays its mark and completes the sign-in flow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    expect(find.byKey(const ValueKey('github-logo')), findsOneWidget);
    expect(find.text('Lanjutkan dengan GitHub'), findsOneWidget);
    await tester.tap(find.text('Lanjutkan dengan GitHub'));
    await tester.pumpAndSettle();
    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
  });

  testWidgets('GitHub callback session opens the student dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(githubAuthCallback: true);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.tap(find.text('Lanjutkan dengan GitHub'));
    await tester.pumpAndSettle();

    expect(find.text('PORTAL MAHASISWA'), findsOneWidget);
  });

  testWidgets('Student login offers GitHub but not Google sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await _openPortal(tester);

    expect(find.text('Lanjutkan dengan Google'), findsNothing);
    expect(find.text('Lanjutkan dengan GitHub'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-submit')), findsOneWidget);
  });

  testWidgets('Dashboard summary uses live inventory and loan data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      inventory: const [
        InventoryRecord(
          id: 'projector-1',
          emoji: '📽️',
          name: 'Proyektor',
          code: 'INV-001',
          category: 'Elektronik',
          total: 2,
          available: 1,
          durationMinutes: 120,
          returnNote: '',
          active: true,
        ),
      ],
      loans: [
        LoanRecord(
          id: 'loan-1',
          uid: 'student-test',
          itemId: 'projector-1',
          itemName: 'Proyektor',
          itemCode: 'INV-001',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: DateTime.now(),
          dueAt: DateTime.now().add(const Duration(hours: 1)),
          createdAt: DateTime.now(),
          returnedAt: null,
          status: 'active',
          note: '',
        ),
      ],
    );
    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('overview-stat-Jenis Barang')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('overview-stat-Sedang Dipinjam')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('overview-stat-Akun Mahasiswa')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('overview-account-total')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('overview-account-admin')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('overview-account-student')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(find.text('Komposisi akun terdaftar'), findsOneWidget);
  });

  testWidgets('Notification history is role-aware and navigable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final adminBackend = _FakeBackend(
      loans: [
        LoanRecord(
          id: 'loan-pending-notification',
          uid: 'student-test',
          itemId: 'item-1',
          itemName: 'Proyektor',
          itemCode: 'PRJ-01',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: null,
          dueAt: null,
          createdAt: now,
          returnedAt: null,
          status: 'pending',
          note: '',
        ),
        LoanRecord(
          id: 'loan-returned-notification',
          uid: 'student-test',
          itemId: 'item-2',
          itemName: 'Kamera',
          itemCode: 'CAM-01',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: now.subtract(const Duration(hours: 2)),
          dueAt: now,
          createdAt: now.subtract(const Duration(hours: 2)),
          returnedAt: now,
          returnedConditionStatus: 'perlu_diperiksa',
          returnInspectionNote: 'Lensa perlu dibersihkan.',
          status: 'returned',
          note: '',
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: adminBackend)),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-bell')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Notifikasi Administrator'), findsOneWidget);
    expect(
      find.textContaining('Pengajuan baru perlu ditinjau.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Pengembalian dicatat · Kondisi Perlu diperiksa.'),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('notification-open-history')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.textContaining('Pengembalian dicatat · Kondisi Perlu diperiksa.'),
      findsOneWidget,
    );
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Proyektor'), findsOneWidget);

    final studentLoan = LoanRecord.fromDocument({
      'id': 'student-returned',
      'user_id': 'student-test',
      'item_id': 'item-2',
      'item_name': 'Kamera',
      'item_code': 'CAM-01',
      'borrower_name': 'Mahasiswa FTI',
      'nim': '001',
      'prodi': 'Teknik Informatika',
      'status': 'returned',
      'created_at': now.subtract(const Duration(hours: 2)).toIso8601String(),
      'returned_at': now.toIso8601String(),
      'returned_condition_status': 'perlu_diperiksa',
      'return_inspection_note': 'Lensa perlu dibersihkan.',
    });
    final studentBackend = _FakeBackend(loans: [studentLoan]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: studentBackend)),
    );
    await _openPortal(tester);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-bell')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Notifikasi Peminjaman'), findsOneWidget);
    expect(
      find.textContaining('Pengembalian dicatat · Kondisi Perlu diperiksa.'),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('notification-open-history')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.textContaining('Pengembalian dicatat · Kondisi Perlu diperiksa.'),
      findsOneWidget,
    );
    expect(find.text('Kamera'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard API errors stay inline and clear after recovery', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profileUpdates = StreamController<List<LocalAccount>>.broadcast(
      sync: true,
    );
    addTearDown(profileUpdates.close);
    final backend = _FakeBackend(profileUpdates: profileUpdates);

    await _openAdminAccounts(tester, backend);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .clearSnackBars();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Beranda')));
    await tester.pump();

    profileUpdates.addError(
      StateError('Koneksi ke Laravel API melewati batas waktu.'),
    );
    await tester.pump();

    expect(find.text('Koneksi API sedang terganggu'), findsOneWidget);
    expect(find.textContaining('melewati batas waktu'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('melewati batas waktu'),
      ),
      findsNothing,
    );

    profileUpdates.add(backend.profileSnapshot);
    await tester.pump();

    expect(find.text('Koneksi API sedang terganggu'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard stat cards fit a compact desktop viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Landing page remains scrollable at mobile width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Portal Siakad & EdLink 🔔'), findsNothing);
    expect(
      find.text('Akses Siakad Cloud, EdLink & FTI UNHASY Jombang 🔔'),
      findsNothing,
    );
    expect(find.textContaining('KRS/KHS lewat Siakad Cloud'), findsOneWidget);
    expect(
      find.textContaining('Ajukan peminjaman dan cek ketersediaan inventaris'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('academic-link-siakad')), findsOneWidget);
    expect(find.byKey(const ValueKey('academic-link-edlink')), findsOneWidget);
    expect(find.byKey(const ValueKey('academic-link-website')), findsOneWidget);
    final linkRects = [
      tester.getRect(find.byKey(const ValueKey('academic-link-siakad'))),
      tester.getRect(find.byKey(const ValueKey('academic-link-edlink'))),
      tester.getRect(find.byKey(const ValueKey('academic-link-website'))),
    ];
    expect(linkRects.map((rect) => rect.top).toSet(), hasLength(1));
    expect(linkRects[0].right, lessThan(linkRects[1].left));
    expect(linkRects[1].right, lessThan(linkRects[2].left));
    final officialFeature = tester.getRect(
      find.byKey(const ValueKey('landing-feature-official')),
    );
    expect(officialFeature.center.dx, closeTo(195, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Academic services keep the full banner on desktop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);

    expect(
      find.textContaining(
        'Portal peminjaman fasilitas dan barang inventaris resmi',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Akses portal SEVIMA Platforms untuk KRS/KHS Nilai'),
      findsOneWidget,
    );
    expect(find.text('Siakad Cloud'), findsOneWidget);
    expect(find.text('EdLink SEVIMA'), findsOneWidget);
    expect(find.text('Website FTI'), findsOneWidget);
    expect(find.byKey(const ValueKey('academic-link-siakad')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login and registration fit a narrow mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    final initialLayoutException = tester.takeException();
    expect(initialLayoutException, isNull, reason: '$initialLayoutException');

    await tester.ensureVisible(find.text('Daftar Mahasiswa'));
    await tester.tap(find.text('Daftar Mahasiswa'));
    await tester.pumpAndSettle();

    expect(find.text('Pendaftaran Mahasiswa'), findsOneWidget);
    expect(find.text('Nama Lengkap (sesuai KTM)'), findsOneWidget);
    expect(find.text('Lanjutkan dengan GitHub'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Authentication card keeps its frame and reveals password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('auth-card-frame')), findsOneWidget);
    final passwordFinder = find.byType(TextField).last;
    expect(tester.widget<TextField>(passwordFinder).obscureText, isTrue);

    await tester.ensureVisible(find.byTooltip('Tampilkan kata sandi'));
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(passwordFinder).obscureText, isFalse);

    await tester.ensureVisible(find.byTooltip('Sembunyikan kata sandi'));
    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(passwordFinder).obscureText, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Role dashboards fit a mobile screen with bottom navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dashboard-nav-Beranda')), findsOneWidget);
    const greeting = 'Halo, Admin TU FTI! Selamat Datang.';
    expect(find.text(greeting), findsWidgets);
    expect(
      find.byKey(const ValueKey('dashboard-welcome-greeting')),
      findsOneWidget,
    );
    final greetingText = find.byKey(
      const ValueKey('dashboard-welcome-greeting'),
    );
    expect(tester.getSize(greetingText).height, greaterThan(20));
    expect(tester.getSize(greetingText).height, lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator sections fit a phone-sized viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      inventory: const [
        InventoryRecord(
          id: 'item-mobile',
          emoji: '📽️',
          name: 'Laser Proyektor',
          code: 'LSR-001',
          category: 'Elektronik',
          total: 3,
          available: 2,
          durationMinutes: 120,
          returnNote: '',
          active: true,
        ),
      ],
      loans: [
        LoanRecord(
          id: 'loan-mobile',
          uid: 'student-test',
          itemId: 'item-mobile',
          itemName: 'Laser Proyektor',
          itemCode: 'LSR-001',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: DateTime(2026, 11, 30, 8),
          dueAt: DateTime(2026, 11, 30, 10),
          createdAt: DateTime(2026, 11, 30, 8),
          returnedAt: DateTime(2026, 11, 30, 9),
          status: 'returned',
          note: '',
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('WIB'), findsOneWidget);
    expect(find.byTooltip('Gunakan mode gelap'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Tooltip &&
            (widget.message?.startsWith('Notifikasi') ?? false),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Keluar Portal'), findsOneWidget);
    expect(find.text('PORTAL ADMINISTRATOR'), findsNothing);
    expect(tester.takeException(), isNull);

    for (final destination in [
      'Beranda',
      'Kelola Barang',
      'Pinjaman',
      'Akun',
      'Profil',
    ]) {
      await tester.tap(find.byKey(ValueKey('dashboard-nav-$destination')));
      if (destination == 'Beranda') {
        await tester.pump(const Duration(milliseconds: 100));
      } else {
        await tester.pumpAndSettle();
      }
      if (destination == 'Kelola Barang') {
        void expectFilterTextContrast() {
          for (final (key, label) in [
            (
              const ValueKey('admin-inventory-category-filter'),
              'Semua kategori',
            ),
            (
              const ValueKey('admin-inventory-condition-filter'),
              'Semua kondisi',
            ),
          ]) {
            final filter = find.byKey(key);
            final dropdown = tester.widget<DropdownButton<String>>(
              find.descendant(
                of: filter,
                matching: find.byType(DropdownButton<String>),
              ),
            );
            final colors = Theme.of(tester.element(filter)).colorScheme;
            expect(dropdown.style?.color, colors.onSurface);
            expect(
              find.descendant(of: filter, matching: find.text(label)),
              findsOneWidget,
            );
          }
        }

        expectFilterTextContrast();
        final summaryRects = [
          for (final label in ['Jenis barang', 'Jumlah unit', 'Unit tersedia'])
            tester.getRect(
              find.byKey(ValueKey('admin-inventory-summary-$label')),
            ),
        ];
        expect(summaryRects[0].top, summaryRects[1].top);
        expect(summaryRects[1].top, summaryRects[2].top);
        expect(summaryRects[1].width, closeTo(summaryRects[0].width, 0.1));
        expect(summaryRects[2].width, closeTo(summaryRects[0].width, 0.1));
        for (final key in [
          const ValueKey('admin-inventory-category-filter'),
          const ValueKey('admin-inventory-condition-filter'),
        ]) {
          final rect = tester.getRect(find.byKey(key));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
          expect(rect.width, lessThan(200));
        }
        final categoryFilter = tester.getRect(
          find.byKey(const ValueKey('admin-inventory-category-filter')),
        );
        final conditionFilter = tester.getRect(
          find.byKey(const ValueKey('admin-inventory-condition-filter')),
        );
        expect(conditionFilter.top, closeTo(categoryFilter.top, 1));
        expect(conditionFilter.left, greaterThan(categoryFilter.right));
        await tester.tap(find.byTooltip('Gunakan mode gelap'));
        await tester.pumpAndSettle();
        expectFilterTextContrast();
      } else if (destination == 'Pinjaman') {
        expect(
          find.byKey(const ValueKey('loan-history-status-filter')),
          findsOneWidget,
        );
        final summaryRects = [
          for (final label in [
            'menunggu',
            'dipinjam',
            'dikembalikan',
            'ditolak',
          ])
            tester.getRect(find.byKey(ValueKey('loan-summary-$label'))),
        ];
        expect(summaryRects[0].top, summaryRects[1].top);
        expect(summaryRects[2].top, summaryRects[3].top);
        expect(summaryRects[2].top, greaterThan(summaryRects[0].top));
        expect(summaryRects[0].width, summaryRects[1].width);
      }
      expect(tester.takeException(), isNull, reason: destination);
    }
  });

  testWidgets('Mobile dashboard omits section header for every role', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const accounts = [
      (
        role: 'Administrator',
        name: 'Admin TU FTI',
        email: 'admin@unhasy.ac.id',
        password: 'admin123',
        portalTitle: 'PORTAL ADMINISTRATOR',
        accessLabel: 'Akses Admin Aktif',
      ),
      (
        role: 'Mahasiswa',
        name: 'Mahasiswa FTI',
        email: 'mahasiswa@unhasy.ac.id',
        password: 'mhs12345',
        portalTitle: 'PORTAL MAHASISWA',
        accessLabel: 'Akses Mahasiswa Aktif',
      ),
      (
        role: 'Dosen',
        name: 'Dosen FTI',
        email: 'dosen@unhasy.ac.id',
        password: 'dosen12345',
        portalTitle: 'PORTAL DOSEN',
        accessLabel: 'Akses Dosen Aktif',
      ),
    ];

    for (final account in accounts) {
      await tester.pumpWidget(
        SiPinjamApp(
          key: ValueKey(account.role),
          portalPage: PortalPage(backend: _FakeBackend()),
        ),
      );
      await _openPortal(tester);
      await tester.ensureVisible(find.text(account.role).first);
      await tester.tap(find.text(account.role).first);
      await tester.enterText(find.byType(TextField).at(0), account.email);
      await tester.enterText(find.byType(TextField).at(1), account.password);
      await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
      await tester.tap(find.byKey(const ValueKey('auth-submit')));
      await tester.pumpAndSettle();

      final greeting = 'Halo, ${account.name}! Selamat Datang.';
      expect(
        find.byKey(const ValueKey('dashboard-welcome-greeting')),
        findsOneWidget,
      );
      expect(find.text(greeting), findsWidgets);
      expect(find.text(account.portalTitle), findsNothing);
      expect(find.text('BERANDA'), findsNothing);
      expect(find.text(account.accessLabel), findsNothing);
      expect(find.text('Portal Siakad & EdLink'), findsNothing);
      expect(find.textContaining('WIB'), findsOneWidget);
      expect(find.byTooltip('Gunakan mode gelap'), findsOneWidget);
      expect(find.byTooltip('Keluar Portal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Account role tabs stay aligned on a mobile screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _openAdminAccounts(tester, _FakeBackend());

    final tabKeys = [
      const ValueKey('account-tab-mhs'),
      const ValueKey('account-tab-admin'),
      const ValueKey('account-tab-dosen'),
    ];
    final tabRects = [
      for (final key in tabKeys) tester.getRect(find.byKey(key)),
    ];
    expect(tabRects.map((rect) => rect.top).toSet(), hasLength(1));
    final selectorRect = tester.getRect(
      find.byKey(const ValueKey('account-role-selector')),
    );
    final searchRect = tester.getRect(
      find.byKey(const ValueKey('account-search')),
    );
    expect(tabRects.first.left, greaterThanOrEqualTo(selectorRect.left));
    expect(tabRects.last.right, lessThanOrEqualTo(selectorRect.right));
    expect(searchRect.left, greaterThan(selectorRect.right));
    expect((searchRect.center.dy - selectorRect.center.dy).abs(), lessThan(6));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('account-role-selector')),
        matching: find.text('Mahasiswa'),
      ),
      findsNothing,
    );
    expect(find.byTooltip('Administrator'), findsOneWidget);

    for (final entry in [
      (key: tabKeys[1], title: 'Kelola Akun Administrator'),
      (key: tabKeys[2], title: 'Kelola Akun Dosen'),
      (key: tabKeys[0], title: 'Kelola Akun Mahasiswa'),
    ]) {
      await tester.ensureVisible(find.byKey(entry.key));
      await tester.tap(find.byKey(entry.key));
      await tester.pumpAndSettle();
      expect(find.text(entry.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Student inventory, loans, and profile fit a mobile screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: _FakeBackend())),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Mahasiswa').first);
    await tester.tap(find.text('Mahasiswa').first);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    for (final destination in ['Jelajahi', 'Pinjaman', 'Pindai QR', 'Profil']) {
      await tester.tap(find.byKey(ValueKey('dashboard-nav-$destination')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: destination);
    }
  });

  testWidgets(
    'Student dashboard stays available during account status errors',
    (tester) async {
      final accountActiveUpdates = StreamController<AccountStatus>.broadcast(
        sync: true,
      );
      addTearDown(accountActiveUpdates.close);
      final backend = _FakeBackend(accountActiveUpdates: accountActiveUpdates);
      await tester.pumpWidget(
        SiPinjamApp(portalPage: PortalPage(backend: backend)),
      );
      await tester.pumpAndSettle();
      await _openPortal(tester);
      await tester.ensureVisible(find.text('Mahasiswa').first);
      await tester.tap(find.text('Mahasiswa').first);
      await tester.enterText(
        find.byType(TextField).at(0),
        'mahasiswa@unhasy.ac.id',
      );
      await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
      await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
      await tester.tap(find.byKey(const ValueKey('auth-submit')));
      await tester.pumpAndSettle();

      accountActiveUpdates.addError(
        StateError('Koneksi ke Laravel API melewati batas waktu.'),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('account-status-warning')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('disabled-account-exit')), findsNothing);
      expect(
        find.byKey(const ValueKey('dashboard-nav-Beranda')),
        findsOneWidget,
      );

      accountActiveUpdates.add(const AccountStatus(isActive: true));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('account-status-warning')),
        findsNothing,
      );

      const deactivationReason =
          'Akun dibatasi sementara untuk verifikasi data akademik.';
      accountActiveUpdates.add(
        const AccountStatus(
          isActive: false,
          deactivationReason: deactivationReason,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(deactivationReason), findsOneWidget);
      expect(
        find.byKey(const ValueKey('disabled-account-logout')),
        findsOneWidget,
      );

      accountActiveUpdates.add(const AccountStatus(isActive: true));
      await tester.pumpAndSettle();
      expect(find.text(deactivationReason), findsNothing);
      expect(
        find.byKey(const ValueKey('disabled-account-logout')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('dashboard-nav-Beranda')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Administrator approves a loan and displays a one-time QR', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      loans: [
        LoanRecord(
          id: 'loan-pending',
          uid: 'student-test',
          itemId: 'item-1',
          itemName: 'Proyektor',
          itemCode: 'PRJ-01',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: null,
          dueAt: null,
          createdAt: DateTime.now(),
          returnedAt: null,
          status: 'pending',
          note: '',
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Setujui & tampilkan QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(backend.approvedLoanId, 'loan-pending');
    expect(find.textContaining('QR berlaku 15 menit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Return inspection is shared with the student loan history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final activeLoan = LoanRecord(
      id: 'loan-active',
      uid: 'student-test',
      itemId: 'item-1',
      itemName: 'Kamera',
      itemCode: 'CAM-01',
      borrowerName: 'Mahasiswa FTI',
      nim: '001',
      prodi: 'Teknik Informatika',
      startedAt: DateTime.now().subtract(const Duration(minutes: 30)),
      dueAt: DateTime.now().add(const Duration(minutes: 30)),
      createdAt: DateTime.now().subtract(const Duration(minutes: 30)),
      returnedAt: null,
      status: 'active',
      note: '',
    );
    final adminBackend = _FakeBackend(loans: [activeLoan]);

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: adminBackend)),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-return-action')));
    await tester.pumpAndSettle();

    expect(find.text('Pemeriksaan pengembalian'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('loan-return-condition-perlu_perbaikan')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('loan-return-inspection-note')),
      'Kabel perlu diperiksa sebelum dipakai kembali.',
    );
    await tester.tap(find.byKey(const ValueKey('loan-return-confirm')));
    await tester.pumpAndSettle();

    expect(adminBackend.returnedLoanInspections['loan-active'], (
      'perlu_perbaikan',
      'Kabel perlu diperiksa sebelum dipakai kembali.',
    ));

    final returnedLoan = LoanRecord.fromDocument({
      'id': activeLoan.id,
      'user_id': activeLoan.uid,
      'item_id': activeLoan.itemId,
      'item_name': activeLoan.itemName,
      'item_code': activeLoan.itemCode,
      'borrower_name': activeLoan.borrowerName,
      'nim': activeLoan.nim,
      'prodi': activeLoan.prodi,
      'status': 'returned',
      'returned_at': DateTime.now().toIso8601String(),
      'returned_condition_status': 'perlu_perbaikan',
      'return_inspection_note':
          'Kabel perlu diperiksa sebelum dipakai kembali.',
    });
    final studentBackend = _FakeBackend(loans: [returnedLoan]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: studentBackend)),
    );
    await _openPortal(tester);
    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'mhs12345');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pumpAndSettle();

    expect(find.text('Kondisi setelah digunakan'), findsOneWidget);
    expect(find.text('Perlu perbaikan'), findsOneWidget);
    expect(
      find.text('Kabel perlu diperiksa sebelum dipakai kembali.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator can safely delete returned loan history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend(
      loans: [
        LoanRecord(
          id: 'loan-returned',
          uid: 'student-test',
          itemId: 'item-1',
          itemName: 'Proyektor',
          itemCode: 'PRJ-01',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: DateTime.now().subtract(const Duration(hours: 1)),
          dueAt: DateTime.now().add(const Duration(hours: 1)),
          createdAt: DateTime.now().subtract(const Duration(hours: 1)),
          returnedAt: DateTime.now(),
          status: 'returned',
          note: '',
        ),
        LoanRecord(
          id: 'loan-active',
          uid: 'student-test',
          itemId: 'item-2',
          itemName: 'Kamera',
          itemCode: 'CAM-02',
          borrowerName: 'Mahasiswa FTI',
          nim: '001',
          prodi: 'Teknik Informatika',
          startedAt: DateTime.now(),
          dueAt: DateTime.now().add(const Duration(hours: 1)),
          createdAt: DateTime.now(),
          returnedAt: null,
          status: 'active',
          note: '',
        ),
      ],
    );

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await _openPortal(tester);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Pinjaman')));
    await tester.pumpAndSettle();

    expect(find.text('mahasiswa@unhasy.ac.id'), findsWidgets);
    expect(find.textContaining('Dikembalikan ·'), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-delete-action')), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('loan-delete-action')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus riwayat pinjaman?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('loan-delete-cancel')));
    await tester.pumpAndSettle();
    expect(backend.deletedLoanIds, isEmpty);

    await tester.tap(find.byKey(const ValueKey('loan-delete-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-delete-confirm')));
    await tester.pumpAndSettle();
    expect(backend.deletedLoanIds, ['loan-returned']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Administrator can deactivate a student account safely', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Akun')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Akun')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Nonaktifkan akun'));
    await tester.tap(find.byTooltip('Nonaktifkan akun'));
    await tester.pumpAndSettle();
    expect(find.text('Nonaktifkan akun?'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('confirm-account-status-change')),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-deactivation-reason')),
      'Akun perlu diverifikasi oleh bagian akademik.',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('account-deactivation-reason')),
          )
          .controller
          ?.text,
      'Akun perlu diverifikasi oleh bagian akademik.',
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('confirm-account-status-change')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('confirm-account-status-change')),
    );
    await tester.tap(
      find.byKey(const ValueKey('confirm-account-status-change')),
    );
    await tester.pumpAndSettle();
    expect(backend.updatedAccountUid, 'student-test');
    expect(backend.updatedAccountActive, isFalse);
    expect(
      backend.updatedAccountReason,
      'Akun perlu diverifikasi oleh bagian akademik.',
    );
  });

  testWidgets('Administrator can permanently delete a student account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    final accountsNavigation = find.byKey(const ValueKey('dashboard-nav-Akun'));
    await tester.ensureVisible(accountsNavigation.first);
    await tester.tap(accountsNavigation.first);
    await tester.pumpAndSettle();

    final deleteButton = find.byKey(
      const ValueKey('delete-student-account-student-test'),
    );
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text('Hapus akun mahasiswa?'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('delete-account-confirm-email')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('confirm-delete-account')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('confirm-delete-account')),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.byKey(const ValueKey('delete-account-confirm-email')),
      'mahasiswa@unhasy.ac.id',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-delete-account')));
    await tester.pumpAndSettle();

    expect(backend.deletedAccountUid, 'student-test');
  });

  testWidgets('Create account dialog is wide and orderly on desktop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await _openAdminAccounts(tester, backend);
    await tester.ensureVisible(
      find.byKey(const ValueKey('create-user-account')),
    );
    await tester.tap(find.byKey(const ValueKey('create-user-account')));
    await tester.pumpAndSettle();

    final dialogRect = tester.getRect(find.byType(Dialog));
    final createRect = tester.getRect(
      find.byKey(const ValueKey('provision-submit')),
    );
    final cancelRect = tester.getRect(
      find.byKey(const ValueKey('provision-cancel')),
    );
    expect(dialogRect.width, greaterThanOrEqualTo(500));
    expect(dialogRect.left, greaterThanOrEqualTo(0));
    expect(dialogRect.right, lessThanOrEqualTo(1440));
    expect(createRect.top, cancelRect.top);
    expect(
      find.text('Buat akun Mahasiswa, Dosen, atau Administrator.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'Mahasiswa Baru',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-email')),
      'baru@unhasy.ac.id',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-password')),
      'password123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('provision-submit')));
    await tester.tap(find.byKey(const ValueKey('provision-submit')));
    await tester.pumpAndSettle();

    expect(backend.provisionedName, 'Mahasiswa Baru');
    expect(backend.provisionedEmail, 'baru@unhasy.ac.id');
    expect(backend.provisionedRole, 'mhs');
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('Create account dialog fits a mobile screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await _openAdminAccounts(tester, backend);
    await tester.ensureVisible(
      find.byKey(const ValueKey('create-user-account')),
    );
    await tester.tap(find.byKey(const ValueKey('create-user-account')));
    await tester.pumpAndSettle();

    final dialogRect = tester.getRect(find.byType(Dialog));
    final createRect = tester.getRect(
      find.byKey(const ValueKey('provision-submit')),
    );
    final cancelRect = tester.getRect(
      find.byKey(const ValueKey('provision-cancel')),
    );
    expect(dialogRect.left, greaterThanOrEqualTo(0));
    expect(dialogRect.right, lessThanOrEqualTo(390));
    expect(dialogRect.width, greaterThanOrEqualTo(340));
    expect(createRect.top, lessThan(cancelRect.top));
    expect(find.byKey(const ValueKey('provision-role')), findsOneWidget);
    final roleLabelRect = tester.getRect(find.text('Jenis akun'));
    final roleFieldRect = tester.getRect(
      find.byKey(const ValueKey('provision-role')),
    );
    expect(roleLabelRect.bottom, lessThan(roleFieldRect.top));
    expect(roleFieldRect.top - roleLabelRect.bottom, greaterThanOrEqualTo(4));
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'Mahasiswa Baru',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-email')),
      'baru@unhasy.ac.id',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-password')),
      'password123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('provision-submit')));
    await tester.tap(find.byKey(const ValueKey('provision-submit')));
    await tester.pumpAndSettle();

    expect(backend.provisionedRole, 'mhs');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create account dialog can assign administrator role', (
    tester,
  ) async {
    final backend = _FakeBackend();

    await _openAdminAccounts(tester, backend);
    await tester.ensureVisible(
      find.byKey(const ValueKey('create-user-account')),
    );
    await tester.tap(find.byKey(const ValueKey('create-user-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('provision-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrator').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'Administrator Baru',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-email')),
      'admin.baru@unhasy.ac.id',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-password')),
      'password123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('provision-submit')));
    await tester.tap(find.byKey(const ValueKey('provision-submit')));
    await tester.pumpAndSettle();

    expect(backend.provisionedRole, 'admin');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create account dialog can assign lecturer role', (tester) async {
    final backend = _FakeBackend();

    await _openAdminAccounts(tester, backend);
    await tester.ensureVisible(
      find.byKey(const ValueKey('create-user-account')),
    );
    await tester.tap(find.byKey(const ValueKey('create-user-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('provision-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dosen').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'Dosen Baru',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-email')),
      'dosen.baru@unhasy.ac.id',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-password')),
      'password123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('provision-submit')));
    await tester.tap(find.byKey(const ValueKey('provision-submit')));
    await tester.pumpAndSettle();

    expect(backend.provisionedName, 'Dosen Baru');
    expect(backend.provisionedEmail, 'dosen.baru@unhasy.ac.id');
    expect(backend.provisionedRole, 'dosen');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Font scaling updates live and saves the selected percentage', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('profile-settings')));
    await tester.tap(find.byKey(const ValueKey('profile-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Tampilan aplikasi'), findsOneWidget);
    expect(find.text('Notifikasi & jam'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('appearance-font-choice')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('appearance-clock-background')),
      findsOneWidget,
    );
    expect(find.byType(Switch), findsNWidgets(3));
    final deadlineTile = find.byKey(
      const ValueKey('appearance-deadline-notifications'),
    );
    final deadlineSwitch = find.descendant(
      of: deadlineTile,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(deadlineTile);
    await tester.tap(deadlineSwitch);
    await tester.pump();
    expect(tester.widget<Switch>(deadlineSwitch).value, isFalse);
    await tester.pumpAndSettle();
    expect(backend.savedDisplayPreferences?['notificationsEnabled'], isFalse);

    final clockTile = find.byKey(const ValueKey('appearance-clock-visible'));
    var clockSwitch = find.descendant(
      of: clockTile,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(clockTile);
    await tester.tap(clockSwitch);
    await tester.pump();
    expect(tester.widget<Switch>(clockSwitch).value, isFalse);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('appearance-clock-background')),
      findsNothing,
    );
    expect(backend.savedDisplayPreferences?['clockVisible'], isFalse);

    await tester.tap(clockSwitch);
    await tester.pumpAndSettle();
    clockSwitch = find.descendant(of: clockTile, matching: find.byType(Switch));
    expect(tester.widget<Switch>(clockSwitch).value, isTrue);
    expect(
      find.byKey(const ValueKey('appearance-clock-background')),
      findsOneWidget,
    );

    final scaleSlider = find.byType(Slider).first;
    await tester.ensureVisible(scaleSlider);
    await tester.drag(scaleSlider, const Offset(500, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('150%'), findsOneWidget);
    expect(backend.savedDisplayPreferences?['fontScale'], 1.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Appearance settings stay tidy on a phone-sized screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _FakeBackend();

    await tester.pumpWidget(
      SiPinjamApp(portalPage: PortalPage(backend: backend)),
    );
    await tester.pumpAndSettle();
    await _openPortal(tester);
    await tester.ensureVisible(find.text('Administrator').first);
    await tester.tap(find.text('Administrator').first);
    await tester.enterText(find.byType(TextField).at(0), 'admin@unhasy.ac.id');
    await tester.enterText(find.byType(TextField).at(1), 'admin123');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('dashboard-nav-Profil')),
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-Profil')));
    await tester.pumpAndSettle();
    expect(find.text('Profil Pengguna'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1400));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('profile-settings')));
    await tester.tap(find.byKey(const ValueKey('profile-settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tampilan aplikasi'));
    await tester.pumpAndSettle();

    final card = tester.getRect(find.text('Tampilan aplikasi'));
    expect(card.left, greaterThanOrEqualTo(0));
    expect(card.right, lessThanOrEqualTo(390));
    expect(find.text('Tampilan'), findsOneWidget);
    expect(find.text('Notifikasi & jam'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('appearance-font-choice')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Tutup pengaturan'));
    await tester.pumpAndSettle();

    const packageInfoChannel = MethodChannel(
      'dev.fluttercommunity.plus/package_info',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(packageInfoChannel, (_) async {
      return {
        'appName': 'SiPinjam FTI',
        'packageName': 'inventoryfti',
        'version': '1.0.5',
        'buildNumber': '6',
        'buildSignature': '',
        'installerStore': null,
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(packageInfoChannel, null),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('profile-about')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-about')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Tentang SiPinjam FTI'), findsWidgets);
    expect(find.textContaining('M. Jamil Salam Alfaris'), findsOneWidget);
    expect(find.text('Versi 1.0.5 (${DateTime.now().year})'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'icon-images/logo-sipinjam-ikon.png',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _FakeBackend implements AccountBackend {
  _FakeBackend({
    this.schoolEmailVerified = true,
    this.githubAuthCallback = false,
    this.pendingPasswordRecovery = false,
    this.recoveryAdministrator = false,
    this.studentActive = true,
    this.deactivationReason = '',
    this.accountLoadError,
    this.profilePhotoPath = '',
    this.adminPhotoPath = '',
    this.profileKtmPath = '',
    this.loadProfileImageBytes = false,
    this.profileSaveError = false,
    this.inventory = const [],
    this.loans = const [],
    this.adminLastSeenAt,
    this.offlineAdminLastSeenAt,
    this.studentLastSeenAt,
    this.offlineStudentLastSeenAt,
    this.profileUpdates,
    this.accountActiveUpdates,
  }) {
    if (pendingPasswordRecovery) {
      _sessionAccount = recoveryAdministrator ? _admin : _student;
    }
  }

  bool schoolEmailVerified;
  final bool githubAuthCallback;
  bool pendingPasswordRecovery;
  final bool recoveryAdministrator;
  bool studentActive;
  String deactivationReason;
  bool activationNoticePending = false;
  final Object? accountLoadError;
  final String profilePhotoPath;
  final String adminPhotoPath;
  final String profileKtmPath;
  final bool loadProfileImageBytes;
  final bool profileSaveError;
  final List<InventoryRecord> inventory;
  final List<LoanRecord> loans;
  final DateTime? adminLastSeenAt;
  final DateTime? offlineAdminLastSeenAt;
  final DateTime? studentLastSeenAt;
  final DateTime? offlineStudentLastSeenAt;
  final StreamController<List<LocalAccount>>? profileUpdates;
  final StreamController<AccountStatus>? accountActiveUpdates;
  final _authState = StreamController<void>.broadcast();
  final _passwordRecovery = StreamController<void>.broadcast();
  final _schoolEmailChanges = StreamController<bool>.broadcast();
  final _studentActiveChanges = StreamController<AccountStatus>.broadcast();
  LocalAccount? _sessionAccount;
  String? updatedPassword;
  int signOutCalls = 0;
  int presenceUpdates = 0;
  String? requestedSchoolEmail;
  Object? schoolEmailVerificationError;
  String? requestedPasswordResetEmail;
  Object? passwordResetError;
  Map<String, dynamic>? savedProfileFields;
  Map<String, dynamic>? savedDisplayPreferences;
  String? deletedProfileImage;
  final uploadedProfileImages = <String>[];
  String? approvedLoanId;
  final deletedLoanIds = <String>[];
  final returnedLoanInspections = <String, (String, String)>{};
  String? updatedAccountUid;
  bool? updatedAccountActive;
  String? updatedAccountReason;
  String? updatedStudentProgram;
  String? updatedStudentYear;
  String? updatedStudentClass;
  String? savedStudentOptionKind;
  String? savedStudentOptionValue;
  String? deletedAccountUid;
  String? updatedLecturerNidn;
  String? updatedLecturerNip;
  String? provisionedName;
  String? provisionedEmail;
  String? provisionedRole;
  final deactivatedInventoryIds = <String>[];
  final updatedInventory = <InventoryRecord>[];

  void emitPasswordRecovery() {
    _sessionAccount = _student;
    _passwordRecovery.add(null);
  }

  void verifySchoolEmail() {
    schoolEmailVerified = true;
    _schoolEmailChanges.add(true);
  }

  static const _admin = LocalAccount(
    uid: 'admin-test',
    name: 'Admin TU FTI',
    email: 'admin@unhasy.ac.id',
    role: 'admin',
  );
  static const _student = LocalAccount(
    uid: 'student-test',
    name: 'Mahasiswa FTI',
    email: 'mahasiswa@unhasy.ac.id',
    role: 'mhs',
  );
  static const _lecturer = LocalAccount(
    uid: 'lecturer-test',
    name: 'Dosen FTI',
    email: 'dosen@unhasy.ac.id',
    role: 'dosen',
    nidn: '01234567',
    nip: '198001012010011001',
  );

  List<LocalAccount> get profileSnapshot => [
    LocalAccount(
      uid: _admin.uid,
      name: _admin.name,
      email: _admin.email,
      role: _admin.role,
      lastSeenAt: adminLastSeenAt,
      photoPath: adminPhotoPath,
    ),
    LocalAccount(
      uid: 'admin-offline',
      name: 'Admin Offline',
      email: 'offline@unhasy.ac.id',
      role: 'admin',
      lastSeenAt: offlineAdminLastSeenAt,
    ),
    LocalAccount(
      uid: _student.uid,
      name: _student.name,
      email: _student.email,
      role: _student.role,
      lastSeenAt: studentLastSeenAt,
      photoPath: profilePhotoPath,
      isActive: studentActive,
      deactivationReason: deactivationReason,
    ),
    _lecturer,
    if (offlineStudentLastSeenAt != null)
      LocalAccount(
        uid: 'student-offline',
        name: 'Mahasiswa Offline',
        email: 'offline-student@unhasy.ac.id',
        role: 'mhs',
        lastSeenAt: offlineStudentLastSeenAt,
      ),
  ];

  @override
  Future<LocalAccount?> currentAccount() async {
    if (accountLoadError case final error?) throw error;
    return _sessionAccount;
  }

  @override
  Future<bool> restorePendingPasswordRecovery() async {
    if (!pendingPasswordRecovery || _sessionAccount == null) return false;
    pendingPasswordRecovery = false;
    return true;
  }

  @override
  Future<bool> handlePasswordRecoveryLink(Uri uri) async => false;

  @override
  Stream<void> watchAuthState() => _authState.stream;

  @override
  Future<LocalAccount> signIn(
    String email,
    String password,
    String role,
  ) async {
    final account = email == _admin.email && password == 'admin123'
        ? _admin
        : email == _student.email && password == 'mhs12345'
        ? _student
        : email == _lecturer.email && password == 'dosen12345'
        ? _lecturer
        : null;
    if (account == null || account.role != role) {
      throw StateError('Akun tidak memiliki akses sebagai role yang dipilih.');
    }
    if (account.role == 'mhs') {
      return LocalAccount(
        uid: account.uid,
        name: account.name,
        email: account.email,
        role: account.role,
        isActive: studentActive,
        deactivationReason: studentActive ? '' : deactivationReason,
        schoolEmail: account.schoolEmail,
        schoolEmailVerified: account.schoolEmailVerified,
      );
    }
    return account;
  }

  @override
  Future<LocalAccount> registerStudent(
    String email,
    String password,
    String name,
  ) async {
    final account = LocalAccount(
      uid: 'student-new',
      name: name,
      email: email,
      role: 'mhs',
    );
    _sessionAccount = account;
    return account;
  }

  @override
  Future<LocalAccount?> signInWithGithub() async {
    if (!githubAuthCallback) return _student;
    Timer(const Duration(milliseconds: 20), () {
      _sessionAccount = _student;
      _authState.add(null);
    });
    return null;
  }

  @override
  Future<LocalAccount?> signInWithGoogle() async {
    return _student;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    requestedPasswordResetEmail = email;
    if (passwordResetError case final error?) throw error;
  }

  @override
  Future<void> updatePassword(String password) async {
    updatedPassword = password;
  }

  @override
  Stream<void> watchPasswordRecovery() => _passwordRecovery.stream;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _sessionAccount = null;
    pendingPasswordRecovery = false;
  }

  @override
  Future<LocalAccount> provisionAccount({
    required String email,
    required String password,
    required String name,
    required String role,
  }) async {
    provisionedName = name;
    provisionedEmail = email;
    provisionedRole = role;
    return LocalAccount(uid: 'created', name: name, email: email, role: role);
  }

  @override
  Future<void> setAccountActive(
    String uid,
    bool active, {
    String reason = '',
  }) async {
    updatedAccountUid = uid;
    updatedAccountActive = active;
    updatedAccountReason = reason;
    if (active && !studentActive) activationNoticePending = true;
    studentActive = active;
    deactivationReason = active ? '' : reason;
    _studentActiveChanges.add(
      AccountStatus(isActive: active, deactivationReason: deactivationReason),
    );
  }

  @override
  Stream<AccountStatus> watchAccountStatus(String uid) async* {
    yield AccountStatus(
      isActive: studentActive,
      deactivationReason: deactivationReason,
    );
    yield* (accountActiveUpdates ?? _studentActiveChanges).stream;
  }

  @override
  Future<bool> consumeActivationNotice() async {
    final pending = activationNoticePending;
    activationNoticePending = false;
    return pending;
  }

  @override
  Future<Map<String, List<StudentProfileOption>>>
  loadStudentProfileOptions() async => {
    'prodi': [
      const StudentProfileOption(
        id: 'prodi-ti',
        kind: 'prodi',
        value: 'Teknik Informatika',
        isActive: true,
      ),
    ],
    'angkatan': [
      const StudentProfileOption(
        id: 'angkatan-2024',
        kind: 'angkatan',
        value: '2024',
        isActive: true,
      ),
    ],
    'kelas': [
      const StudentProfileOption(
        id: 'kelas-a',
        kind: 'kelas',
        value: '1124B',
        isActive: true,
      ),
    ],
  };

  @override
  Future<void> saveStudentProfileOption({
    String? id,
    required String kind,
    required String value,
  }) async {
    savedStudentOptionKind = kind;
    savedStudentOptionValue = value;
  }

  @override
  Future<void> deactivateStudentProfileOption(String id) async {}

  @override
  Future<void> updateStudentAcademicProfile({
    required String uid,
    required String prodi,
    required String angkatan,
    required String kelas,
  }) async {
    updatedAccountUid = uid;
    updatedStudentProgram = prodi;
    updatedStudentYear = angkatan;
    updatedStudentClass = kelas;
  }

  @override
  Future<void> updateLecturerIdentifiers({
    required String uid,
    required String nidn,
    required String nip,
  }) async {
    updatedAccountUid = uid;
    updatedLecturerNidn = nidn;
    updatedLecturerNip = nip;
  }

  @override
  Future<String?> deleteManagedAccount(String uid) async {
    deletedAccountUid = uid;
    return null;
  }

  @override
  Stream<List<LocalAccount>> watchProfiles() {
    final updates = profileUpdates;
    if (updates == null) return Stream.value(profileSnapshot);
    return Stream<List<LocalAccount>>.multi((controller) {
      controller.add(profileSnapshot);
      final subscription = updates.stream.listen(
        controller.add,
        onError: (Object error, StackTrace stackTrace) {
          controller.addError(error, stackTrace);
        },
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> recordPresence() async {
    presenceUpdates++;
  }

  @override
  Stream<List<InventoryRecord>> watchInventory() => Stream.value(inventory);

  @override
  Future<void> createInventory(InventoryRecord item) async {}

  @override
  Future<void> updateInventory(InventoryRecord item) async {
    updatedInventory.add(item);
  }

  @override
  Future<void> deactivateInventory(String itemId) async {
    deactivatedInventoryIds.add(itemId);
  }

  @override
  Future<String> uploadInventoryImage(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async => 'https://storage.example/inventory/test.jpg';

  @override
  Future<void> deleteInventoryImage(String imageUrl) async {}

  @override
  Future<String> getInventoryQrToken(String itemId) async =>
      'test-inventory-token';

  @override
  Future<void> requestLoan(
    InventoryRecord item,
    String qrToken, {
    required DateTime useDate,
    required DateTime returnDate,
  }) async {}

  @override
  Stream<List<LoanRecord>> watchLoans(LocalAccount account) =>
      Stream.value(loans);

  @override
  Future<void> markLoanReturned(
    String loanId, {
    required String conditionStatus,
    required String inspectionNote,
  }) async {
    returnedLoanInspections[loanId] = (conditionStatus, inspectionNote);
  }

  @override
  Future<void> deleteLoanRecord(String loanId) async {
    deletedLoanIds.add(loanId);
  }

  @override
  Future<void> updateLoanNote(String loanId, String note) async {}

  @override
  Future<String> approveLoan(String loanId) async {
    approvedLoanId = loanId;
    return 'test-loan-token';
  }

  @override
  Future<String> getLoanQrToken(String loanId) async => 'test-loan-token';

  @override
  Future<void> confirmLoanQr(String token) async {}

  @override
  Future<void> rejectLoan(String loanId) async {}

  @override
  Future<Map<String, dynamic>> loadProfile(String uid) async => {
    'email': _student.email,
    'name': uid == _lecturer.uid ? _lecturer.name : 'Mahasiswa FTI',
    'nim': '001',
    'nidn': _lecturer.nidn,
    'nip': _lecturer.nip,
    'prodi': 'Teknik Informatika',
    'angkatan': '2024',
    'kelas': '1124B',
    'alamat': 'Jombang',
    'school_email_verified': schoolEmailVerified,
    'school_email': schoolEmailVerified ? 'mahasiswa@mhs.unhasy.ac.id' : null,
    'pending_school_email': null,
    'photoUrl': profilePhotoPath,
    'ktmUrl': profileKtmPath,
    'photo_path': profilePhotoPath,
    'ktm_path': profileKtmPath,
    'role': uid == _lecturer.uid ? 'dosen' : 'mhs',
    'deactivation_reason': uid == _student.uid ? deactivationReason : '',
    ...?savedProfileFields,
  };

  @override
  Future<void> saveDisplayPreferences(
    String uid,
    Map<String, dynamic> preferences,
  ) async {
    savedDisplayPreferences = preferences;
  }

  @override
  Future<void> saveProfile(String uid, Map<String, dynamic> fields) async {
    if (profileSaveError) {
      throw StateError('Database belum mengonfirmasi pembaruan.');
    }
    savedProfileFields = fields;
  }

  @override
  Future<bool> hasVerifiedSchoolEmail(String uid) async => schoolEmailVerified;

  @override
  Stream<bool> watchVerifiedSchoolEmail(String uid) =>
      Stream<bool>.multi((controller) {
        controller.add(schoolEmailVerified);
        final subscription = _schoolEmailChanges.stream.listen(
          controller.add,
          onError: controller.addError,
        );
        controller.onCancel = subscription.cancel;
      });

  @override
  Future<void> requestSchoolEmailVerification(String email) async {
    requestedSchoolEmail = email;
    if (schoolEmailVerificationError case final error?) throw error;
  }

  @override
  Future<String> uploadProfileImage(
    String uid,
    String kind,
    Uint8List bytes,
  ) async {
    final path = '$uid/$kind-${uploadedProfileImages.length}.jpg';
    uploadedProfileImages.add(path);
    return path;
  }

  @override
  Future<void> deleteProfileImage(String path) async {
    deletedProfileImage = path;
  }

  @override
  Future<Uint8List?> loadProfileImage(String path) async {
    if (!loadProfileImageBytes || path.isEmpty) return null;
    return Uint8List.fromList([
      137,
      80,
      78,
      71,
      13,
      10,
      26,
      10,
      0,
      0,
      0,
      13,
      73,
      72,
      68,
      82,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      1,
      8,
      6,
      0,
      0,
      0,
      31,
      21,
      196,
      137,
      0,
      0,
      0,
      11,
      73,
      68,
      65,
      84,
      120,
      156,
      99,
      96,
      0,
      2,
      0,
      0,
      5,
      0,
      1,
      167,
      90,
      81,
      75,
      0,
      0,
      0,
      0,
      73,
      69,
      78,
      68,
      174,
      66,
      96,
      130,
    ]);
  }
}
