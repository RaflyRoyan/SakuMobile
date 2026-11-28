import 'package:flutter/material.dart';

import '../app.dart';
import '../state/app_scope.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/async_view.dart';

/// Resumes a stored session, then routes to home or login.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final ok = await context.session.restore();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(ok ? Routes.home : Routes.login);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Same dark backdrop as the native launch screen (#070B14) in both
    // themes, so the hand-off from the native splash is seamless.
    const c = SakuPalette.dark;
    Widget ring(double size, double alpha) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.mint.withValues(alpha: alpha))),
        );
    return Scaffold(
      backgroundColor: c.background,
      body: _error != null
          ? ColoredBox(color: AppColors.background, child: ErrorState(message: errorMessage(_error!), onRetry: _start))
          : Stack(alignment: Alignment.center, children: [
              Container(
                width: 460,
                height: 460,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [c.primary.withValues(alpha: 0.38), c.primary.withValues(alpha: 0)]),
                ),
              ),
              ring(260, 0.16),
              ring(180, 0.24),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/logo/saku_logo.png', width: 96, height: 96, semanticLabel: 'Logo Saku'),
                  const SizedBox(height: 18),
                  Text('Saku', style: AppTheme.num(fontSize: 34, fontWeight: FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 4),
                  Text('Dari gajian ke gajian', style: TextStyle(fontSize: 14, color: c.muted)),
                ],
              ),
              Positioned(
                bottom: 64,
                child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.primary)),
              ),
            ]),
    );
  }
}
