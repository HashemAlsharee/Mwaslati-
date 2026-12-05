import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/route_service.dart';

void main() {
  group('RouteEngine Isolate & Golden Parity Tests', () {
    late SanaaSeedDataset dataset;

    setUpAll(() {
      dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test(
      'RouteService.planRoutes (Isolate.run) produces identical JSON to RouteEngine.computeAlternatives across sampled landmark O/D pairs',
      () async {
        final double walkingThreshold =
            dataset.settings.walkingThreshold.toDouble();
        final double transferThreshold =
            dataset.settings.transferThreshold.toDouble();

        final List<LandmarkModel> sampled = dataset.landmarks.take(8).toList();
        int verifiedPairs = 0;

        for (final origin in sampled) {
          for (final dest in sampled) {
            final LatLng start = origin.latLng;
            final LatLng end = dest.latLng;

            final List<RouteResult> asyncIsolateResults =
                await RouteService.planRoutes(start, end, maxResults: 3);
            final List<RouteResult> syncEngineResults =
                RouteEngine.computeAlternatives(
              RouteEngineInput(
                startLocation: start,
                endLocation: end,
                composites: dataset.composites,
                walkingThreshold: walkingThreshold,
                transferThreshold: transferThreshold,
              ),
              maxResults: 3,
            );

            expect(
              asyncIsolateResults.map((r) => r.toJson()).toList(),
              equals(syncEngineResults.map((r) => r.toJson()).toList()),
              reason:
                  'Mismatch for ${origin.landmarkId} -> ${dest.landmarkId}',
            );
            verifiedPairs++;
          }
        }

        expect(verifiedPairs, equals(sampled.length * sampled.length));
      },
    );

    test('handles error conditions outside network cleanly inside Isolate',
        () async {
      final RouteResult farAway = await RouteService.planRoute(
        const LatLng(12.7855, 45.0187), // Aden (no Sanaa lines nearby)
        const LatLng(15.35041, 44.21497),
      );
      expect(farAway.status, equals('error'));
      expect(farAway.message, equals('لا توجد خطوط باص قريبة من نقطة البداية'));
    });
  });
}
