import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../utils/polyline_codec.dart';

class MapsService {
  /// Get the Google Maps API key
  static String get apiKey => AppConstants.googleMapsApiKey;

  static Future<Position?>? _inFlightLocationRequest;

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

  /// Snap a [LatLng] coordinate to the nearest road using Google Roads API.
  static Future<LatLng> snapToRoad(LatLng point) async {
    try {
      final String key = AppConstants.googleMapsApiKey;
      final String url =
          'https://roads.googleapis.com/v1/snapToRoads?path=${point.latitude},${point.longitude}&key=$key';
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['snappedPoints'] != null && data['snappedPoints'].isNotEmpty) {
          final snapped = data['snappedPoints'][0]['location'];
          return LatLng(
            (snapped['latitude'] as num).toDouble(),
            (snapped['longitude'] as num).toDouble(),
          );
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

  /// Fetch walking or driving directions polyline between [origin] and [destination]
  /// using Google Directions API and decode via [PolylineCodec].
  ///
  /// Gracefully falls back to a direct walking segment `[origin, destination]`
  /// when Google Directions API returns `ZERO_RESULTS` (common in Yemen) or is offline.
  static Future<List<LatLng>> getDirectionsPolyline(
    LatLng origin,
    LatLng destination,
  ) async {
    final String key = AppConstants.googleMapsApiKey;
    if (key.isEmpty) {
      return <LatLng>[origin, destination];
    }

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
              return decoded;
            }
          }
        }
      } catch (e) {
        debugPrint('Directions API ($mode) fallback to direct walking path: $e');
      }
    }

    // Fallback: direct walking line from user's location to the nearest boarding point
    return <LatLng>[origin, destination];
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
