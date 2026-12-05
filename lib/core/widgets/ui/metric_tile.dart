import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import '../../theme/app_typography.dart';

/// Compact metric tile with tabular figures for distances, durations, fares, and counts.
class MetricTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? accentColor;
  final bool dense;

  const MetricTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.accentColor,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color tone = accentColor ?? scheme.primary;

    return Container(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: dense ? AppSpace.sm : AppSpace.md,
        vertical: dense ? AppSpace.xs : AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: dense ? 16 : 18, color: tone),
          const SizedBox(height: AppSpace.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: (dense ? textTheme.labelMedium : textTheme.titleSmall)
                ?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ).tabular,
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                fontSize: dense ? 10 : 11,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
