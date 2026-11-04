import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../widgets/trip_details_widget.dart';
import 'firestore_service.dart';
import 'maps_service.dart';

/// Represents a complete planned journey (direct, 1-transfer, 2-transfer, or walking)
/// enriched with full Architecture v1.1 metadata.
class RouteResult {
  final String routeId;
  final List<RouteSegment> segments;
  final double totalDistanceMeters;
  final double totalDistanceKm;
  final int totalEstimatedMinutes;
  final FareModel totalFare;
  final int transferCount;
  final String status;
  final String message;

  const RouteResult({
    required this.routeId,
    required this.segments,
    required this.totalDistanceMeters,
    this.totalDistanceKm = 0.0,
    this.totalEstimatedMinutes = 0,
    this.totalFare = const FareModel(amount: 0, currency: 'YER'),
    required this.transferCount,
    required this.status,
    required this.message,
  });

  Map<String, dynamic> toJson() {
    return {
      'routeId': routeId,
      'segments': segments.map((segment) => segment.toJson()).toList(),
      'totalDistanceMeters': totalDistanceMeters,
      'totalDistanceKm': totalDistanceKm,
      'totalEstimatedMinutes': totalEstimatedMinutes,
      'totalFare': totalFare.toMap(),
      'transferCount': transferCount,
      'status': status,
      'message': message,
    };
  }
}

/// Represents a single directional bus leg within a [RouteResult], containing
/// full Architecture v1.1 fields (`lineCode`, `routeColor`, `displayNameAr`,
/// `distanceKm`, `estimatedMinutes`, `fare`, boarding/drop-off points & landmarks).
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
    required this.estimatedMinutes,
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

/// Internal candidate wrapping a [BusLineModel], a single [RouteDirectionModel]
/// (`GO` or `BACK`), its decoded polyline, and its ordered [LandmarkModel] list.
class _DirectionalCandidate {
  final BusLineModel busLine;
  final RouteDirectionModel routeDirection;
  final List<LatLng> polyline;
  final List<LandmarkModel> landmarks;

  const _DirectionalCandidate({
    required this.busLine,
    required this.routeDirection,
    required this.polyline,
    required this.landmarks,
  });
}

/// Projection of a geographic point onto a polyline, tracking both the projected
/// coordinate and its continuous position along the polyline (`segmentIndex + t`)
/// so forward vs. backward travel can be determined accurately.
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

class RouteService {
  static const double _defaultTransferThresholdMeters = 150.0;

  /// Get user's current location.
  static Future<Position?> getUserLocation() async {
    return await MapsService.getCurrentLocation();
  }

  /// Search independent `landmarks` collection by Arabic/English name or category,
  /// returning active landmarks along with the directional routes that pass through them.
  static Future<List<LandmarkSearchResult>> searchLandmarks({
    String query = '',
    LandmarkCategory? category,
    String cityId = 'sanaa',
  }) {
    return FirestoreService.searchLandmarks(
      query: query,
      category: category,
      cityId: cityId,
    );
  }

  /// Find nearby bus lines based on a [LatLng] coordinate using `walkingThreshold`
  /// from `settings/general` (unless an explicit [threshold] is provided).
  static Future<List<BusLine>> findNearbyBusLines(
    LatLng location, {
    double? threshold,
    String cityId = 'sanaa',
  }) async {
    final Position userPosition = Position(
      latitude: location.latitude,
      longitude: location.longitude,
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      heading: 0,
      speed: 0,
      speedAccuracy: 0,
      altitudeAccuracy: 0,
      headingAccuracy: 0,
    );

    return FirestoreService.getNearbyBusLines(
      userPosition,
      threshold: threshold,
      cityId: cityId,
    );
  }

