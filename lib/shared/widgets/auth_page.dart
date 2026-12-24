import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:money_mate/core/theme/app_theme.dart';
import 'package:money_mate/core/theme/system_ui.dart';
import 'package:money_mate/shared/widgets/app_logo.dart';

/// Signed-out pages: the logo and a headline on ink, with the form on a sheet
/// that rises from below and fills the rest of the screen.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.action,
  });

  final String title;
  final Widget subtitle;

  /// Content of the sheet.
  final Widget child;

  /// Top right of the header, e.g. "Sign out".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final finance = context.finance;

    Widget centered(Widget child) => Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: child,
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status bar icons on ink; the sheet follows the theme below.
      value: SystemUi.overlayFor(Brightness.dark).copyWith(
        systemNavigationBarIconBrightness: SystemUi.overlayFor(
          theme.brightness,
        ).systemNavigationBarIconBrightness,
      ),
      child: Scaffold(
        backgroundColor: finance.hero,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.xl,
                    Spacing.xl,
                    Spacing.xl,
                    Spacing.xxl,
                  ),
                  child: centered(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [const AppLogo(size: 60), ?action],
                        ),
                        const SizedBox(height: Spacing.xl),
                        Text(
                          title,
                          style: theme.textTheme.headlineLarge?.copyWith(
                            color: finance.onHero,
                          ),
                        ),
                        const SizedBox(height: Spacing.xs),
                        DefaultTextStyle.merge(
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: finance.onHeroMuted,
                          ),
                          child: subtitle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(Spacing.radiusLg),
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        Spacing.xl,
                        Spacing.xxl,
                        Spacing.xl,
                        Spacing.xl + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: child,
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
    );
  }
}
