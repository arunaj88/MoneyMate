import 'package:flutter/material.dart';

import 'package:money_mate/core/theme/app_theme.dart';

/// A row of equal segments with a pill that slides to the selected one.
///
/// Takes the same [ButtonSegment]s as Material's `SegmentedButton`, for
/// picking one of a few options. Labels shrink rather than wrap or overflow
/// (narrow phones, large system fonts).
class PillSwitch<T> extends StatelessWidget {
  const PillSwitch({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.quiet = false,
    this.trackColor,
    this.pillColor,
    this.onPillColor,
    this.onTrackColor,
  });

  final List<ButtonSegment<T>> segments;

  /// The chosen value; null shows no pill (nothing chosen yet).
  final T? selected;

  /// Null disables the whole control.
  final ValueChanged<T>? onChanged;

  /// A light pill instead of a filled one, for the lesser of two switches on
  /// the same screen.
  final bool quiet;

  final Color? trackColor;
  final Color? pillColor;
  final Color? onPillColor;
  final Color? onTrackColor;

  static const _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final index = segments.indexWhere((s) => s.value == selected);
    final count = segments.length;
    final quietPill = scheme.brightness == Brightness.dark
        ? scheme.outline.withValues(alpha: 0.45)
        : scheme.surface;
    final pill = pillColor ?? (quiet ? quietPill : scheme.primary);
    // -1 (first) to 1 (last).
    final position = count < 2 || index < 0 ? 0.0 : index * 2 / (count - 1) - 1;

    return Material(
      color: trackColor ?? scheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xs),
        child: Stack(
          children: [
            if (index >= 0)
              Positioned.fill(
                child: AnimatedAlign(
                  duration: _duration,
                  curve: Curves.easeOutCubic,
                  alignment: AlignmentDirectional(position, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: AnimatedContainer(
                      duration: _duration,
                      decoration: ShapeDecoration(
                        color: pill,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: _segment(context, segments[i], i == index, scheme),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    ButtonSegment<T> segment,
    bool isSelected,
    ColorScheme scheme,
  ) {
    final enabled = segment.enabled && onChanged != null;
    final base = isSelected
        ? onPillColor ?? (quiet ? scheme.onSurface : scheme.onPrimary)
        : onTrackColor ?? scheme.onSurfaceVariant;
    final color = enabled || isSelected ? base : base.withValues(alpha: 0.45);

    Widget child = Semantics(
      selected: isSelected,
      button: true,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: enabled && !isSelected
            ? () => onChanged!(segment.value)
            : enabled
            ? () {}
            : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: IconTheme.merge(
              data: IconThemeData(size: 18, color: color),
              child: AnimatedDefaultTextStyle(
                duration: _duration,
                style: Theme.of(context).textTheme.labelLarge!.copyWith(
                  color: color,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (segment.icon != null) ...[
                      segment.icon!,
                      const SizedBox(width: 6),
                    ],
                    ?segment.label,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (segment.tooltip case final tooltip? when tooltip.isNotEmpty) {
      child = Tooltip(message: tooltip, child: child);
    }
    return child;
  }
}
