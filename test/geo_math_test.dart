import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/services/maps_service.dart';
import 'package:busui/core/utils/geo_math.dart';

void main() {
  group('GeoMath Parity Tests', () {
    test(
      'haversineMeters matches Geolocator.distanceBetween bit-for-bit across 1,000 Sanaa pairs',
      () {
        final Random rng = Random(20261114);
        for (int i = 0; i < 1000; i++) {
          final double lat1 = 15.25 + rng.nextDouble() * 0.20;
          final double lng1 = 44.10 + rng.nextDouble() * 0.20;
          final double lat2 = 15.25 + rng.nextDouble() * 0.20;
          final double lng2 = 44.10 + rng.nextDouble() * 0.20;

          final double pureDist =
              GeoMath.haversineMeters(lat1, lng1, lat2, lng2);
          final double geoDist =
              Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

          expect(pureDist, equals(geoDist), reason: 'Pair #$i mismatch');
        }
      },
    );

    test('haversineMeters handles identical coordinates as 0.0', () {
      expect(
        GeoMath.haversineMeters(15.3694, 44.1910, 15.3694, 44.1910),
        equals(0.0),
      );
    });

    test(
      'calculateLatLngDistanceToPolyline matches MapsService across empty, single, and multi-segment polylines',
      () {
        const LatLng query = LatLng(15.3550, 44.1995);

        expect(
          GeoMath.calculateLatLngDistanceToPolyline(query, const <LatLng>[]),
          equals(
            MapsService.calculateLatLngDistanceToPolyline(
              query,
              const <LatLng>[],
            ),
          ),
        );

        const List<LatLng> single = <LatLng>[LatLng(15.3522, 44.1917)];
        expect(
          GeoMath.calculateLatLngDistanceToPolyline(query, single),
          equals(MapsService.calculateLatLngDistanceToPolyline(query, single)),
        );

        const List<LatLng> poly = <LatLng>[
          LatLng(15.3522, 44.1917),
          LatLng(15.3545, 44.1985),
          LatLng(15.3575, 44.2120),
        ];
        expect(
          GeoMath.calculateLatLngDistanceToPolyline(query, poly),
          equals(MapsService.calculateLatLngDistanceToPolyline(query, poly)),
        );
      },
    );

    test('formatDistance matches MapsService.formatDistance', () {
      for (final double d in <double>[0, 12, 499.4, 999.0, 1000, 1500, 4280]) {
        expect(GeoMath.formatDistance(d), equals(MapsService.formatDistance(d)));
      }
    });
  });
}
