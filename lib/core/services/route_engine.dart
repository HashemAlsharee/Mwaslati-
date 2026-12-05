import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../utils/geo_math.dart';

/// Represents a complete planned journey (direct, 1-transfer, 2-transfer, or walking)
/// enriched with full Architecture v1.1 metadata.
class RouteResult {
  final String routeId;
  final List<RouteSegment> segments;
  final double totalDistanceMeters;
  final double totalDistanceKm;
  final double totalWalkingMeters;
  final int totalEstimatedMinutes;
  final FareModel totalFare;
  final int transferCount;
  final String status;
  final String message;
  final String categoryLabel;

  const RouteResult({
    required this.routeId,
    required this.segments,
    required this.totalDistanceMeters,
    this.totalDistanceKm = 0.0,
    this.totalWalkingMeters = 0.0,
    this.totalEstimatedMinutes = 0,
    this.totalFare = const FareModel(amount: 0, currency: 'YER'),
    required this.transferCount,
    required this.status,
    required this.message,
    this.categoryLabel = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'routeId': routeId,
      'segments': segments.map((segment) => segment.toJson()).toList(),
      'totalDistanceMeters': totalDistanceMeters,
      'totalDistanceKm': totalDistanceKm,
      'totalWalkingMeters': totalWalkingMeters,
      'totalEstimatedMinutes': totalEstimatedMinutes,
      'totalFare': totalFare.toMap(),
      'transferCount': transferCount,
      'status': status,
      'message': message,
      'categoryLabel': categoryLabel,
    };
  }
}

/// Represents a single directional bus leg within a [RouteResult], containing
/// full Architecture v1.1 fields (`lineCode`, `routeColor`, `displayNameAr`,
/// `distanceKm`, `passengerCapacity`, `fare`, boarding/drop-off points & landmarks).
class RouteSegment {
  final String busLineId;
  final String lineCode;
  final String busLineName;
  final String routeColor;
  final String directionId;
  final DirectionType direction;
  final String displayNameAr;
  final String displayNameEn;
  final LatLng startPoint;
  final LatLng endPoint;
  final String startLandmarkId;
  final String endLandmarkId;
  final String startLandmarkName;
  final String endLandmarkName;
  final double distanceMeters;
  final double distanceKm;
  final int estimatedMinutes;
  final String passengerCapacity;
  final FareModel fare;
  final List<LatLng> segmentPolyline;

  const RouteSegment({
    required this.busLineId,
    required this.lineCode,
    required this.busLineName,
    required this.routeColor,
    required this.directionId,
    required this.direction,
    required this.displayNameAr,
    required this.displayNameEn,
    required this.startPoint,
    required this.endPoint,
    this.startLandmarkId = '',
    this.endLandmarkId = '',
    required this.startLandmarkName,
    required this.endLandmarkName,
    required this.distanceMeters,
    required this.distanceKm,
    this.estimatedMinutes = 0,
    this.passengerCapacity = '14',
    required this.fare,
    required this.segmentPolyline,
  });

  /// Alias for [startPoint] (Boarding Point).
  LatLng get boardingPoint => startPoint;

  /// Alias for [endPoint] (Drop-off Point).
  LatLng get dropOffPoint => endPoint;

  Map<String, dynamic> toJson() {
    return {
      'busLineId': busLineId,
      'lineCode': lineCode,
      'busLineName': busLineName,
      'routeColor': routeColor,
      'directionId': directionId,
      'direction': direction.toFirestore(),
      'displayNameAr': displayNameAr,
      'displayNameEn': displayNameEn,
      'startPoint': {
        'latitude': startPoint.latitude,
        'longitude': startPoint.longitude,
      },
      'endPoint': {
        'latitude': endPoint.latitude,
        'longitude': endPoint.longitude,
      },
      'startLandmarkId': startLandmarkId,
      'endLandmarkId': endLandmarkId,
      'startLandmarkName': startLandmarkName,
      'endLandmarkName': endLandmarkName,
      'distanceMeters': distanceMeters,
      'distanceKm': distanceKm,
      'estimatedMinutes': estimatedMinutes,
      'passengerCapacity': passengerCapacity,
      'fare': fare.toMap(),
      'segmentPolyline': segmentPolyline
          .map((point) => {
                'latitude': point.latitude,
                'longitude': point.longitude,
              })
          .toList(),
    };
  }
}

class TransferPoint {
  LatLng pointOnLine1;
  LatLng pointOnLine2;
  double transferDistanceMeters;

  TransferPoint({
    required this.pointOnLine1,
    required this.pointOnLine2,
    required this.transferDistanceMeters,
  });
}

class RouteCandidate {
  final List<RouteSegment> segments;
  final double totalDistance;
  final double totalWalkMeters;
  final double transferWalkMeters;

  const RouteCandidate({
    required this.segments,
    required this.totalDistance,
    this.totalWalkMeters = 0.0,
    this.transferWalkMeters = 0.0,
  });

  double get overallDistanceMeters => totalDistance + totalWalkMeters;

