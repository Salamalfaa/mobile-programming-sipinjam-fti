part of '../main.dart';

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

    final geometryPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.16),
      size.shortestSide * 0.11,
      geometryPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.16),
      size.shortestSide * 0.17,
      geometryPaint,
    );
    canvas.save();
    canvas.translate(size.width * 0.08, size.height * 0.78);
    canvas.rotate(-math.pi / 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.shortestSide * 0.18,
          height: size.shortestSide * 0.18,
        ),
        Radius.circular(size.shortestSide * 0.025),
      ),
      geometryPaint,
    );
    canvas.restore();

    final dotPaint = Paint()
      ..color = _blueAccent.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;
    for (final point in [
      Offset(size.width * 0.85, size.height * 0.12),
      Offset(size.width * 0.96, size.height * 0.28),
      Offset(size.width * 0.12, size.height * 0.72),
    ]) {
      canvas.drawCircle(point, 2.5, dotPaint);
    }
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth <= 600;
        final stackedLinks = constraints.maxWidth < 300;
        final radius = compact ? 20.0 : 24.0;
        final links = [
          (
            id: 'siakad',
            icon: Icons.school_rounded,
            label: 'Siakad Cloud',
            color: _blueAccent,
            url: 'https://unhasy.siakadcloud.com/gate/login',
            destination: 'Siakad Cloud UNHASY',
          ),
          (
            id: 'edlink',
            icon: Icons.laptop_chromebook_rounded,
            label: 'EdLink SEVIMA',
            color: _emeraldAccent,
            url: 'https://edlink.id/login?r=%2Fclasses&sso_attempt=1',
            destination: 'EdLink SEVIMA',
          ),
          (
            id: 'website',
            icon: Icons.language_rounded,
            label: 'Website FTI',
            color: _purpleAccent,
            url: 'https://fti.unhasy.ac.id/',
            destination: 'Website FTI UNHASY',
          ),
        ];
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F2B48), Color(0xFF1E426D), Color(0xFF0F3B5F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _blueAccent.withValues(alpha: compact ? .32 : .4),
              width: compact ? 1 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: _blueAccent.withValues(alpha: compact ? .1 : .15),
                blurRadius: compact ? 16 : 25,
                spreadRadius: compact ? 0 : 2,
                offset: Offset(0, compact ? 5 : 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: compact ? 6 : 10,
                sigmaY: compact ? 6 : 10,
              ),
              child: Padding(
                padding: EdgeInsets.all(compact ? 15 : 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.start,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 9 : 10,
                            vertical: compact ? 4 : 5,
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
                              SizedBox(width: compact ? 5 : 6),
                              Flexible(
                                child: Text(
                                  'PORTAL AKADEMIK RESMI',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Color(0xFF6EE7B7),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: compact ? 0.7 : 0.8,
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
                    SizedBox(height: compact ? 10 : 12),
                    Text(
                      'Akses Layanan Siakad Cloud, EdLink Daring & FTI UNHASY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 16 : 18,
                        fontWeight: FontWeight.w900,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: compact ? 5 : 6),
                    Text(
                      compact
                          ? 'KRS/KHS lewat Siakad Cloud, kuliah daring via '
                                'EdLink, dan informasi resmi dari FTI UNHASY.'
                          : 'Akses portal SEVIMA Platforms untuk KRS/KHS Nilai, '
                                'EdLink untuk perkuliahan daring, maupun ujian '
                                'UTS dan UAS, dan Website Resmi Fakultas '
                                'Teknologi Informasi UNHASY Tebuireng Jombang.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: compact ? 11 : 12,
                        height: compact ? 1.45 : 1.5,
                      ),
                    ),
                    SizedBox(height: compact ? 12 : 14),
                    if (compact)
                      Row(
                        children: [
                          for (final link in links)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: link.id == links.last.id ? 0 : 6,
                                ),
                                child: _QuickBannerLink(
                                  key: ValueKey('academic-link-${link.id}'),
                                  icon: link.icon,
                                  label: link.label,
                                  color: link.color,
                                  stacked: stackedLinks,
                                  onTap: () => _launchUrlHelper(
                                    context,
                                    link.url,
                                    link.destination,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final link in links)
                            _QuickBannerChip(
                              icon: link.icon,
                              label: link.label,
                              color: link.color,
                              onTap: () => _launchUrlHelper(
                                context,
                                link.url,
                                link.destination,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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

class _QuickBannerLink extends StatelessWidget {
  const _QuickBannerLink({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.stacked,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool stacked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = stacked
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          );
    return Tooltip(
      message: 'Buka $label',
      child: Material(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            height: stacked ? 52 : 42,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: color.withValues(alpha: .35)),
            ),
            child: content,
          ),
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
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 600;
    final narrow = screenWidth < 360;
    final featureCards = Wrap(
      alignment: compact ? WrapAlignment.center : WrapAlignment.start,
      spacing: compact ? 10 : 12,
      runSpacing: compact ? 10 : 12,
      children: [
        _FeatureCard(
          key: const ValueKey('landing-feature-inventory'),
          icon: Icons.inventory_2_rounded,
          title: 'Inventaris Terdata',
          description: compact
              ? 'Lihat barang dan ketersediaannya.'
              : 'Cek daftar barang & ketersediaan secara langsung.',
          width: _featureCardWidth(context, compact),
        ),
        _FeatureCard(
          key: const ValueKey('landing-feature-access'),
          icon: Icons.electric_bolt_rounded,
          title: 'Akses Lengkap',
          description: compact
              ? 'Akses fitur kelola inventaris.'
              : 'Mahasiswa dapat mengakses fitur kelola inventaris.',
          width: _featureCardWidth(context, compact),
        ),
        _FeatureCard(
          key: const ValueKey('landing-feature-official'),
          icon: Icons.verified_rounded,
          title: 'Resmi FTI UNHASY',
          description: compact
              ? 'Ekosistem resmi kampus Tebuireng.'
              : 'Terhubung dengan ekosistem kampus Tebuireng.',
          width: _featureCardWidth(context, compact),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: _blueAccent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: _blueAccent.withValues(alpha: 0.4)),
            ),
            child: Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: compact ? 6 : 8,
              runSpacing: 4,
              children: [
                Icon(
                  Icons.stars_rounded,
                  color: _blueAccent,
                  size: compact ? 15 : 16,
                ),
                Text(
                  'LAYANAN DIGITAL PERLENGKAPAN KAMPUS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _blueAccent,
                    fontSize: compact ? 10 : 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: compact ? 0.35 : 0.6,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 14 : 20),
          Text.rich(
            TextSpan(
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? (narrow ? 28 : 30) : 42,
                height: compact ? 1.12 : 1.1,
                fontWeight: FontWeight.w900,
                letterSpacing: compact ? -1 : -1.5,
              ),
              children: [
                TextSpan(text: 'Pinjam Fasilitas FTI, '),
                TextSpan(
                  text: 'Praktis & Terdata.',
                  style: TextStyle(
                    color: _blueAccent,
                    shadows: [
                      Shadow(color: _blueAccent, blurRadius: compact ? 12 : 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 10 : 16),
          Text(
            compact
                ? 'Ajukan peminjaman dan cek ketersediaan inventaris resmi '
                      'FTI UNHASY dalam satu portal.'
                : 'Portal peminjaman fasilitas dan barang inventaris resmi '
                      'Fakultas Teknologi Informasi UNHASY Tebuireng Jombang. '
                      'Mahasiswa & Admin dapat mengelola peminjaman dalam '
                      'satu tempat.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: compact ? 13 : 15,
              height: compact ? 1.5 : 1.6,
            ),
          ),
          SizedBox(height: compact ? 16 : 28),
          compact
              ? SizedBox(width: double.infinity, child: featureCards)
              : featureCards,
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    super.key,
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
    final compact = MediaQuery.sizeOf(context).width < 600;
    return SizedBox(
      width: width,
      child: Box(
        style: BoxStyler()
            .padding(.all(compact ? 12 : 16))
            .borderRadius(.circular(compact ? 18 : 22))
            .color(Colors.white.withValues(alpha: .08))
            .border(.color(Colors.white.withValues(alpha: .15))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(compact ? 7 : 9),
              decoration: BoxDecoration(
                color: _blueAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(compact ? 12 : 14),
              ),
              child: Icon(icon, color: _blueAccent, size: compact ? 18 : 20),
            ),
            SizedBox(height: compact ? 8 : 12),
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 12 : 13,
              ),
            ),
            SizedBox(height: compact ? 4 : 6),
            Text(
              description,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 10,
                height: compact ? 1.35 : 1.4,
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
  final VoidCallback onPasswordReset;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width <= 600;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      padding: const EdgeInsets.all(1.5),
      key: const ValueKey('auth-card-frame'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: registering
              ? const [_purpleAccent, _cyanGlow, _bluePrimary]
              : const [_bluePrimary, _blueAccent, _cyanGlow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: (registering ? _purpleAccent : _blueAccent).withValues(
              alpha: .22,
            ),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: .16),
            blurRadius: 40,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Box(
        style: BoxStyler()
            .padding(.all(compact ? 20 : 30))
            .borderRadius(.circular(28))
            .color(Colors.white)
            .border(.color(const Color(0xFFE3EAF3))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _MorphingAuthEmblem(registering: registering),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _bluePrimary.withValues(alpha: .07),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: _bluePrimary.withValues(alpha: .12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              registering
                                  ? Icons.person_add_alt_1_rounded
                                  : Icons.verified_user_rounded,
                              color: _bluePrimary,
                              size: 12,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                registering
                                    ? 'AKUN MAHASISWA'
                                    : 'PORTAL AMAN FTI',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _bluePrimary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .7,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, .08),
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
                              registering
                                  ? 'Pendaftaran Mahasiswa'
                                  : 'Selamat Datang',
                              style: TextStyle(
                                color: _navyDark,
                                fontSize: compact ? 19 : 23,
                                height: 1.12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -.5,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              registering
                                  ? 'Buat akun untuk memulai peminjaman.'
                                  : 'Masuk ke SiPinjam FTI UNHASY.',
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                                height: 1.4,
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
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            decoration: const InputDecoration(
                              hintText: 'Masukkan nama sesuai KTM',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      )
                    : Column(
                        key: const ValueKey('login-roles'),
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) => Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final option in const [
                                  (
                                    'admin',
                                    'Administrator',
                                    'Akses administrator',
                                    Icons.shield_rounded,
                                  ),
                                  (
                                    'mhs',
                                    'Mahasiswa',
                                    'Akses mahasiswa',
                                    Icons.school_rounded,
                                  ),
                                  (
                                    'dosen',
                                    'Dosen',
                                    'Akses dosen',
                                    Icons.badge_outlined,
                                  ),
                                ])
                                  SizedBox(
                                    width: (constraints.maxWidth - 10) / 2,
                                    child: _RoleButton(
                                      label: option.$2,
                                      detail: option.$3,
                                      icon: option.$4,
                                      selected: role == option.$1,
                                      onTap: () => onRoleChanged(option.$1),
                                    ),
                                  ),
                              ],
                            ),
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
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                hintText: 'nama@email.com',
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
            ),
            const SizedBox(height: 14),
            const _FieldLabel('Kata Sandi'),
            _AuthPasswordField(
              controller: passwordController,
              registering: registering,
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
      ),
    );
  }
}

class _MorphingAuthEmblem extends StatefulWidget {
  const _MorphingAuthEmblem({required this.registering});

  final bool registering;

  @override
  State<_MorphingAuthEmblem> createState() => _MorphingAuthEmblemState();
}

class _MorphingAuthEmblemState extends State<_MorphingAuthEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _morph;
  Timer? _pauseTimer;
  bool? _reducedMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _morph = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 16),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 24,
      ),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 14),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 24,
      ),
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 22),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion == reducedMotion) return;
    _reducedMotion = reducedMotion;
    _pauseTimer?.cancel();
    if (reducedMotion) {
      _controller.stop();
      _controller.value = 0;
    } else {
      _animateNextCycle();
    }
  }

  void _animateNextCycle() {
    if (!mounted || _reducedMotion != false) return;
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || _reducedMotion != false) return;
      _pauseTimer = Timer(const Duration(seconds: 5), _animateNextCycle);
    });
  }

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 58,
      child: AnimatedBuilder(
        animation: _morph,
        builder: (context, child) {
          final amount = _morph.value;
          final radius = BorderRadius.lerp(
            BorderRadius.circular(17),
            BorderRadius.circular(28),
            amount,
          )!;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .002)
              ..rotateX(-.22 * amount)
              ..rotateY(.34 * amount)
              ..rotateZ(.035 * amount),
            child: Transform.scale(
              scale: 1 + .045 * amount,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_bluePrimary, _cyanGlow, _purpleAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: radius,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .52),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _bluePrimary.withValues(alpha: .2 + amount * .15),
                      blurRadius: 18 + amount * 8,
                      offset: Offset(0, 5 + amount * 4),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(
                            alpha: .28 + amount * .3,
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      widget.registering
                          ? Icons.person_add_alt_1_rounded
                          : Icons.lock_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    Positioned(
                      bottom: 7,
                      left: 8,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AuthPasswordField extends StatefulWidget {
  const _AuthPasswordField({
    required this.controller,
    required this.registering,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool registering;
  final ValueChanged<String> onSubmitted;

  @override
  State<_AuthPasswordField> createState() => _AuthPasswordFieldState();
}

class _AuthPasswordFieldState extends State<_AuthPasswordField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscureText,
      textInputAction: TextInputAction.done,
      autofillHints: [
        widget.registering ? AutofillHints.newPassword : AutofillHints.password,
      ],
      decoration: InputDecoration(
        hintText: widget.registering
            ? 'Minimal 6 karakter'
            : 'Masukkan kata sandi',
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: _obscureText
              ? 'Tampilkan kata sandi'
              : 'Sembunyikan kata sandi',
          onPressed: () => setState(() => _obscureText = !_obscureText),
          icon: Icon(
            _obscureText
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
      onSubmitted: widget.onSubmitted,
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
