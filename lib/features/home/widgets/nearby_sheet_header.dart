import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';

/// Header row inside [NearbyLinesSheet] showing title, count, and walking radius.
class NearbySheetHeader extends StatelessWidget {
  final int lineCount;
  final int? walkingThreshold;

  const NearbySheetHeader({
    super.key,
    required this.lineCount,
    this.walkingThreshold,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.lg,
        AppSpace.xs,
        AppSpace.lg,
        AppSpace.md,
      ),
      child: Row(
        children: [
          Text(
            'الباصات القريبة',
            style: textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (lineCount > 0) ...[
            const SizedBox(width: AppSpace.sm),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '$lineCount',
                style: textTheme.labelSmall
                    ?.copyWith(color: scheme.onPrimaryContainer)
                    .tabular,
              ),
            ),
          ],
          const Spacer(),
          if (walkingThreshold != null)
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.sm,
                vertical: AppSpace.xs,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.directions_walk_rounded,
                    size: 14,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    'نطاق المشي: $walkingThreshold م',
                    style: textTheme.labelMedium
                        ?.copyWith(color: scheme.onSurfaceVariant)
                        .tabular,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