  /// Find the closest point on a polyline to a given location.
  static LatLng findClosestPointOnPolyline(
    LatLng location,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) return location;
    return _projectOntoPolyline(location, polyline).point;
  }

  /// Projects [location] onto [polyline] and returns its exact projected point,
  /// continuous progress index (`0.0` to `polyline.length - 1`), and distance in meters.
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
      final double dist = Geolocator.distanceBetween(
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

      final double distance = Geolocator.distanceBetween(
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

  /// Calculate squared Euclidean distance in degrees for projection math.
  static double _distanceSquared(LatLng p1, LatLng p2) {
    return (p1.latitude - p2.latitude) * (p1.latitude - p2.latitude) +
        (p1.longitude - p2.longitude) * (p1.longitude - p2.longitude);
  }

  /// Find the nearest [Landmark] to a point on a bus line.
  static Landmark findNearestLandmark(LatLng point, List<Landmark> landmarks) {
    if (landmarks.isEmpty) {
      return Landmark.fromModel(
        LandmarkModel(
          landmarkId: 'unknown',
          cityId: 'sanaa',
          nameAr: 'موقع غير محدد',
          nameEn: 'Unknown Location',
          location: MapsService.latLngsToGeoPoints([point]).first,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          createdBy: 'system',
          updatedBy: 'system',
        ),
      );
    }

    Landmark nearest = landmarks.first;
    double minDistance = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      nearest.location.latitude,
      nearest.location.longitude,
    );

    for (final landmark in landmarks) {
      final double distance = Geolocator.distanceBetween(
        point.latitude,
        point.longitude,
        landmark.location.latitude,
        landmark.location.longitude,
      );

      if (distance < minDistance) {
        minDistance = distance;
        nearest = landmark;
      }
    }

    return nearest;
  }

  /// Find the nearest [LandmarkModel] from a list of models.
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
        location: MapsService.latLngsToGeoPoints([point]).first,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        createdBy: 'system',
        updatedBy: 'system',
      );
    }

    LandmarkModel nearest = landmarks.first;
    double minDistance = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      nearest.location.latitude,
      nearest.location.longitude,
    );

    for (final LandmarkModel lm in landmarks) {
      final double distance = Geolocator.distanceBetween(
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
      // Fallback if called on reversed points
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

  /// Expands all active [BusRouteComposite]s into directional candidates (`GO` and `BACK`).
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
              landmarks: comp.landmarksBack,
            ),
          );
        }
      }
    }
    return candidates;
  }

  /// Builds a rich [RouteSegment] between [boardingLocation] and [dropOffLocation]
  /// only if the passenger travels forward along [candidate] (`startProgress < endProgress`).
  static RouteSegment? _buildForwardSegment(
    _DirectionalCandidate candidate,
    LatLng boardingLocation,
    LatLng dropOffLocation,
  ) {
    final _PolylineProjection startProj =
        _projectOntoPolyline(boardingLocation, candidate.polyline);
    final _PolylineProjection endProj =
        _projectOntoPolyline(dropOffLocation, candidate.polyline);

    // Ensure the bus is traveling in the right direction (no backward travel!)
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
      fare: candidate.routeDirection.fare,
      segmentPolyline: segmentPolyline,
    );
  }

  /// Plan a route from [startLocation] to [endLocation] strictly using
  /// Architecture v1.1 models (`BusRouteComposite`, `RouteDirectionModel`,
  /// `LandmarkModel`, and `SettingsModel`).
  static Future<RouteResult> planRoute(
    LatLng startLocation,
    LatLng endLocation, {
    String cityId = 'sanaa',
  }) async {
    try {
      final SettingsModel settings = await FirestoreService.getSettings();
      final double walkingThreshold = settings.walkingThreshold.toDouble();
      final double transferThreshold = settings.transferThreshold.toDouble();

      final double directDistance = Geolocator.distanceBetween(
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
        return RouteResult(
          routeId: 'walking_route',
          segments: const [],
          totalDistanceMeters: directDistance,
          totalDistanceKm: km,
          totalEstimatedMinutes: walkMinutes,
          totalFare: const FareModel(amount: 0, currency: 'YER'),
          transferCount: 0,
          status: 'walking',
          message:
              'المسافة قصيرة (${MapsService.formatDistance(directDistance)}). يمكنك المشي مباشرة.',
        );
      }

      final List<BusRouteComposite> composites =
          await FirestoreService.getCompositeBusRoutes(cityId: cityId);
      final List<_DirectionalCandidate> allDirections =
          _expandDirectionalCandidates(composites);

      // Step 1: Filter directional routes near start and end within walkingThreshold
      final List<_DirectionalCandidate> startDirections = allDirections
          .where(
            (c) =>
                MapsService.calculateLatLngDistanceToPolyline(
                  startLocation,
                  c.polyline,
                ) <=
                walkingThreshold,
          )
          .toList();

      final List<_DirectionalCandidate> endDirections = allDirections
          .where(
            (c) =>
                MapsService.calculateLatLngDistanceToPolyline(
                  endLocation,
                  c.polyline,
                ) <=
                walkingThreshold,
          )
          .toList();

      if (startDirections.isEmpty) {
        return const RouteResult(
          routeId: 'no_route',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message: 'لا توجد خطوط باص قريبة من نقطة البداية',
        );
      }

      if (endDirections.isEmpty) {
        return const RouteResult(
          routeId: 'no_route',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message: 'لا توجد خطوط باص قريبة من نقطة النهاية',
        );
      }

      // Step 2: Check for Direct Routes in the correct forward direction (GO or BACK)
      final List<RouteSegment> directSegments = [];
      for (final startCand in startDirections) {
        final bool alsoNearEnd = endDirections.any(
          (e) =>
              e.routeDirection.directionId ==
              startCand.routeDirection.directionId,
        );
        if (!alsoNearEnd) continue;

        final RouteSegment? segment = _buildForwardSegment(
          startCand,
          startLocation,
          endLocation,
        );
        if (segment != null) {
          directSegments.add(segment);
        }
      }

      if (directSegments.isNotEmpty) {
        directSegments.sort(
          (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
        );
        final RouteSegment best = directSegments.first;
        return RouteResult(
          routeId: 'direct_${best.lineCode}_${best.direction.toFirestore()}',
          segments: [best],
          totalDistanceMeters: best.distanceMeters,
          totalDistanceKm: best.distanceKm,
          totalEstimatedMinutes: best.estimatedMinutes,
          totalFare: best.fare,
          transferCount: 0,
          status: 'success',
          message:
              'تم العثور على مسار مباشر عبر خط ${best.lineCode} (${best.displayNameAr})',
        );
      }

      // Step 3: Search for 1-Transfer and 2-Transfer Routes
      return _findTransferRoute(
        startDirections: startDirections,
        endDirections: endDirections,
        allDirections: allDirections,
        startLocation: startLocation,
        endLocation: endLocation,
        transferThresholdMeters: transferThreshold,
      );
    } catch (e) {
      debugPrint('Error planning route: $e');
      return const RouteResult(
        routeId: 'error',
        segments: [],
        totalDistanceMeters: 0,
        transferCount: 0,
        status: 'error',
        message: 'حدث خطأ أثناء تخطيط المسار',
      );
    }
  }

  /// Find optimal 1-transfer or 2-transfer route while respecting directional order.
  static RouteResult _findTransferRoute({
    required List<_DirectionalCandidate> startDirections,
    required List<_DirectionalCandidate> endDirections,
    required List<_DirectionalCandidate> allDirections,
    required LatLng startLocation,
    required LatLng endLocation,
    double transferThresholdMeters = _defaultTransferThresholdMeters,
  }) {
    final List<RouteCandidate> possibleRoutes = [];

    for (final startCand in startDirections) {
      for (final endCand in endDirections) {
        if (startCand.busLine.lineId == endCand.busLine.lineId) continue;

        final List<TransferPoint> directTransfers = _findTransferPoints(
          startCand.polyline,
          endCand.polyline,
          transferThresholdMeters: transferThresholdMeters,
        );

        for (final transfer in directTransfers) {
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

          possibleRoutes.add(
            RouteCandidate(
              segments: [seg1, seg2],
              totalDistance: seg1.distanceMeters + seg2.distanceMeters,
            ),
          );
        }

        // If no 1-transfer route between these two lines, try 2-transfer via an intermediate direction
        if (directTransfers.isEmpty) {
          for (final midCand in allDirections) {
            if (midCand.busLine.lineId == startCand.busLine.lineId ||
                midCand.busLine.lineId == endCand.busLine.lineId) {
              continue;
            }

            final List<TransferPoint> transfers1 = _findTransferPoints(
              startCand.polyline,
              midCand.polyline,
              transferThresholdMeters: transferThresholdMeters,
            );
            if (transfers1.isEmpty) continue;

            final List<TransferPoint> transfers2 = _findTransferPoints(
              midCand.polyline,
              endCand.polyline,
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

            possibleRoutes.add(
              RouteCandidate(
                segments: [seg1, seg2, seg3],
                totalDistance: seg1.distanceMeters +
                    seg2.distanceMeters +
                    seg3.distanceMeters,
              ),
            );
          }
        }
      }
    }

    // Sort priority: fewer transfers first, then shortest total distance
    possibleRoutes.sort((a, b) {
      if (a.segments.length != b.segments.length) {
        return a.segments.length.compareTo(b.segments.length);
      }
      return a.totalDistance.compareTo(b.totalDistance);
    });

    if (possibleRoutes.isNotEmpty) {
      final RouteCandidate bestRoute = possibleRoutes.first;

      double totalWalkingDistance = 0.0;
      for (int i = 0; i < bestRoute.segments.length - 1; i++) {
        final RouteSegment current = bestRoute.segments[i];
        final RouteSegment next = bestRoute.segments[i + 1];

        totalWalkingDistance += Geolocator.distanceBetween(
          current.endPoint.latitude,
          current.endPoint.longitude,
          next.startPoint.latitude,
          next.startPoint.longitude,
        );
      }

      final double totalKm = double.parse(
        (bestRoute.totalDistance / 1000.0).toStringAsFixed(2),
      );
      final int totalMinutes = bestRoute.segments.fold<int>(
        0,
        (sum, s) => sum + s.estimatedMinutes,
      );
      final num totalFareAmount = bestRoute.segments.fold<num>(
        0,
        (sum, s) => sum + s.fare.amount,
      );
      final String currency = bestRoute.segments.first.fare.currency;

      final String routeId =
          'route_${bestRoute.segments.map((s) => s.lineCode).join('_')}';
      final String message = bestRoute.segments.length > 1
          ? 'تم العثور على مسار مع ${bestRoute.segments.length - 1} تحويلة. مسافة المشي الإجمالية: ${MapsService.formatDistance(totalWalkingDistance)}'
          : 'تم العثور على مسار مباشر';

      return RouteResult(
        routeId: routeId,
        segments: bestRoute.segments,
        totalDistanceMeters: bestRoute.totalDistance,
        totalDistanceKm: totalKm,
        totalEstimatedMinutes: totalMinutes,
        totalFare: FareModel(amount: totalFareAmount, currency: currency),
        transferCount: bestRoute.segments.length - 1,
        status: 'success',
        message: message,
      );
    }

    return const RouteResult(
      routeId: 'no_transfer_route',
      segments: [],
      totalDistanceMeters: 0,
      transferCount: 0,
      status: 'error',
      message:
          'لا يمكن إيجاد مسار بين النقطتين. قد تكون المسافة بين خطوط الحافلات كبيرة جدًا أو غير متصلة',
    );
  }

  /// Find transfer points between two polylines using adaptive sampling
  /// and 30m duplicate suppression.
  static List<TransferPoint> _findTransferPoints(
    List<LatLng> polyline1,
    List<LatLng> polyline2, {
    double transferThresholdMeters = _defaultTransferThresholdMeters,
  }) {
    List<TransferPoint> transferPoints = [];

    final int skipRate1 = max(1, polyline1.length ~/ 20);
    final int skipRate2 = max(1, polyline2.length ~/ 20);

    for (int i = 0; i < polyline1.length; i += skipRate1) {
      final LatLng point1 = polyline1[i];

      for (int j = 0; j < polyline2.length; j += skipRate2) {
        final LatLng point2 = polyline2[j];

        final double distance = Geolocator.distanceBetween(
          point1.latitude,
          point1.longitude,
          point2.latitude,
          point2.longitude,
        );

        if (distance <= transferThresholdMeters) {
          bool isDuplicate = false;
          for (final existingPoint in transferPoints) {
            final double distToExisting1 = Geolocator.distanceBetween(
              point1.latitude,
              point1.longitude,
              existingPoint.pointOnLine1.latitude,
              existingPoint.pointOnLine1.longitude,
            );

            final double distToExisting2 = Geolocator.distanceBetween(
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

  /// Calculate the total Haversine distance of a polyline in meters.
  static double _calculatePolylineDistance(List<LatLng> polyline) {
    double distance = 0;
    for (int i = 0; i < polyline.length - 1; i++) {
      distance += Geolocator.distanceBetween(
        polyline[i].latitude,
        polyline[i].longitude,
        polyline[i + 1].latitude,
        polyline[i + 1].longitude,
      );
    }
    return distance;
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

  const RouteCandidate({
    required this.segments,
    required this.totalDistance,
  });
}
