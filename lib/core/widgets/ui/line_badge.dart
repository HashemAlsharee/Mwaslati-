import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import '../../theme/app_typography.dart';
import '../../theme/transit_colors.dart';

/// Displays a bus line code pill (e.g., `SAN-015` / `SNA4`) with automatic
/// WCAG-aware foreground contrast against [color] and tabular numerals.
class LineBadge extends StatelessWidget {
  final String lineCode;
  final Color color;
  final bool compact;

  const LineBadge({
    super.key,
    required this.lineCode,
    required this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final TransitColors transit = TransitColors.of(context);
    final Color foreground = transit.onLineColor(color);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: 'خط $lineCode',
      child: Container(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: compact ? AppSpace.sm : AppSpace.md,
          vertical: compact ? 3 : AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(
            compact ? AppRadius.chip : AppRadius.input,
          ),
        ),
        child: Text(
          lineCode,
          textDirection: TextDirection.ltr,
          style: (compact ? textTheme.labelSmall : textTheme.titleMedium)
              ?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ).tabular,
        ),
      ),
    );
  }
}
