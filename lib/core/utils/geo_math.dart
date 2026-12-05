import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Pure-Dart geospatial math with zero platform-channel dependencies so
/// route computation can run safely inside background isolates.
abstract final class GeoMath {
  /// Exact Haversine distance in meters matching
  /// `GeolocatorPlatform.distanceBetween` operation-for-operation.
  static double haversineMeters(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    const double earthRadius = 6378137.0;
    final double dLat = _toRadians(endLatitude - startLatitude);
    final double dLon = _toRadians(endLongitude - startLongitude);

    final double a = pow(sin(dLat / 2), 2) +
        pow(sin(dLon / 2), 2) *
            cos(_toRadians(startLatitude)) *
            cos(_toRadians(endLatitude));
    final double c = 2 * asin(sqrt(a));

    return earthRadius * c;
  }

  static double _toRadians(double degree) {
    return degree * pi / 180;
  }

  /// Calculates the minimum distance in meters from [point] to [polyline].
  static double calculateLatLngDistanceToPolyline(
    LatLng point,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) return double.infinity;
    if (polyline.length == 1) {
      return haversineMeters(
        point.latitude,
        point.longitude,
        polyline.first.latitude,
        polyline.first.longitude,
      );
    }

    double minDistance = double.infinity;

    for (int i = 0; i < polyline.length - 1; i++) {
      final double distance = distanceToLineSegment(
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

  /// Calculates the distance in meters from `(px, py)` to segment `(x1, y1)-(x2, y2)`.
  static double distanceToLineSegment(
    double px,
    double py,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    final double a = px - x1;
    final double b = py - y1;
    final double c = x2 - x1;
    final double d = y2 - y1;

    final double dot = a * c + b * d;
    final double lenSq = c * c + d * d;

    if (lenSq == 0) {
      return haversineMeters(px, py, x1, y1);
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
      xx = x1 + param * c;
      yy = y1 + param * d;
    }

    return haversineMeters(px, py, xx, yy);
  }

  /// Formats distance in Arabic (`م` / `كم`) matching `MapsService.formatDistance`.
  static String formatDistance(double distanceInMeters) {
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.toStringAsFixed(0)} م';
    } else {
      final double distanceInKm = distanceInMeters / 1000;
      return '${distanceInKm.toStringAsFixed(1)} كم';
    }
  }
}