  double get rankScore =>
      totalDistance +
      3.8 * totalWalkMeters +
      1200.0 * max(0, segments.length - 1);

  num get totalFareAmount => segments.fold<num>(
        0,
        (num sum, RouteSegment s) => sum + s.fare.amount,
      );
}

/// Isolate-safe input bundle for [RouteEngine.compute].
class RouteEngineInput {
  final LatLng startLocation;
  final LatLng endLocation;
  final List<BusRouteComposite> composites;
  final double walkingThreshold;
  final double transferThreshold;

  const RouteEngineInput({
    required this.startLocation,
    required this.endLocation,
    required this.composites,
    required this.walkingThreshold,
    required this.transferThreshold,
  });
}

class _LatLngBox {
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  const _LatLngBox({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  factory _LatLngBox.fromPoints(List<LatLng> points) {
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;
    for (final LatLng p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    return _LatLngBox(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
    );
  }

  bool containsExpanded(LatLng p, double padDeg) {
    return p.latitude >= minLat - padDeg &&
        p.latitude <= maxLat + padDeg &&
        p.longitude >= minLng - padDeg &&
        p.longitude <= maxLng + padDeg;
  }

  bool overlapsExpanded(_LatLngBox other, double padDeg) {
    return maxLat + padDeg >= other.minLat &&
        other.maxLat + padDeg >= minLat &&
        maxLng + padDeg >= other.minLng &&
        other.maxLng + padDeg >= minLng;
  }
}

class _DirectionalCandidate {
  final BusLineModel busLine;
  final RouteDirectionModel routeDirection;
  final List<LatLng> polyline;
  final List<LatLng> sampledPoints;
  final _LatLngBox boundingBox;
  final List<LandmarkModel> landmarks;

  const _DirectionalCandidate({
    required this.busLine,
    required this.routeDirection,
    required this.polyline,
    required this.sampledPoints,
    required this.boundingBox,
    required this.landmarks,
  });
}

class _PolylineProjection {
  final LatLng point;
  final double progress;
  final double distanceMeters;

  const _PolylineProjection({
    required this.point,
    required this.progress,
    required this.distanceMeters,
  });
}

/// Pure-Dart routing engine safe to run inside `Isolate.run`.
abstract final class RouteEngine {
  static const double defaultTransferThresholdMeters = 150.0;
  static const double _metersPerDegApprox = 110000.0;

  /// Computes the single optimal walking, direct, 1-transfer, or 2-transfer route.
  static RouteResult compute(RouteEngineInput input) {
    return computeAlternatives(input, maxResults: 1).first;
  }

  /// Computes up to [maxResults] distinct ranked route alternatives.
  static List<RouteResult> computeAlternatives(
    RouteEngineInput input, {
    int maxResults = 3,
  }) {
    final int limit = max(1, maxResults);
    final LatLng startLocation = input.startLocation;
    final LatLng endLocation = input.endLocation;
    final double walkingThreshold = input.walkingThreshold;
    final double transferThreshold = input.transferThreshold;

    final double directDistance = GeoMath.haversineMeters(
      startLocation.latitude,
      startLocation.longitude,
      endLocation.latitude,
      endLocation.longitude,
    );

    // Suggest walking when origin and destination are within walkingThreshold
    if (directDistance < walkingThreshold) {
      final double km =
          double.parse((directDistance / 1000.0).toStringAsFixed(2));
      final int walkMinutes = max(1, (directDistance / 75.0).round());
      return <RouteResult>[
        RouteResult(
          routeId: 'walking_route',
          segments: const [],
          totalDistanceMeters: directDistance,
          totalDistanceKm: km,
          totalEstimatedMinutes: walkMinutes,
          totalFare: const FareModel(amount: 0, currency: 'YER'),
          transferCount: 0,
          status: 'walking',
          message:
              'المسافة قصيرة (${GeoMath.formatDistance(directDistance)}). يمكنك المشي مباشرة.',
        ),
      ];
    }

    final List<_DirectionalCandidate> allDirections =
        _expandDirectionalCandidates(input.composites);
    final double walkPadDeg = (walkingThreshold / _metersPerDegApprox) + 0.0005;

    // Step 1: Filter directional routes near start and end within walkingThreshold
    final List<_DirectionalCandidate> startDirections = allDirections
        .where(
          (_DirectionalCandidate c) =>
              c.boundingBox.containsExpanded(startLocation, walkPadDeg) &&
              GeoMath.calculateLatLngDistanceToPolyline(
                    startLocation,
                    c.polyline,
                  ) <=
                  walkingThreshold,
        )
        .toList();

    final List<_DirectionalCandidate> endDirections = allDirections
        .where(
          (_DirectionalCandidate c) =>
              c.boundingBox.containsExpanded(endLocation, walkPadDeg) &&
              GeoMath.calculateLatLngDistanceToPolyline(
                    endLocation,
                    c.polyline,
                  ) <=
                  walkingThreshold,
        )
        .toList();

    if (startDirections.isEmpty) {
      return const <RouteResult>[
        RouteResult(
          routeId: 'no_route',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message: 'لا توجد خطوط باص قريبة من نقطة البداية',
        ),
      ];
    }

    if (endDirections.isEmpty) {
      return const <RouteResult>[
        RouteResult(
          routeId: 'no_route',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message: 'لا توجد خطوط باص قريبة من نقطة النهاية',
        ),
      ];
    }

    final Set<String> endDirectionIds = endDirections
        .map((_DirectionalCandidate e) => e.routeDirection.directionId)
        .toSet();

    // Step 2: Direct routes — if any exist, return ONLY the single closest & fastest route.
    final List<RouteCandidate> directCandidates = <RouteCandidate>[];
    for (final _DirectionalCandidate startCand in startDirections) {
      if (!endDirectionIds.contains(startCand.routeDirection.directionId)) {
        continue;
      }

      final RouteSegment? segment = _buildForwardSegment(
        startCand,
        startLocation,
        endLocation,
      );
      if (segment != null) {
        final double walkMeters = _endpointWalkMeters(
          startLocation: startLocation,
          endLocation: endLocation,
          segments: <RouteSegment>[segment],
        );
        directCandidates.add(
          RouteCandidate(
            segments: <RouteSegment>[segment],
            totalDistance: segment.distanceMeters,
            totalWalkMeters: walkMeters,
            transferWalkMeters: 0.0,
          ),
        );
      }
    }

    if (directCandidates.isNotEmpty) {
      directCandidates.sort(_compareFastest);
      return <RouteResult>[
        _toRouteResult(
          directCandidates.first,
          categoryLabel: 'الأقرب والأسرع',
        ),
      ];
    }

    // Step 3: 1-Transfer routes (and 2-Transfer only if 1-transfer doesn't exist)
    final List<RouteCandidate> transferCandidates = _collectTransferCandidates(
      startDirections: startDirections,
      endDirections: endDirections,
      allDirections: allDirections,
      startLocation: startLocation,
      endLocation: endLocation,
      transferThresholdMeters: transferThreshold,
      includeTwoTransfer: true,
    );

    if (transferCandidates.isEmpty) {
      return const <RouteResult>[
        RouteResult(
          routeId: 'no_transfer_route',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message:
              'لا يمكن إيجاد مسار بين النقطتين. قد تكون المسافة بين خطوط الحافلات كبيرة جدًا أو غير متصلة',
        ),
      ];
    }

    // Deduplicate by line sequence keeping the best-ranked candidate per sequence
    final Map<String, RouteCandidate> bestBySequence =
        <String, RouteCandidate>{};
    for (final RouteCandidate candidate in transferCandidates) {
      final String key = _sequenceKey(candidate);
      final RouteCandidate? existing = bestBySequence[key];
      if (existing == null || _compareFastest(candidate, existing) < 0) {
        bestBySequence[key] = candidate;
      }
    }

    final List<RouteCandidate> uniqueCandidates =
        bestBySequence.values.toList()..sort(_compareFastest);

    final RouteCandidate fastest = uniqueCandidates.first;
    if (limit == 1 || uniqueCandidates.length == 1) {
      return <RouteResult>[
        _toRouteResult(
          fastest,
          categoryLabel: 'الأقرب والأسرع',
        ),
      ];
    }

    final int maxSelectable = min(limit, 3);
    final List<({RouteCandidate candidate, String label})> selected =
        <({RouteCandidate candidate, String label})>[
      (candidate: fastest, label: 'الأقرب والأسرع'),
    ];
    final Set<String> usedKeys = <String>{_sequenceKey(fastest)};

    final List<RouteCandidate> remaining = uniqueCandidates
        .skip(1)
        .where(
          (RouteCandidate c) =>
              c.segments.length == fastest.segments.length &&
              (c.rankScore <= fastest.rankScore * 1.65 ||
                  c.totalWalkMeters <= fastest.totalWalkMeters - 60.0 ||
                  c.totalFareAmount < fastest.totalFareAmount),
        )
        .toList();

    RouteCandidate? pickUnused(
      Iterable<RouteCandidate> source,
      int Function(RouteCandidate a, RouteCandidate b) comparator,
    ) {
      final List<RouteCandidate> pool = source
          .where((RouteCandidate c) => !usedKeys.contains(_sequenceKey(c)))
          .toList();
      if (pool.isEmpty) return null;
      pool.sort(comparator);
      return pool.first;
    }

    // 1. الأقل مشياً (real walk savings >= 60m without unreasonable bus detour)
    if (selected.length < maxSelectable) {
      final RouteCandidate? leastWalk = pickUnused(
        remaining.where(
          (RouteCandidate c) =>
              c.totalWalkMeters <= fastest.totalWalkMeters - 60.0 &&
              c.totalDistance <= fastest.totalDistance * 1.85 + 1500.0,
        ),
        (RouteCandidate a, RouteCandidate b) {
          final int cmp = a.totalWalkMeters.compareTo(b.totalWalkMeters);
          return cmp != 0 ? cmp : _compareFastest(a, b);
        },
      );
      if (leastWalk != null) {
        selected.add((candidate: leastWalk, label: 'الأقل مشياً'));
        usedKeys.add(_sequenceKey(leastWalk));
      }
    }

    // 2. تبديل أسهل (essentially zero-walk transfer <= 25m and meaningfully tighter)
    if (selected.length < maxSelectable) {
      final RouteCandidate? easyTransfer = pickUnused(
        remaining.where(
          (RouteCandidate c) =>
              c.transferWalkMeters <= 25.0 &&
              c.transferWalkMeters <= fastest.transferWalkMeters - 35.0 &&
              c.rankScore <= fastest.rankScore * 1.40,
        ),
        (RouteCandidate a, RouteCandidate b) {
          final int cmp = a.transferWalkMeters.compareTo(b.transferWalkMeters);
          return cmp != 0 ? cmp : _compareFastest(a, b);
        },
      );
      if (easyTransfer != null) {
        selected.add((candidate: easyTransfer, label: 'تبديل أسهل'));
        usedKeys.add(_sequenceKey(easyTransfer));
      }
    }

    // 3. أقصر مسافة (overall trip distance shorter by >= 300m)
    if (selected.length < maxSelectable) {
      final RouteCandidate? shortestDist = pickUnused(
        remaining.where(
          (RouteCandidate c) =>
              c.overallDistanceMeters <= fastest.overallDistanceMeters - 300.0,
        ),
        (RouteCandidate a, RouteCandidate b) {
          final int cmp =
              a.overallDistanceMeters.compareTo(b.overallDistanceMeters);
          return cmp != 0 ? cmp : _compareFastest(a, b);
        },
      );
      if (shortestDist != null) {
        selected.add((candidate: shortestDist, label: 'أقصر مسافة'));
        usedKeys.add(_sequenceKey(shortestDist));
      }
    }

    // 4. الأقل تكلفة (strictly lower total fare)
    if (selected.length < maxSelectable) {
      final RouteCandidate? cheapest = pickUnused(
        remaining.where(
          (RouteCandidate c) =>
              c.totalFareAmount < fastest.totalFareAmount &&
              c.rankScore <= fastest.rankScore * 1.55,
        ),
        (RouteCandidate a, RouteCandidate b) {
          final int cmp = a.totalFareAmount.compareTo(b.totalFareAmount);
          return cmp != 0 ? cmp : _compareFastest(a, b);
        },
      );
      if (cheapest != null) {
        selected.add((candidate: cheapest, label: 'الأقل تكلفة'));
        usedKeys.add(_sequenceKey(cheapest));
      }
    }

    // 5. مسار بديل (at most ONE, preferring disjoint lines within 1.30*score, else <= 1.35*score)
    if (selected.length < maxSelectable) {
      final Set<String> fastestLineIds =
          fastest.segments.map((RouteSegment s) => s.busLineId).toSet();
      final RouteCandidate? disjointAlt = pickUnused(
        remaining.where(
          (RouteCandidate c) =>
              c.rankScore <= fastest.rankScore * 1.30 &&
              c.segments
                  .every((RouteSegment s) => !fastestLineIds.contains(s.busLineId)),
        ),
        _compareFastest,
      );
      final RouteCandidate? alt = disjointAlt ??
          pickUnused(
            remaining.where(
              (RouteCandidate c) => c.rankScore <= fastest.rankScore * 1.35,
            ),
            _compareFastest,
          );
      if (alt != null) {
        selected.add((candidate: alt, label: 'مسار بديل'));
        usedKeys.add(_sequenceKey(alt));
      }
    }

    return selected
        .map(
          (({RouteCandidate candidate, String label}) item) => _toRouteResult(
            item.candidate,
            categoryLabel: item.label,
          ),
        )
        .toList();
  }

  static String _sequenceKey(RouteCandidate candidate) {
    return candidate.segments.map((RouteSegment s) => s.busLineId).join('>');
  }

  static int _compareFastest(RouteCandidate a, RouteCandidate b) {
    if (a.segments.length != b.segments.length) {
      return a.segments.length.compareTo(b.segments.length);
    }
    final int scoreCmp = a.rankScore.compareTo(b.rankScore);
    if (scoreCmp != 0) return scoreCmp;
    final int walkCmp = a.totalWalkMeters.compareTo(b.totalWalkMeters);
    if (walkCmp != 0) return walkCmp;
    return a.totalDistance.compareTo(b.totalDistance);
  }

  /// Find the closest point on a polyline to a given location.
  static LatLng findClosestPointOnPolyline(
    LatLng location,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) return location;
    return _projectOntoPolyline(location, polyline).point;
  }

  static _PolylineProjection _projectOntoPolyline(
    LatLng location,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) {
      return _PolylineProjection(
        point: location,
        progress: 0,
        distanceMeters: double.infinity,
      );
    }
    if (polyline.length == 1) {
      final double dist = GeoMath.haversineMeters(
        location.latitude,
        location.longitude,
        polyline.first.latitude,
        polyline.first.longitude,
      );
      return _PolylineProjection(
        point: polyline.first,
        progress: 0,
        distanceMeters: dist,
      );
    }

    double minDistance = double.infinity;
    LatLng closestPoint = polyline.first;
    double bestProgress = 0.0;

    for (int i = 0; i < polyline.length - 1; i++) {
      final LatLng v = polyline[i];
      final LatLng w = polyline[i + 1];

      final double lengthSquared = _distanceSquared(v, w);
      double t = 0.0;
      if (lengthSquared > 0) {
        t = ((location.latitude - v.latitude) * (w.latitude - v.latitude) +
                (location.longitude - v.longitude) *
                    (w.longitude - v.longitude)) /
            lengthSquared;
        t = t.clamp(0.0, 1.0);
      }

      final LatLng candidate = LatLng(
        v.latitude + t * (w.latitude - v.latitude),
        v.longitude + t * (w.longitude - v.longitude),
      );

      final double distance = GeoMath.haversineMeters(
        location.latitude,
        location.longitude,
        candidate.latitude,
        candidate.longitude,
      );

      if (distance < minDistance) {
        minDistance = distance;
        closestPoint = candidate;
        bestProgress = i + t;
      }
    }

    return _PolylineProjection(
      point: closestPoint,
      progress: bestProgress,
      distanceMeters: minDistance,
    );
  }

  static double _distanceSquared(LatLng p1, LatLng p2) {
    return (p1.latitude - p2.latitude) * (p1.latitude - p2.latitude) +
        (p1.longitude - p2.longitude) * (p1.longitude - p2.longitude);
  }

  static LandmarkModel _findNearestLandmarkModel(
    LatLng point,
    List<LandmarkModel> landmarks, {
    required String fallbackNameAr,
    required String fallbackNameEn,
  }) {
    if (landmarks.isEmpty) {
      return LandmarkModel(
        landmarkId: 'custom_point',
        cityId: 'sanaa',
        nameAr: fallbackNameAr,
        nameEn: fallbackNameEn,
        location: GeoPoint(point.latitude, point.longitude),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        createdBy: 'system',
        updatedBy: 'system',
      );
    }

    LandmarkModel nearest = landmarks.first;
    double minDistance = GeoMath.haversineMeters(
      point.latitude,
      point.longitude,
      nearest.location.latitude,
      nearest.location.longitude,
    );

    for (final LandmarkModel lm in landmarks) {
      final double distance = GeoMath.haversineMeters(
        point.latitude,
        point.longitude,
        lm.location.latitude,
        lm.location.longitude,
      );
      if (distance < minDistance) {
        minDistance = distance;
        nearest = lm;
      }
    }
    return nearest;
  }

  /// Extract a segment of a polyline between two points in forward order.
  static List<LatLng> extractPolylineSegment(
    List<LatLng> polyline,
    LatLng startPoint,
    LatLng endPoint,
  ) {
    if (polyline.isEmpty) return [];

    final _PolylineProjection startProj =
        _projectOntoPolyline(startPoint, polyline);
    final _PolylineProjection endProj =
        _projectOntoPolyline(endPoint, polyline);

    if (startProj.progress <= endProj.progress) {
      final int firstVertex = startProj.progress.ceil();
      final int lastVertex = endProj.progress.floor();

      final List<LatLng> segment = [startProj.point];
      for (int i = firstVertex; i <= lastVertex && i < polyline.length; i++) {
        if (i >= 0) {
          segment.add(polyline[i]);
        }
      }
      if (segment.last != endProj.point) {
        segment.add(endProj.point);
      }
      return segment;
    } else {
      final int firstVertex = endProj.progress.ceil();
      final int lastVertex = startProj.progress.floor();
      final List<LatLng> segment = [endProj.point];
      for (int i = firstVertex; i <= lastVertex && i < polyline.length; i++) {
        if (i >= 0) {
          segment.add(polyline[i]);
        }
      }
      if (segment.last != startProj.point) {
        segment.add(startProj.point);
      }
      return segment.reversed.toList();
    }
  }

  static List<LatLng> _samplePolylineByDistance(
    List<LatLng> polyline, {
    double maxStepMeters = 80.0,
  }) {
    if (polyline.length <= 2) return polyline;
    final List<LatLng> sampled = <LatLng>[polyline.first];
    for (int i = 0; i < polyline.length - 1; i++) {
      final LatLng a = polyline[i];
      final LatLng b = polyline[i + 1];
      final double segDist = GeoMath.haversineMeters(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
      );
      if (segDist > maxStepMeters) {
        final int steps = (segDist / maxStepMeters).ceil();
        for (int s = 1; s < steps; s++) {
          final double t = s / steps;
          sampled.add(
            LatLng(
              a.latitude + t * (b.latitude - a.latitude),
              a.longitude + t * (b.longitude - a.longitude),
            ),
          );
        }
      }
      sampled.add(b);
    }
    return sampled;
  }

  static List<_DirectionalCandidate> _expandDirectionalCandidates(
    List<BusRouteComposite> composites,
  ) {
    final List<_DirectionalCandidate> candidates = [];
    for (final BusRouteComposite comp in composites) {
      if (comp.goDirection != null) {
        final List<LatLng> poly = comp.goDirection!.decodedPolyline;
        if (poly.length >= 2) {
          candidates.add(
            _DirectionalCandidate(
              busLine: comp.busLine,
              routeDirection: comp.goDirection!,
              polyline: poly,
              sampledPoints: _samplePolylineByDistance(poly),
              boundingBox: _LatLngBox.fromPoints(poly),
              landmarks: comp.landmarksGo,
            ),
          );
        }
      }
      if (comp.backDirection != null) {
        final List<LatLng> poly = comp.backDirection!.decodedPolyline;
        if (poly.length >= 2) {
          candidates.add(
            _DirectionalCandidate(
              busLine: comp.busLine,
              routeDirection: comp.backDirection!,
              polyline: poly,
              sampledPoints: _samplePolylineByDistance(poly),
              boundingBox: _LatLngBox.fromPoints(poly),
              landmarks: comp.landmarksBack,
            ),
          );
        }
      }
    }
    return candidates;
  }

  static RouteSegment? _buildForwardSegment(
    _DirectionalCandidate candidate,
    LatLng boardingLocation,
    LatLng dropOffLocation,
  ) {
    final _PolylineProjection startProj =
        _projectOntoPolyline(boardingLocation, candidate.polyline);
    final _PolylineProjection endProj =
        _projectOntoPolyline(dropOffLocation, candidate.polyline);

    if (endProj.progress <= startProj.progress + 1e-4) {
      return null;
    }

    final List<LatLng> segmentPolyline = extractPolylineSegment(
      candidate.polyline,
      startProj.point,
      endProj.point,
    );

    final double distanceMeters = _calculatePolylineDistance(segmentPolyline);
    if (distanceMeters < 10.0) {
      return null;
    }

    final double distanceKm =
        double.parse((distanceMeters / 1000.0).toStringAsFixed(2));
    final double fullRouteKm = candidate.routeDirection.distanceKm > 0
        ? candidate.routeDirection.distanceKm
        : max(0.1, _calculatePolylineDistance(candidate.polyline) / 1000.0);

    final int estimatedMinutes = max(
      1,
      ((distanceKm / fullRouteKm) * candidate.routeDirection.estimatedMinutes)
          .round(),
    );

    final LandmarkModel startLm = _findNearestLandmarkModel(
      startProj.point,
      candidate.landmarks,
      fallbackNameAr: 'نقطة الصعود',
      fallbackNameEn: 'Boarding Point',
    );
    final LandmarkModel endLm = _findNearestLandmarkModel(
      endProj.point,
      candidate.landmarks,
      fallbackNameAr: 'نقطة النزول',
      fallbackNameEn: 'Drop-off Point',
    );

    final String capacity = candidate.routeDirection.passengerCapacity.isNotEmpty
        ? candidate.routeDirection.passengerCapacity
        : candidate.busLine.passengerCapacity;

    return RouteSegment(
      busLineId: candidate.busLine.lineId,
      lineCode: candidate.busLine.lineCode.isNotEmpty
          ? candidate.busLine.lineCode
          : candidate.busLine.lineId,
      busLineName: candidate.busLine.nameAr,
      routeColor: candidate.busLine.routeColor,
      directionId: candidate.routeDirection.directionId,
      direction: candidate.routeDirection.direction,
      displayNameAr: candidate.routeDirection.displayNameAr,
      displayNameEn: candidate.routeDirection.displayNameEn,
      startPoint: startProj.point,
      endPoint: endProj.point,
      startLandmarkId: startLm.landmarkId,
      endLandmarkId: endLm.landmarkId,
      startLandmarkName: startLm.nameAr,
      endLandmarkName: endLm.nameAr,
      distanceMeters: distanceMeters,
      distanceKm: distanceKm,
      estimatedMinutes: estimatedMinutes,
      passengerCapacity: capacity,
      fare: candidate.routeDirection.fare,
      segmentPolyline: segmentPolyline,
    );
  }

  static double _transferWalkMeters(List<RouteSegment> segments) {
    if (segments.length < 2) return 0.0;
    double walk = 0.0;
    for (int i = 0; i < segments.length - 1; i++) {
      walk += GeoMath.haversineMeters(
        segments[i].endPoint.latitude,
        segments[i].endPoint.longitude,
        segments[i + 1].startPoint.latitude,
        segments[i + 1].startPoint.longitude,
      );
    }
    return walk;
  }

  static double _endpointWalkMeters({
    required LatLng startLocation,
    required LatLng endLocation,
    required List<RouteSegment> segments,
  }) {
    if (segments.isEmpty) return 0.0;
    double walk = GeoMath.haversineMeters(
      startLocation.latitude,
      startLocation.longitude,
      segments.first.startPoint.latitude,
      segments.first.startPoint.longitude,
    );
    for (int i = 0; i < segments.length - 1; i++) {
      walk += GeoMath.haversineMeters(
        segments[i].endPoint.latitude,
        segments[i].endPoint.longitude,
        segments[i + 1].startPoint.latitude,
        segments[i + 1].startPoint.longitude,
      );
    }
    walk += GeoMath.haversineMeters(
      segments.last.endPoint.latitude,
      segments.last.endPoint.longitude,
      endLocation.latitude,
      endLocation.longitude,
    );
    return walk;
  }

  static List<RouteCandidate> _collectTransferCandidates({
    required List<_DirectionalCandidate> startDirections,
    required List<_DirectionalCandidate> endDirections,
    required List<_DirectionalCandidate> allDirections,
    required LatLng startLocation,
    required LatLng endLocation,
    double transferThresholdMeters = defaultTransferThresholdMeters,
    bool includeTwoTransfer = true,
  }) {
    final List<RouteCandidate> oneTransferRoutes = <RouteCandidate>[];
    final double transferPadDeg =
        (transferThresholdMeters / _metersPerDegApprox) + 0.0005;

    for (final _DirectionalCandidate startCand in startDirections) {
      for (final _DirectionalCandidate endCand in endDirections) {
        if (startCand.busLine.lineId == endCand.busLine.lineId) continue;

        final List<TransferPoint> directTransfers =
            startCand.boundingBox.overlapsExpanded(
          endCand.boundingBox,
          transferPadDeg,
        )
                ? _findTransferPoints(
                    startCand.sampledPoints,
                    endCand.sampledPoints,
                    transferThresholdMeters: transferThresholdMeters,
                  )
                : const <TransferPoint>[];

        for (final TransferPoint transfer in directTransfers) {
          final RouteSegment? seg1 = _buildForwardSegment(
            startCand,
            startLocation,
            transfer.pointOnLine1,
          );
          if (seg1 == null) continue;

          final RouteSegment? seg2 = _buildForwardSegment(
            endCand,
            transfer.pointOnLine2,
            endLocation,
          );
          if (seg2 == null) continue;

          final List<RouteSegment> segs = <RouteSegment>[seg1, seg2];
          oneTransferRoutes.add(
            RouteCandidate(
              segments: segs,
              totalDistance: seg1.distanceMeters + seg2.distanceMeters,
              totalWalkMeters: _endpointWalkMeters(
                startLocation: startLocation,
                endLocation: endLocation,
                segments: segs,
              ),
              transferWalkMeters: _transferWalkMeters(segs),
            ),
          );
        }
      }
    }

    if (!includeTwoTransfer || oneTransferRoutes.isNotEmpty) {
      return oneTransferRoutes;
    }

    final List<RouteCandidate> twoTransferRoutes = <RouteCandidate>[];
    for (final _DirectionalCandidate startCand in startDirections) {
      for (final _DirectionalCandidate endCand in endDirections) {
        if (startCand.busLine.lineId == endCand.busLine.lineId) continue;

        for (final _DirectionalCandidate midCand in allDirections) {
          if (midCand.busLine.lineId == startCand.busLine.lineId ||
              midCand.busLine.lineId == endCand.busLine.lineId) {
            continue;
          }
          if (!startCand.boundingBox.overlapsExpanded(
                midCand.boundingBox,
                transferPadDeg,
              ) ||
              !midCand.boundingBox.overlapsExpanded(
                endCand.boundingBox,
                transferPadDeg,
              )) {
            continue;
          }

          final List<TransferPoint> transfers1 = _findTransferPoints(
            startCand.sampledPoints,
            midCand.sampledPoints,
            transferThresholdMeters: transferThresholdMeters,
          );
          if (transfers1.isEmpty) continue;

          final List<TransferPoint> transfers2 = _findTransferPoints(
            midCand.sampledPoints,
            endCand.sampledPoints,
            transferThresholdMeters: transferThresholdMeters,
          );
          if (transfers2.isEmpty) continue;

          final TransferPoint t1 = transfers1.first;
          final TransferPoint t2 = transfers2.first;

          final RouteSegment? seg1 = _buildForwardSegment(
            startCand,
            startLocation,
            t1.pointOnLine1,
          );
          if (seg1 == null) continue;

          final RouteSegment? seg2 = _buildForwardSegment(
            midCand,
            t1.pointOnLine2,
            t2.pointOnLine1,
          );
          if (seg2 == null) continue;

          final RouteSegment? seg3 = _buildForwardSegment(
            endCand,
            t2.pointOnLine2,
            endLocation,
          );
          if (seg3 == null) continue;

          final List<RouteSegment> segs = <RouteSegment>[seg1, seg2, seg3];
          twoTransferRoutes.add(
            RouteCandidate(
              segments: segs,
              totalDistance:
                  seg1.distanceMeters + seg2.distanceMeters + seg3.distanceMeters,
              totalWalkMeters: _endpointWalkMeters(
                startLocation: startLocation,
                endLocation: endLocation,
                segments: segs,
              ),
              transferWalkMeters: _transferWalkMeters(segs),
            ),
          );
        }
      }
    }

    return <RouteCandidate>[...oneTransferRoutes, ...twoTransferRoutes];
  }

  static RouteResult _toRouteResult(
    RouteCandidate candidate, {
    String categoryLabel = '',
    String? slotTag,
  }) {
    final List<RouteSegment> segs = candidate.segments;
    final double totalDistanceMeters =
        candidate.totalDistance + candidate.totalWalkMeters;
    final double totalKm = double.parse(
      (totalDistanceMeters / 1000.0).toStringAsFixed(2),
    );
    final String suffix = slotTag != null ? '_$slotTag' : '';

    if (segs.length == 1) {
      final RouteSegment best = segs.first;
      return RouteResult(
        routeId:
            'direct_${best.lineCode}_${best.direction.toFirestore()}$suffix',
        segments: <RouteSegment>[best],
        totalDistanceMeters: totalDistanceMeters,
        totalDistanceKm: totalKm,
        totalWalkingMeters: candidate.totalWalkMeters,
        totalEstimatedMinutes: best.estimatedMinutes,
        totalFare: best.fare,
        transferCount: 0,
        status: 'success',
        categoryLabel: categoryLabel,
        message:
            'تم العثور على مسار مباشر عبر خط ${best.lineCode} (${best.displayNameAr})',
      );
    }

    double transferWalkingDistance = 0.0;
    for (int i = 0; i < segs.length - 1; i++) {
      final RouteSegment current = segs[i];
      final RouteSegment next = segs[i + 1];
      transferWalkingDistance += GeoMath.haversineMeters(
        current.endPoint.latitude,
        current.endPoint.longitude,
        next.startPoint.latitude,
        next.startPoint.longitude,
      );
    }

    final int totalMinutes = segs.fold<int>(
      0,
      (int total, RouteSegment s) => total + s.estimatedMinutes,
    );
    final num totalFareAmount = segs.fold<num>(
      0,
      (num total, RouteSegment s) => total + s.fare.amount,
    );
    final String currency = segs.first.fare.currency;

    return RouteResult(
      routeId:
          'route_${segs.map((RouteSegment s) => s.lineCode).join('_')}$suffix',
      segments: segs,
      totalDistanceMeters: totalDistanceMeters,
      totalDistanceKm: totalKm,
      totalWalkingMeters: candidate.totalWalkMeters,
      totalEstimatedMinutes: totalMinutes,
      totalFare: FareModel(amount: totalFareAmount, currency: currency),
      transferCount: segs.length - 1,
      status: 'success',
      categoryLabel: categoryLabel,
      message:
          'تم العثور على مسار مع ${segs.length - 1} تحويلة. مسافة المشي الإجمالية: ${GeoMath.formatDistance(transferWalkingDistance)}',
    );
  }

  static List<TransferPoint> _findTransferPoints(
    List<LatLng> points1,
    List<LatLng> points2, {
    double transferThresholdMeters = defaultTransferThresholdMeters,
  }) {
    List<TransferPoint> transferPoints = [];

    for (final LatLng point1 in points1) {
      for (final LatLng point2 in points2) {
        final double distance = GeoMath.haversineMeters(
          point1.latitude,
          point1.longitude,
          point2.latitude,
          point2.longitude,
        );

        if (distance <= transferThresholdMeters) {
          bool isDuplicate = false;
          for (final existingPoint in transferPoints) {
            final double distToExisting1 = GeoMath.haversineMeters(
              point1.latitude,
              point1.longitude,
              existingPoint.pointOnLine1.latitude,
              existingPoint.pointOnLine1.longitude,
            );

            final double distToExisting2 = GeoMath.haversineMeters(
              point2.latitude,
              point2.longitude,
              existingPoint.pointOnLine2.latitude,
              existingPoint.pointOnLine2.longitude,
            );

            if (distToExisting1 < 30 && distToExisting2 < 30) {
              isDuplicate = true;

              if (distance < existingPoint.transferDistanceMeters) {
                existingPoint.pointOnLine1 = point1;
                existingPoint.pointOnLine2 = point2;
                existingPoint.transferDistanceMeters = distance;
              }
              break;
            }
          }

          if (!isDuplicate) {
            transferPoints.add(
              TransferPoint(
                pointOnLine1: point1,
                pointOnLine2: point2,
                transferDistanceMeters: distance,
              ),
            );
          }
        }
      }
    }

    transferPoints.sort(
      (a, b) => a.transferDistanceMeters.compareTo(b.transferDistanceMeters),
    );

    if (transferPoints.length > 3) {
      transferPoints = transferPoints.sublist(0, 3);
    }

    return transferPoints;
  }

  static double _calculatePolylineDistance(List<LatLng> polyline) {
    double distance = 0;
    for (int i = 0; i < polyline.length - 1; i++) {
      distance += GeoMath.haversineMeters(
        polyline[i].latitude,
        polyline[i].longitude,
        polyline[i + 1].latitude,
        polyline[i + 1].longitude,
      );
    }
    return distance;
  }
}
