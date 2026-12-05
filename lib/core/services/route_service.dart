import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../utils/geo_math.dart';
import '../widgets/trip_details_widget.dart';
import 'firestore_service.dart';
import 'maps_service.dart';
import 'route_engine.dart';

export 'route_engine.dart'
    show
        RouteCandidate,
        RouteEngine,
        RouteEngineInput,
        RouteResult,
        RouteSegment,
        TransferPoint;

class RouteService {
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
    return RouteEngine.findClosestPointOnPolyline(location, polyline);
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
    double minDistance = GeoMath.haversineMeters(
      point.latitude,
      point.longitude,
      nearest.location.latitude,
      nearest.location.longitude,
    );

    for (final landmark in landmarks) {
      final double distance = GeoMath.haversineMeters(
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

  /// Extract a segment of a polyline between two points in forward order.
  static List<LatLng> extractPolylineSegment(
    List<LatLng> polyline,
    LatLng startPoint,
    LatLng endPoint,
  ) {
    return RouteEngine.extractPolylineSegment(polyline, startPoint, endPoint);
  }

  /// Plan up to [maxResults] distinct route alternatives from [startLocation] to
  /// [endLocation] strictly using Architecture v1.1 models inside a background isolate.
  static Future<List<RouteResult>> planRoutes(
    LatLng startLocation,
    LatLng endLocation, {
    String cityId = 'sanaa',
    int maxResults = 3,
  }) async {
    try {
      final SettingsModel settings = await FirestoreService.getSettings();
      final double walkingThreshold = settings.walkingThreshold.toDouble();
      final double transferThreshold = settings.transferThreshold.toDouble();

      final double directDistance = GeoMath.haversineMeters(
        startLocation.latitude,
        startLocation.longitude,
        endLocation.latitude,
        endLocation.longitude,
      );

      final List<BusRouteComposite> composites =
          directDistance < walkingThreshold
              ? const <BusRouteComposite>[]
              : await FirestoreService.getCompositeBusRoutes(cityId: cityId);

      final RouteEngineInput input = RouteEngineInput(
        startLocation: startLocation,
        endLocation: endLocation,
        composites: composites,
        walkingThreshold: walkingThreshold,
        transferThreshold: transferThreshold,
      );

      return await Isolate.run(
        () => RouteEngine.computeAlternatives(input, maxResults: maxResults),
      );
    } catch (e) {
      debugPrint('Error planning routes: $e');
      return const <RouteResult>[
        RouteResult(
          routeId: 'error',
          segments: [],
          totalDistanceMeters: 0,
          transferCount: 0,
          status: 'error',
          message: 'حدث خطأ أثناء تخطيط المسار',
        ),
      ];
    }
  }

  /// Plan a single optimal route from [startLocation] to [endLocation].
  static Future<RouteResult> planRoute(
    LatLng startLocation,
    LatLng endLocation, {
    String cityId = 'sanaa',
  }) async {
    final List<RouteResult> results = await planRoutes(
      startLocation,
      endLocation,
      cityId: cityId,
      maxResults: 1,
    );
    return results.first;
  }
}
