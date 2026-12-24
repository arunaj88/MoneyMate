import 'package:flutter/material.dart';

import 'package:money_mate/core/theme/app_theme.dart';

/// Space below the last item of a scrolling page, so it can be scrolled clear
/// of the floating navigation dock and system bar, and of the add button when
/// the page has one ([fab]).
double pageBottomPadding(BuildContext context, {bool fab = false}) =>
    MediaQuery.paddingOf(context).bottom + (fab ? 96 : Spacing.xl);

/// Keeps content at a readable width in the middle of wide screens (tablets,
/// phones in landscape). Phones in portrait are not affected.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// An icon on a softly tinted rounded square, the lead of rows and cards.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.size = 40});

  final IconData icon;

  /// Defaults to a neutral tone.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.13) ?? scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, size: size * 0.52, color: color ?? scheme.onSurface),
    );
  }
}

/// A form row that opens a picker, filled like the text fields around it:
/// a small [title] over the chosen value ([subtitle]).
class FieldTile extends StatelessWidget {
  const FieldTile({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing = const Icon(Icons.chevron_right_rounded),
  });

  final Widget leading;
  final Widget title;
  final Widget subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.inputDecorationTheme.fillColor,
      borderRadius: BorderRadius.circular(Spacing.radiusSm),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md),
        horizontalTitleGap: Spacing.md,
        titleTextStyle: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        subtitleTextStyle: theme.textTheme.bodyLarge,
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
