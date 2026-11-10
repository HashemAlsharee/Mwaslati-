import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../utils/polyline_codec.dart';

class WalkingRouteToLineResult {
  final List<LatLng> walkingPolyline;
  final LatLng boardingPoint;

  const WalkingRouteToLineResult({
    required this.walkingPolyline,
    required this.boardingPoint,
  });
}

class MapsService {
  /// Get the Google Maps API key
  static String get apiKey {
    try {
      return AppConstants.googleMapsApiKey;
    } catch (_) {
      return '';
    }
  }

  static Future<Position?>? _inFlightLocationRequest;
  static final Map<String, List<LatLng>> _walkingRouteCache =
      <String, List<LatLng>>{};

  /// Get current user real-time location with high accuracy, deduplicating
  /// concurrent requests to prevent Geolocator permission race conditions.
  static Future<Position?> getCurrentLocation({
    bool forceFresh = false,
  }) async {
    if (!forceFresh && _inFlightLocationRequest != null) {
      return _inFlightLocationRequest!;
    }

    _inFlightLocationRequest = _fetchCurrentLocationInternal();
    try {
      return await _inFlightLocationRequest;
    } finally {
      _inFlightLocationRequest = null;
    }
  }

  static Future<Position?> _fetchCurrentLocationInternal() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.bestForNavigation,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (e) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Stream of real-time high-accuracy user location updates.
  static Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  /// Create initial camera position
  static CameraPosition getInitialCameraPosition() {
    return const CameraPosition(
      target: LatLng(
        AppConstants.defaultLatitude,
        AppConstants.defaultLongitude,
      ),
      zoom: AppConstants.defaultZoom,
    );
  }

  /// Create camera position from coordinates
  static CameraPosition createCameraPosition(
    double latitude,
    double longitude, {
    double zoom = 12.0,
  }) {
    return CameraPosition(
      target: LatLng(latitude, longitude),
      zoom: zoom,
    );
  }

  /// Calculate distance between two points using Haversine formula
  static double calculateDistance(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  /// Calculate distance from user [Position] to a bus line polyline
  static double calculateDistanceToPolyline(
    Position userLocation,
    List<LatLng> polyline,
  ) {
    return calculateLatLngDistanceToPolyline(
      LatLng(userLocation.latitude, userLocation.longitude),
      polyline,
    );
  }

  /// Calculate distance from a [LatLng] point to a bus line polyline
  static double calculateLatLngDistanceToPolyline(
    LatLng point,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) return double.infinity;
    if (polyline.length == 1) {
      return Geolocator.distanceBetween(
        point.latitude,
        point.longitude,
        polyline.first.latitude,
        polyline.first.longitude,
      );
    }

    double minDistance = double.infinity;

    for (int i = 0; i < polyline.length - 1; i++) {
      final double distance = _distanceToLineSegment(
        point.latitude,
        point.longitude,
        polyline[i].latitude,
        polyline[i].longitude,
        polyline[i + 1].latitude,
        polyline[i + 1].longitude,
      );

      if (distance < minDistance) {
        minDistance = distance;
      }
    }

    return minDistance;
  }

  /// Calculate distance from point to line segment
  static double _distanceToLineSegment(
    double px,
    double py,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    final double A = px - x1;
    final double B = py - y1;
    final double C = x2 - x1;
    final double D = y2 - y1;

    final double dot = A * C + B * D;
    final double lenSq = C * C + D * D;

    if (lenSq == 0) {
      return Geolocator.distanceBetween(px, py, x1, y1);
    }

    final double param = dot / lenSq;

    double xx, yy;
    if (param < 0) {
      xx = x1;
      yy = y1;
    } else if (param > 1) {
      xx = x2;
      yy = y2;
    } else {
      xx = x1 + param * C;
      yy = y1 + param * D;
    }

    return Geolocator.distanceBetween(px, py, xx, yy);
  }

  /// Check if a bus line is nearby (within threshold)
  static bool isBusLineNearby(
    Position userLocation,
    List<LatLng> polyline, {
    double threshold = 500,
  }) {
    final double distance = calculateDistanceToPolyline(userLocation, polyline);
    return distance <= threshold;
  }

