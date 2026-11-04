import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/services/maps_service.dart';
import 'package:busui/core/utils/polyline_codec.dart';

void main() {
  group('Maps Service & PolylineCodec Tests', () {
    test('getInitialCameraPosition returns valid Sanaa camera position', () {
      final cameraPosition = MapsService.getInitialCameraPosition();
      expect(cameraPosition, isNotNull);
      expect(cameraPosition.target.latitude, closeTo(15.3694, 0.0001));
      expect(cameraPosition.target.longitude, closeTo(44.1910, 0.0001));
      expect(cameraPosition.zoom, equals(12.0));
    });

    test('createCameraPosition returns valid camera position', () {
      const latitude = 15.3522;
      const longitude = 44.1917;
      const zoom = 15.0;

      final cameraPosition =
          MapsService.createCameraPosition(latitude, longitude, zoom: zoom);
      expect(cameraPosition, isNotNull);
      expect(cameraPosition.target.latitude, equals(latitude));
      expect(cameraPosition.target.longitude, equals(longitude));
      expect(cameraPosition.zoom, equals(zoom));
    });

    test('calculateDistance returns valid distance', () {
      const startLat = 15.3522;
      const startLng = 44.1917;
      const endLat = 15.3575;
      const endLng = 44.2120;

      final distance =
          MapsService.calculateDistance(startLat, startLng, endLat, endLng);
      expect(distance, isA<double>());
      expect(distance, greaterThan(0));
    });

    test('formatDistance formats correctly for meters and kilometers', () {
      expect(MapsService.formatDistance(500.0), equals('500 م'));
      expect(MapsService.formatDistance(1500.0), equals('1.5 كم'));
    });

    test('PolylineCodec encodes and decodes losslessly', () {
      const points = [
        LatLng(15.35220, 44.19170),
        LatLng(15.35450, 44.19850),
        LatLng(15.35600, 44.20400),
        LatLng(15.35750, 44.21200),
      ];

      final encoded = PolylineCodec.encodePolyline(points);
      expect(encoded, isNotEmpty);

      final decoded = PolylineCodec.decodePolyline(encoded);
      expect(decoded, hasLength(points.length));
      for (int i = 0; i < points.length; i++) {
        expect(decoded[i].latitude, closeTo(points[i].latitude, 1e-5));
        expect(decoded[i].longitude, closeTo(points[i].longitude, 1e-5));
      }
    });
  });
}
