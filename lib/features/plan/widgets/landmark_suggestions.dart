import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/services/google_places_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/ui/skeleton.dart';
import '../state/landmark_search_controller.dart';

/// Scoped Google Maps Places autocomplete panel listening exclusively to
/// [LandmarkSearchController].
class LandmarkSuggestions extends StatelessWidget {
  final ValueChanged<GooglePlacePrediction> onSelectPrediction;
  final ValueChanged<bool> onPickFromMap;

  const LandmarkSuggestions({
    super.key,
    required this.onSelectPrediction,
    required this.onPickFromMap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Consumer<LandmarkSearchController>(
      builder: (
        BuildContext context,
        LandmarkSearchController search,
        Widget? _,
      ) {
        if (search.activeField == ActiveSearchField.none) {
          return const SizedBox.shrink();
        }

        final bool isFrom = search.activeField == ActiveSearchField.from;
        final String effective = ArabicNormalizer.effectiveQuery(search.rawQuery);
        final List<GooglePlacePrediction> predictions = search.placePredictions;

        return Container(
          margin: const EdgeInsetsDirectional.only(
            top: AppSpace.sm,
            bottom: AppSpace.sm,
          ),
          padding: const EdgeInsetsDirectional.all(AppSpace.md),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isFrom
                          ? 'ابحث عن نقطة الانطلاق (صنعاء):'
                          : 'ابحث عن الوجهة (صنعاء):',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: scheme.error,
                    ),
                    onPressed: () => onPickFromMap(isFrom),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('تحديد من الخريطة'),
                  ),
                ],
              ),
              if (search.isSearchingPlaces && predictions.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs),
                const LinearProgressIndicator(minHeight: 2),
              ],
              const SizedBox(height: AppSpace.sm),
              if (effective.isEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpace.md,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          'اكتب اسم أي مكان، شارع، حي، أو معلم في صنعاء وضواحيها',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (search.isSearchingPlaces && predictions.isEmpty)
                const Column(
                  children: [
                    LandmarkTileSkeleton(),
                    LandmarkTileSkeleton(),
                    LandmarkTileSkeleton(),
                  ],
                )
              else if (search.searchError.isNotEmpty && predictions.isEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpace.lg,
                  ),
                  child: Center(
                    child: Text(
                      search.searchError,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ),
                )
              else if (predictions.isEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpace.lg,
                  ),
                  child: Center(
                    child: Text(
                      'لا توجد نتائج مطابقة في صنعاء وضواحيها',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 272),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: predictions.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      final GooglePlacePrediction prediction =
                          predictions[index];
                      return _PlacePredictionTile(
                        key: ValueKey<String>(prediction.placeId),
                        prediction: prediction,
                        onTap: () => onSelectPrediction(prediction),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PlacePredictionTile extends StatelessWidget {
  final GooglePlacePrediction prediction;
  final VoidCallback onTap;

  const _PlacePredictionTile({
    super.key,
    required this.prediction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: prediction.secondaryText.isNotEmpty
          ? '${prediction.mainText}، ${prediction.secondaryText}'
          : prediction.mainText,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.xs,
            vertical: AppSpace.sm,
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  GooglePlacesService.iconForTypes(prediction.types),
                  size: 18,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prediction.mainText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (prediction.secondaryText.isNotEmpty)
                      Text(
                        prediction.secondaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.25,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Icon(
                Icons.north_west_rounded,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
