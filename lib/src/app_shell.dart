part of '../main.dart';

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
            title: 'SiPinjam FTI',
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
  static const _splashAnimationDuration = Duration(milliseconds: 4800);
  static const _splashDisplayDuration = Duration(milliseconds: 5200);

  late final AnimationController _animationController;
  late final Timer _dismissTimer;
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: _splashAnimationDuration,
    )..forward();
    _dismissTimer = Timer(_splashDisplayDuration, () {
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
              packageInfo: _packageInfo,
            )
          : KeyedSubtree(
              key: const ValueKey('startup-app'),
              child: widget.child,
            ),
    );
  }
}

class _StartupSplash extends StatelessWidget {
  const _StartupSplash({
    required this.controller,
    required this.packageInfo,
    super.key,
  });

  final AnimationController controller;
  final Future<PackageInfo> packageInfo;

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
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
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
                                      offset: Offset(
                                        0,
                                        12 * (1 - progress.value),
                                      ),
                                      child: Transform.scale(
                                        scale: .88 + .12 * progress.value,
                                        child: child,
                                      ),
                                    ),
                                  ),
                                  child: Container(
                                    width: compact ? 116 : 132,
                                    height: compact ? 116 : 132,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(34),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _blueAccent.withValues(
                                            alpha: .23,
                                          ),
                                          blurRadius: 48,
                                          spreadRadius: 4,
                                        ),
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: .22,
                                          ),
                                          blurRadius: 26,
                                          offset: const Offset(0, 14),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(34),
                                      child: Image.asset(
                                        'icon-images/logo-sipinjam-ikon.png',
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.inventory_2_rounded,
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
                                          'SiPinjam FTI',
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
                                            color: Colors.white.withValues(
                                              alpha: .68,
                                            ),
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
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: AnimatedBuilder(
                                          animation: progress,
                                          builder: (context, _) => ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: progress.value,
                                              minHeight: 4,
                                              backgroundColor: Colors.white
                                                  .withValues(alpha: .13),
                                              valueColor:
                                                  const AlwaysStoppedAnimation(
                                                    _blueAccent,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      AnimatedBuilder(
                                        animation: progress,
                                        builder: (context, _) {
                                          final percentage =
                                              (progress.value * 100)
                                                  .ceil()
                                                  .clamp(1, 100);
                                          return SizedBox(
                                            width: 32,
                                            child: Text(
                                              '$percentage%',
                                              key: const ValueKey(
                                                'startup-splash-percentage',
                                              ),
                                              textAlign: TextAlign.end,
                                              style: TextStyle(
                                                color: Colors.white.withValues(
                                                  alpha: .78,
                                                ),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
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
                                      FutureBuilder<PackageInfo>(
                                        future: packageInfo,
                                        builder: (context, snapshot) {
                                          final label = snapshot.hasData
                                              ? 'VERSI ${snapshot.data!.version} '
                                                    '(${DateTime.now().year})'
                                              : snapshot.hasError
                                              ? 'VERSI TIDAK TERSEDIA'
                                              : 'MEMUAT VERSI...';
                                          final version = Text(
                                            label,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: .52,
                                              ),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.2,
                                            ),
                                          );
                                          return snapshot.hasError
                                              ? Tooltip(
                                                  message:
                                                      'Versi aplikasi tidak '
                                                      'dapat dimuat: '
                                                      '${snapshot.error}',
                                                  child: version,
                                                )
                                              : version;
                                        },
                                      ),
                                      const SizedBox(height: 7),
                                      Text.rich(
                                        TextSpan(
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: .56,
                                            ),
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
    (true, 'Lavender') => const Color(0xFF181426),
    (true, 'Forest') => const Color(0xFF0D1B17),
    (true, _) => const Color(0xFF0B1220),
    (false, 'Lavender') => const Color(0xFFF6F4FF),
    (false, 'Forest') => const Color(0xFFF2FBF6),
    _ => const Color(0xFFF3F7FC),
  };
  final colorScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    surface: dark ? const Color(0xFF111827) : Colors.white,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: background,
    fontFamily: fontFamily == null
        ? null
        : GoogleFonts.getFont(fontFamily).fontFamily,
    visualDensity: VisualDensity.standard,
    dividerColor: dark ? const Color(0xFF2A374A) : const Color(0xFFE4EAF2),
    cardTheme: CardThemeData(
      color: colorScheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: dark ? const Color(0xFF2A374A) : const Color(0xFFE4EAF2),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: buttonShape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: buttonShape,
        side: BorderSide(color: colorScheme.outlineVariant),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: buttonShape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF172235) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: colorScheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF344258) : const Color(0xFFE2E8F0),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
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

class _DisplaySettingsScope extends InheritedNotifier<_DisplaySettings> {
  const _DisplaySettingsScope({required this.settings, required super.child})
    : super(notifier: settings);

  final _DisplaySettings settings;

  static _DisplaySettings of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_DisplaySettingsScope>()!
      .settings;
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
                      'Atur LARAVEL_API_URL, SUPABASE_URL, dan '
                      'SUPABASE_PUBLISHABLE_KEY, lalu jalankan kembali aplikasi. '
                      'Akun demo lokal tidak digunakan.',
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
