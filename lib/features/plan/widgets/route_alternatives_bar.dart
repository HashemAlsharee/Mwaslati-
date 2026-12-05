import 'package:flutter/material.dart';
import '../../../core/services/route_engine.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/utils/geo_math.dart';

/// Horizontal selector showing 2 or 3 genuinely distinct transfer route
/// alternatives in [PlanScreen] with smart dynamic classifications:
/// `الأقرب والأسرع`, `الأقل مشياً`, `تبديل أسهل`, `أقصر مسافة`,
/// `الأقل تكلفة`, or `مسار بديل`.
class RouteAlternativesBar extends StatelessWidget {
  final List<RouteResult> alternatives;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const RouteAlternativesBar({
    super.key,
    required this.alternatives,
    required this.selectedIndex,
    required this.onSelect,
  });

  static String _defaultCategoryForIndex(int index) {
    return switch (index) {
      0 => 'الأقرب والأسرع',
      _ => 'مسار بديل',
    };
  }

  static IconData _iconForCategory(String label, int index) {
    if (label.contains('مشياً')) {
      return Icons.directions_walk_rounded;
    }
    if (label.contains('تبديل')) {
      return Icons.sync_alt_rounded;
    }
    if (label.contains('أقصر')) {
      return Icons.straighten_rounded;
    }
    if (label.contains('تكلفة') || label.contains('الأرخص')) {
      return Icons.payments_outlined;
    }
    if (label.contains('بديل')) {
      return Icons.alt_route_rounded;
    }
    if (label.contains('الأقرب') || label.contains('الأسرع') || index == 0) {
      return Icons.bolt_rounded;
    }
    return Icons.alt_route_rounded;
  }

  static Color _colorForCategory(
    String label,
    int index,
    ColorScheme scheme,
    TransitColors transit,
  ) {
    if (label.contains('مشياً')) {
      return transit.walk;
    }
    if (label.contains('تبديل')) {
      return transit.transfer;
    }
    if (label.contains('أقصر') || label.contains('تكلفة') || label.contains('الأرخص')) {
      return transit.boardStart;
    }
    if (label.contains('بديل')) {
      return scheme.secondary;
    }
    if (label.contains('الأقرب') || label.contains('الأسرع') || index == 0) {
      return scheme.primary;
    }
    return scheme.secondary;
  }

  @override
  Widget build(BuildContext context) {
    if (alternatives.length < 2) return const SizedBox.shrink();

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'خيارات المسار المتاحة (${alternatives.length})',
          style: textTheme.labelLarge?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List<Widget>.generate(alternatives.length, (int index) {
              final RouteResult alt = alternatives[index];
              final bool selected = index == selectedIndex;
              final bool isDirect = alt.transferCount == 0;
              final String categoryLabel = alt.categoryLabel.isNotEmpty
                  ? alt.categoryLabel
                  : _defaultCategoryForIndex(index);
              final IconData categoryIcon =
                  _iconForCategory(categoryLabel, index);
              final Color categoryColor = _colorForCategory(
                categoryLabel,
                index,
                scheme,
                transit,
              );
              final String linesText = alt.segments
                  .map((RouteSegment s) => s.lineCode)
                  .join(' ← ');
              final String currency = alt.totalFare.currency == 'YER'
                  ? 'ريال'
                  : alt.totalFare.currency;

              return Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  onTap: () => onSelect(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpace.md,
                      vertical: AppSpace.sm,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(
                        color: selected ? scheme.primary : scheme.outlineVariant,
                        width: selected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'الخيار ${index + 1}',
                              style: textTheme.labelMedium?.copyWith(
                                color: selected
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: AppSpace.xs),
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpace.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? scheme.surface.withValues(alpha: 0.85)
                                    : categoryColor.withValues(alpha: 0.14),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    categoryIcon,
                                    size: 13,
                                    color: categoryColor,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    categoryLabel,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: categoryColor,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (linesText.isNotEmpty) ...<Widget>[
                              Text(
                                linesText,
                                style: textTheme.labelSmall?.copyWith(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                      : scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: AppSpace.xs),
                            ],
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpace.xs,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: (isDirect
                                        ? transit.boardStart
                                        : transit.transfer)
                                    .withValues(alpha: 0.14),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.chip),
                              ),
                              child: Text(
                                isDirect ? 'مباشر' : '${alt.transferCount} تحويل',
                                style: textTheme.labelSmall?.copyWith(
                                  color: isDirect
                                      ? transit.boardStart
                                      : transit.transfer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.straighten_rounded,
                              size: 14,
                              color: selected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'المسافة: ${GeoMath.formatDistance(alt.totalDistanceMeters)} • ${alt.totalFare.amount} $currency',
                              style: textTheme.bodySmall
                                  ?.copyWith(
                                    color: selected
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  )
                                  .tabular,
                            ),
                            if (alt.totalWalkingMeters > 0) ...<Widget>[
                              Text(
                                ' • مشي ${GeoMath.formatDistance(alt.totalWalkingMeters)}',
                                style: textTheme.bodySmall
                                    ?.copyWith(
                                      color: selected
                                          ? scheme.onPrimaryContainer
                                          : transit.walk,
                                      fontWeight: FontWeight.w600,
                                    )
                                    .tabular,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpace.md),
      ],
    );
  }
}
