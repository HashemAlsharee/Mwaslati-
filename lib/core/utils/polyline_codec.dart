import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Pure utility class for encoding and decoding Google Maps polylines
/// following the official Google Encoded Polyline Algorithm Format.
class PolylineCodec {
  const PolylineCodec._();

  /// Encodes a list of [LatLng] coordinates into a Google encoded polyline string.
  static String encodePolyline(List<LatLng> points) {
    if (points.isEmpty) return '';

    final StringBuffer result = StringBuffer();
    int prevLat = 0;
    int prevLng = 0;

    for (final LatLng point in points) {
      final int lat = (point.latitude * 1e5).round();
      final int lng = (point.longitude * 1e5).round();

      final int dLat = lat - prevLat;
      final int dLng = lng - prevLng;

      _encodeValue(dLat, result);
      _encodeValue(dLng, result);

      prevLat = lat;
      prevLng = lng;
    }

    return result.toString();
  }

  /// Decodes a Google encoded polyline [encoded] string into a list of [LatLng] coordinates.
  static List<LatLng> decodePolyline(String encoded) {
    if (encoded.isEmpty) return [];

    final List<LatLng> polyline = [];
    int index = 0;
    final int len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < len);
      final int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      if (index >= len) break;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < len);
      final int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      polyline.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return polyline;
  }

  static void _encodeValue(int value, StringBuffer buffer) {
    int v = value < 0 ? ~(value << 1) : (value << 1);
    while (v >= 0x20) {
      buffer.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    buffer.writeCharCode(v + 63);
  }
}
