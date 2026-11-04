import 'package:flutter/material.dart';
import '../models/models.dart';

/// Strongly-typed view model representing a landmark along with its calculated
/// distance from the user's current position.
class LandmarkDistanceInfo {
  final LandmarkModel landmark;
  final double distanceMeters;
  final String formattedDistance;

  const LandmarkDistanceInfo({
    required this.landmark,
    required this.distanceMeters,
    required this.formattedDistance,
  });

  String get landmarkId => landmark.landmarkId;
  String get name => landmark.nameAr;
  String get nameAr => landmark.nameAr;
  String get nameEn => landmark.nameEn;
  LandmarkCategory get category => landmark.category;
}

/// Search result returned when querying the independent `landmarks` collection,
/// linking each matching [LandmarkModel] with the active [RouteDirectionModel]s
/// and [BusLineModel]s that pass through it via `landmarkIds[]`.
class LandmarkSearchResult {
  final LandmarkModel landmark;
  final List<RouteDirectionModel> passingDirections;
  final List<BusLineModel> passingLines;

  const LandmarkSearchResult({
    required this.landmark,
    required this.passingDirections,
    required this.passingLines,
  });
}

/// Helper to return a localized Arabic label and icon for [LandmarkCategory].
class LandmarkCategoryUiHelper {
  const LandmarkCategoryUiHelper._();

  static String labelAr(LandmarkCategory category) {
    switch (category) {
      case LandmarkCategory.EDUCATION:
        return 'تعليمي';
      case LandmarkCategory.HOSPITAL:
        return 'مستشفى';
      case LandmarkCategory.GOVERNMENT:
        return 'حكومي';
      case LandmarkCategory.MARKET:
        return 'سوق';
      case LandmarkCategory.MALL:
        return 'مول';
      case LandmarkCategory.PARK:
        return 'حديقة';
      case LandmarkCategory.STATION:
        return 'محطة';
      case LandmarkCategory.OTHER:
        return 'معلم';
    }
  }

  static IconData iconFor(LandmarkCategory category) {
    switch (category) {
      case LandmarkCategory.EDUCATION:
        return Icons.school;
      case LandmarkCategory.HOSPITAL:
        return Icons.local_hospital;
      case LandmarkCategory.GOVERNMENT:
        return Icons.account_balance;
      case LandmarkCategory.MARKET:
        return Icons.storefront;
      case LandmarkCategory.MALL:
        return Icons.shopping_bag;
      case LandmarkCategory.PARK:
        return Icons.park;
      case LandmarkCategory.STATION:
        return Icons.directions_bus;
      case LandmarkCategory.OTHER:
        return Icons.place;
    }
  }
}

/// Shared widget displaying the list of landmarks and their formatted distances
/// for a selected bus line direction (`GO` or `BACK`).
class TripDetailsWidget extends StatelessWidget {
  final List<LandmarkDistanceInfo> landmarks;
  final Color color;
  final RouteDirectionModel? routeDirection;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const TripDetailsWidget({
    super.key,
    required this.landmarks,
    required this.color,
    this.routeDirection,
    this.onLandmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final String? startId = routeDirection?.startLandmarkId;
    final String? endId = routeDirection?.endLandmarkId;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (routeDirection != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    routeDirection!.displayNameAr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _buildMetaChip(
                        Icons.straighten,
                        '${routeDirection!.distanceKm.toStringAsFixed(1)} كم',
                      ),
                      _buildMetaChip(
                        Icons.access_time,
                        '${routeDirection!.estimatedMinutes} دقيقة',
                      ),
                      _buildMetaChip(
                        Icons.payments_outlined,
                        '${routeDirection!.fare.amount} ${routeDirection!.fare.currency == 'YER' ? 'ريال' : routeDirection!.fare.currency}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'أماكن المحطات والمعالم',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'المسافة',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...List.generate(landmarks.length, (i) {
            final LandmarkDistanceInfo item = landmarks[i];
            final bool isStart = (startId != null && item.landmarkId == startId) ||
                (startId == null && i == 0);
            final bool isEnd = (endId != null && item.landmarkId == endId) ||
                (endId == null && i == landmarks.length - 1 && landmarks.length > 1);

            final Color dotColor = isStart
                ? Colors.green
                : isEnd
                    ? Colors.red
                    : color;

            return InkWell(
              onTap: onLandmarkTap != null
                  ? () => onLandmarkTap!(item.landmark)
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            isStart
                                ? Icons.trip_origin
                                : isEnd
                                    ? Icons.flag
                                    : Icons.circle,
                            size: isStart || isEnd ? 16 : 12,
                            color: dotColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.nameAr,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isStart || isEnd
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isStart || isEnd) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: dotColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isStart ? 'البداية' : 'النهاية',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: dotColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          item.formattedDistance,
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.location_on,
                          size: 16,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey[700]),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[800],
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
