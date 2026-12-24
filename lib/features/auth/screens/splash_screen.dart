import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:money_mate/core/constants/app_constants.dart';
import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/shared/widgets/app_logo.dart';
import 'package:money_mate/core/theme/system_ui.dart';

/// First screen shown while the saved Firebase session is checked.
/// [AuthNavigator] replaces it with the dashboard or the login screen.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final finance = context.finance;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUi.overlayFor(Brightness.dark),
      child: Scaffold(
        key: const Key('splashScreen'),
        backgroundColor: finance.hero,
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 96),
                const SizedBox(height: Spacing.xl),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: finance.onHero,
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  AppConstants.appTagline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: finance.onHeroMuted,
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