  /// Format distance for display in Arabic (`م` / `كم`)
  static String formatDistance(double distanceInMeters) {
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.toStringAsFixed(0)} م';
    } else {
      final double distanceInKm = distanceInMeters / 1000;
      return '${distanceInKm.toStringAsFixed(1)} كم';
    }
  }

  /// Parse a hex color string (e.g. `#1976D2`) into a Flutter [Color].
  static Color parseHexColor(String hexColor, {Color fallback = Colors.blue}) {
    try {
      String cleaned = hexColor.trim().replaceAll('#', '');
      if (cleaned.length == 6) {
        cleaned = 'FF$cleaned';
      }
      if (cleaned.length == 8) {
        return Color(int.parse(cleaned, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  /// Calculate [LatLngBounds] enclosing a list of [LatLng] points.
  static LatLngBounds boundsFromLatLngList(List<LatLng> list) {
    if (list.isEmpty) {
      const LatLng center = LatLng(
        AppConstants.defaultLatitude,
        AppConstants.defaultLongitude,
      );
      return LatLngBounds(southwest: center, northeast: center);
    }
    double x0 = list.first.latitude, x1 = list.first.latitude;
    double y0 = list.first.longitude, y1 = list.first.longitude;
    for (final LatLng latLng in list) {
      if (latLng.latitude > x1) x1 = latLng.latitude;
      if (latLng.latitude < x0) x0 = latLng.latitude;
      if (latLng.longitude > y1) y1 = latLng.longitude;
      if (latLng.longitude < y0) y0 = latLng.longitude;
    }
    return LatLngBounds(
      southwest: LatLng(x0, y0),
      northeast: LatLng(x1, y1),
    );
  }

  /// Snap a [LatLng] coordinate to the nearest road using OpenStreetMap/OSRM
  /// or Google Roads API.
  static Future<LatLng> snapToRoad(LatLng point) async {
    final List<String> osrmNearestUrls = <String>[
      'https://routing.openstreetmap.de/routed-foot/nearest/v1/foot/${point.longitude},${point.latitude}?number=1',
      'https://router.project-osrm.org/nearest/v1/foot/${point.longitude},${point.latitude}?number=1',
    ];

    for (final String url in osrmNearestUrls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final Map<String, dynamic> data =
              json.decode(response.body) as Map<String, dynamic>;
          final List<dynamic>? waypoints = data['waypoints'] as List<dynamic>?;
          if (waypoints != null && waypoints.isNotEmpty) {
            final List<dynamic>? loc =
                waypoints.first['location'] as List<dynamic>?;
            if (loc != null && loc.length >= 2) {
              return LatLng(
                (loc[1] as num).toDouble(),
                (loc[0] as num).toDouble(),
              );
            }
          }
        }
      } catch (_) {}
    }

    try {
      final String key = apiKey;
      if (key.isNotEmpty) {
        final String url =
            'https://roads.googleapis.com/v1/snapToRoads?path=${point.latitude},${point.longitude}&key=$key';
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['snappedPoints'] != null &&
              data['snappedPoints'].isNotEmpty) {
            final snapped = data['snappedPoints'][0]['location'];
            return LatLng(
              (snapped['latitude'] as num).toDouble(),
              (snapped['longitude'] as num).toDouble(),
            );
          }
        }
      }
    } catch (e) {
      try {
        FirebaseCrashlytics.instance.recordError(
          e,
          StackTrace.current,
          reason: 'Roads API request failed',
        );
      } catch (_) {
        debugPrint('HTTP request to Roads API failed: $e');
      }
    }
    return point;
  }

  /// Fetch a street-following walking polyline between [origin] and [destination]
  /// so the dashed walking route follows actual streets and sidewalks instead of
  /// cutting through buildings or closed blocks.
  ///
  /// Uses OpenStreetMap/OSRM pedestrian & street routing (which covers Yemen's
  /// street network in full) as well as Google Directions API, and caches results.
  static Future<List<LatLng>> getDirectionsPolyline(
    LatLng origin,
    LatLng destination,
  ) async {
    final double directMeters = calculateDistance(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );
    if (directMeters <= 5.0) {
      return <LatLng>[origin, destination];
    }

    final String cacheKey =
        '${origin.latitude.toStringAsFixed(5)},${origin.longitude.toStringAsFixed(5)}'
        '->${destination.latitude.toStringAsFixed(5)},${destination.longitude.toStringAsFixed(5)}';
    final List<LatLng>? cached = _walkingRouteCache[cacheKey];
    if (cached != null && cached.length >= 2) {
      return List<LatLng>.from(cached);
    }

    // 1. Query OpenStreetMap / OSRM street routers (full road & alley coverage in Yemen)
    final List<String> osrmUrls = <String>[
      'https://routing.openstreetmap.de/routed-foot/route/v1/foot/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}?overview=full&geometries=polyline&steps=false',
      'https://router.project-osrm.org/route/v1/foot/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}?overview=full&geometries=polyline&steps=false',
      'https://routing.openstreetmap.de/routed-car/route/v1/driving/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}?overview=full&geometries=polyline&steps=false',
    ];

    for (final String url in osrmUrls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final Map<String, dynamic> data =
              json.decode(response.body) as Map<String, dynamic>;
          final List<dynamic>? routes = data['routes'] as List<dynamic>?;
          if (routes != null && routes.isNotEmpty) {
            final String? encoded = routes.first['geometry'] as String?;
            if (encoded != null && encoded.isNotEmpty) {
              final List<LatLng> decoded =
                  PolylineCodec.decodePolyline(encoded);
              if (decoded.isNotEmpty) {
                final List<LatLng> aligned = _alignRoadPolylineEndpoints(
                  decoded,
                  origin: origin,
                  destination: destination,
                );
                _walkingRouteCache[cacheKey] = aligned;
                return List<LatLng>.from(aligned);
              }
            }
          }
        }
      } catch (e) {
        debugPrint('OSRM walking route attempt failed: $e');
      }
    }

    // 2. Fallback to Google Directions API (walking / driving)
    final String key = apiKey;
    if (key.isNotEmpty) {
      for (final String mode in const <String>['walking', 'driving']) {
        final String url =
            'https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${destination.latitude},${destination.longitude}&mode=$mode&key=$key';
        try {
          final response = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 5));
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
              final String points =
                  data['routes'][0]['overview_polyline']['points'] as String;
              final List<LatLng> decoded = PolylineCodec.decodePolyline(points);
              if (decoded.isNotEmpty) {
                final List<LatLng> aligned = _alignRoadPolylineEndpoints(
                  decoded,
                  origin: origin,
                  destination: destination,
                );
                _walkingRouteCache[cacheKey] = aligned;
                return List<LatLng>.from(aligned);
              }
            }
          }
        } catch (e) {
          debugPrint(
            'Directions API ($mode) fallback to direct walking path: $e',
          );
        }
      }
    }

    // 3. Offline / unreachable fallback
    return <LatLng>[origin, destination];
  }

  /// Computes a street-following walking path from [userLocation] to [routePolyline]
  /// and trims any redundant tail where the walking route already travels along
  /// the bus line itself, returning the exact street intersection as [boardingPoint].
  static Future<WalkingRouteToLineResult> getWalkingRouteToBusLine(
    LatLng userLocation,
    List<LatLng> routePolyline,
  ) async {
    if (routePolyline.isEmpty) {
      return WalkingRouteToLineResult(
        walkingPolyline: <LatLng>[userLocation],
        boardingPoint: userLocation,
      );
    }

    final LatLng geometricClosest =
        _closestPointOnPolyline(userLocation, routePolyline);
    final List<LatLng> rawWalking =
        await getDirectionsPolyline(userLocation, geometricClosest);

    if (rawWalking.length < 2) {
      return WalkingRouteToLineResult(
        walkingPolyline: <LatLng>[userLocation, geometricClosest],
        boardingPoint: geometricClosest,
      );
    }

    // Check if the road-following path reaches the bus line earlier at an
    // intersection and then walks parallel along the bus line to geometricClosest.
    const double onBusLineThresholdMeters = 16.0;
    int firstOnBusLineIndex = rawWalking.length - 1;
    for (int i = rawWalking.length - 1; i >= 1; i--) {
      final double distToBusLine = calculateLatLngDistanceToPolyline(
        rawWalking[i],
        routePolyline,
      );
      if (distToBusLine <= onBusLineThresholdMeters) {
        firstOnBusLineIndex = i;
      } else {
        break;
      }
    }

    final List<LatLng> trimmed =
        rawWalking.sublist(0, firstOnBusLineIndex + 1);
    final LatLng finalBoardingPoint =
        _closestPointOnPolyline(trimmed.last, routePolyline);

    final double endGap = calculateDistance(
      trimmed.last.latitude,
      trimmed.last.longitude,
      finalBoardingPoint.latitude,
      finalBoardingPoint.longitude,
    );
    if (endGap <= 1.5) {
      trimmed[trimmed.length - 1] = finalBoardingPoint;
    } else {
      trimmed.add(finalBoardingPoint);
    }

    return WalkingRouteToLineResult(
      walkingPolyline: trimmed,
      boardingPoint: finalBoardingPoint,
    );
  }

  /// Aligns the decoded road polyline with [origin] and [destination] without
  /// creating sharp backtracking hooks when a marker is slightly off the street centerline.
  static List<LatLng> _alignRoadPolylineEndpoints(
    List<LatLng> roadPoints, {
    required LatLng origin,
    required LatLng destination,
  }) {
    if (roadPoints.isEmpty) {
      return <LatLng>[origin, destination];
    }

    final List<LatLng> result = List<LatLng>.from(roadPoints);

    // Deduplicate consecutive identical points
    for (int i = result.length - 1; i > 0; i--) {
      final double stepDist = calculateDistance(
        result[i - 1].latitude,
        result[i - 1].longitude,
        result[i].latitude,
        result[i].longitude,
      );
      if (stepDist < 0.8) {
        result.removeAt(i);
      }
    }

    final double startGap = calculateDistance(
      origin.latitude,
      origin.longitude,
      result.first.latitude,
      result.first.longitude,
    );
    if (startGap <= 2.0) {
      result[0] = origin;
    } else if (startGap <= 30.0) {
      if (result.length >= 2) {
        final LatLng projectedStart =
            _projectPointOnSegment(origin, result[0], result[1]);
        final double projDistToFirst = calculateDistance(
          projectedStart.latitude,
          projectedStart.longitude,
          result[0].latitude,
          result[0].longitude,
        );
        if (projDistToFirst > 1.0) {
          result[0] = projectedStart;
        }
      }
      result.insert(0, origin);
    }

    final double endGap = calculateDistance(
      destination.latitude,
      destination.longitude,
      result.last.latitude,
      result.last.longitude,
    );
    if (endGap <= 2.0) {
      result[result.length - 1] = destination;
    } else if (endGap <= 30.0) {
      if (result.length >= 2) {
        final LatLng projectedEnd = _projectPointOnSegment(
          destination,
          result[result.length - 2],
          result.last,
        );
        final double projDistToLast = calculateDistance(
          projectedEnd.latitude,
          projectedEnd.longitude,
          result.last.latitude,
          result.last.longitude,
        );
        if (projDistToLast > 1.0) {
          result[result.length - 1] = projectedEnd;
        }
      }
      result.add(destination);
    }

    return result;
  }

  static LatLng _projectPointOnSegment(LatLng p, LatLng a, LatLng b) {
    final double dx = b.latitude - a.latitude;
    final double dy = b.longitude - a.longitude;
    final double lenSq = dx * dx + dy * dy;
    if (lenSq <= 0) return a;
    final double t =
        (((p.latitude - a.latitude) * dx + (p.longitude - a.longitude) * dy) /
                lenSq)
            .clamp(0.0, 1.0);
    return LatLng(a.latitude + t * dx, a.longitude + t * dy);
  }

  static LatLng _closestPointOnPolyline(LatLng point, List<LatLng> polyline) {
    if (polyline.isEmpty) return point;
    if (polyline.length == 1) return polyline.first;

    double minDistance = double.infinity;
    LatLng bestPoint = polyline.first;

    for (int i = 0; i < polyline.length - 1; i++) {
      final LatLng candidate =
          _projectPointOnSegment(point, polyline[i], polyline[i + 1]);
      final double dist = calculateDistance(
        point.latitude,
        point.longitude,
        candidate.latitude,
        candidate.longitude,
      );
      if (dist < minDistance) {
        minDistance = dist;
        bestPoint = candidate;
      }
    }
    return bestPoint;
  }

  /// Convert GeoPoint to LatLng
  static LatLng geoPointToLatLng(dynamic geoPoint) {
    if (geoPoint is GeoPoint) {
      return LatLng(geoPoint.latitude, geoPoint.longitude);
    }
    if (geoPoint is Map<String, dynamic>) {
      return LatLng(
        (geoPoint['latitude'] as num).toDouble(),
        (geoPoint['longitude'] as num).toDouble(),
      );
    }
    return const LatLng(
      AppConstants.defaultLatitude,
      AppConstants.defaultLongitude,
    );
  }

  /// Convert list of GeoPoints to list of LatLng
  static List<LatLng> geoPointsToLatLngs(List<dynamic> geoPoints) {
    return geoPoints.map((point) => geoPointToLatLng(point)).toList();
  }

  static List<GeoPoint> latLngsToGeoPoints(List<LatLng> latLngs) {
    return latLngs
        .map((latLng) => GeoPoint(latLng.latitude, latLng.longitude))
        .toList();
  }
}
