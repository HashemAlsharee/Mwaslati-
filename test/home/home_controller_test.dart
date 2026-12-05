import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/firestore_service.dart';
import 'package:busui/core/services/maps_service.dart';
import 'package:busui/core/widgets/trip_details_widget.dart';
import 'package:busui/features/home/state/home_controller.dart';
import 'package:busui/features/home/state/user_location_notifier.dart';

Position _pos(double lat, double lng) {
  return Position(
    latitude: lat,
    longitude: lng,
    timestamp: DateTime(2026, 11, 14, 12),
    accuracy: 5,
    altitude: 0,
    heading: 0,
    speed: 0,
    speedAccuracy: 0,
    altitudeAccuracy: 0,
    headingAccuracy: 0,
  );
}

class _FakeTransportRepository implements ITransportRepository {
  final SanaaSeedDataset dataset;

  _FakeTransportRepository(this.dataset);

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<SettingsModel> getSettings({bool forceRefresh = false}) async =>
      dataset.settings;

  @override
  Future<List<BusRouteComposite>> getCompositeBusRoutes({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) async =>
      dataset.composites;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SanaaSeedDataset dataset;

  setUpAll(() {
    dataset = DatabaseSeederService.buildSanaaDataset();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('UserLocationNotifier', () {
    test('throttles updates unless BOTH >= 10m AND >= 2s elapsed', () {
      DateTime fakeNow = DateTime(2026, 11, 14, 12, 0, 0);
      final UserLocationNotifier notifier = UserLocationNotifier(
        now: () => fakeNow,
      );

      int emissions = 0;
      notifier.addListener(() => emissions++);

      final Position origin = _pos(15.3522, 44.1917);
      notifier.onCandidatePosition(origin, now: fakeNow);
      expect(notifier.value, equals(origin));
      expect(emissions, equals(1));

      // Moved 200m, but only 1s elapsed -> rejected.
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      notifier.onCandidatePosition(_pos(15.3540, 44.1917), now: fakeNow);
      expect(notifier.value, equals(origin));
      expect(emissions, equals(1));

      // 5s elapsed, but moved only ~1.1m -> rejected.
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      notifier.onCandidatePosition(_pos(15.35221, 44.1917), now: fakeNow);
      expect(notifier.value, equals(origin));
      expect(emissions, equals(1));

      // >= 2s elapsed AND moved ~50m -> accepted.
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      final Position moved = _pos(15.35265, 44.1917);
      notifier.onCandidatePosition(moved, now: fakeNow);
      expect(notifier.value, equals(moved));
      expect(emissions, equals(2));

      notifier.dispose();
    });

    test('processes stream events cleanly and stops listening on dispose',
        () async {
      final StreamController<Position> streamCtrl =
          StreamController<Position>();
      DateTime fakeNow = DateTime(2026, 11, 14, 12, 0, 0);

      final UserLocationNotifier notifier = UserLocationNotifier(
        streamFactory: () => streamCtrl.stream,
        now: () => fakeNow,
      );
      notifier.startListening();

      streamCtrl.add(_pos(15.3522, 44.1917));
      await Future<void>.delayed(Duration.zero);
      expect(notifier.value?.latitude, closeTo(15.3522, 1e-6));

      notifier.dispose();
      expect(streamCtrl.hasListener, isFalse);
      await streamCtrl.close();
    });
  });

  group('HomeController', () {
    test(
        'initialize loads nearby lines sorted by distance with a clean map (no polylines until focus)',
        () async {
      final LatLng firstLinePoint =
          BusLine.fromComposite(dataset.composites.first).polyline.first;

      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async =>
            _pos(firstLinePoint.latitude, firstLinePoint.longitude),
        fetchWalkingRoute: (LatLng user, List<LatLng> route) async =>
            WalkingRouteToLineResult(
          walkingPolyline: <LatLng>[user, route.first],
          boardingPoint: route.first,
        ),
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      final Position? pos = await controller.initialize();
      expect(pos, isNotNull);
      expect(controller.status, equals(HomeLoadStatus.ready));
      expect(controller.errorMessage, isNull);
      expect(controller.busLines, isNotEmpty);
      // Only user origin marker on clean overview map; zero bus polylines.
      expect(
        controller.mapLayers.value.markers
            .any((Marker m) => m.markerId.value == 'origin_user'),
        isTrue,
      );
      expect(controller.mapLayers.value.polylines, isEmpty);
      expect(controller.mapLayers.value.markers.length, equals(1));

      // Verify search and capacity filters.
      final String firstCap = controller.busLines.first.passengerCapacity;
      final String filterVal = firstCap.split('/').first;
      controller.setCapacityFilter(filterVal);
      expect(
        controller.filteredBusLines.any(
          (b) => b.lineId == controller.busLines.first.lineId,
        ),
        isTrue,
      );
      controller.setSearchQuery(controller.busLines.first.lineCode);
      expect(
        controller.filteredBusLines.any(
          (b) => b.lineId == controller.busLines.first.lineId,
        ),
        isTrue,
      );

      controller.dispose();
    });

    test('initialize reports Arabic error when location fails', () async {
      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async => null,
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      await controller.initialize();
      expect(controller.status, equals(HomeLoadStatus.error));
      expect(controller.errorMessage, equals('عذرًا، فشل تحديد موقعك الحالي.'));

      controller.dispose();
    });

    test('initialize reports empty nearby error when user is far from routes',
        () async {
      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async =>
            _pos(12.7855, 45.0187), // Aden
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      await controller.initialize();
      expect(controller.status, equals(HomeLoadStatus.error));
      expect(controller.errorMessage, equals('للأسف لا توجد باصات بالقرب منك.'));

      controller.dispose();
    });

    test('focusLineOnMap, direction selection, and reset preserve lineId state',
        () async {
      final BusLine firstLine = BusLine.fromComposite(dataset.composites.first);
      final LatLng anchor = firstLine.polyline.first;

      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async =>
            _pos(anchor.latitude, anchor.longitude),
        fetchWalkingRoute: (LatLng user, List<LatLng> route) async =>
            WalkingRouteToLineResult(
          walkingPolyline: <LatLng>[user, route.first],
          boardingPoint: route.first,
        ),
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      await controller.initialize();
      final BusLine target = controller.busLines.first;

      controller.toggleExpand(target.lineId);
      expect(controller.expandedLineId, equals(target.lineId));

      final LatLngBounds? bounds = await controller.focusLineOnMap(
        target,
        direction: 'go',
        busLineIndex: 0,
      );
      expect(bounds, isNotNull);
      expect(controller.focusedLineId, equals(target.lineId));
      expect(
        controller.mapLayers.value.polylines
            .map((Polyline p) => p.polylineId.value),
        containsAll(<String>[
          'route_${target.lineId}_go',
          'walking_directions',
        ]),
      );
      expect(
        controller.mapLayers.value.markers.map((Marker m) => m.markerId.value),
        containsAll(<String>['origin_user', 'boarding_point']),
      );

      // Switching direction while focused automatically re-focuses map layers.
      await controller.selectDirection(target, 'back', busLineIndex: 0);
      expect(controller.directionFor(target.lineId), equals('back'));
      expect(
        controller.mapLayers.value.polylines
            .any((Polyline p) => p.polylineId.value == 'route_${target.lineId}_back'),
        isTrue,
      );

      controller.resetAllNearbyLinesOnMap();
      expect(controller.focusedLineId, isNull);
      expect(controller.mapLayers.value.polylines, isEmpty);
      expect(controller.mapLayers.value.markers.length, equals(1));

      controller.dispose();
    });

    test('landmarksFor memoises calculations per (lineId, direction, roundedLoc)',
        () async {
      final BusLine firstLine = BusLine.fromComposite(dataset.composites.first);
      final LatLng anchor = firstLine.polyline.first;

      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async =>
            _pos(anchor.latitude, anchor.longitude),
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      await controller.initialize();
      final BusLine target = controller.busLines.first;

      final List<LandmarkDistanceInfo> firstCall =
          controller.landmarksFor(target, 'go');
      final List<LandmarkDistanceInfo> secondCall =
          controller.landmarksFor(target, 'go');

      expect(identical(firstCall, secondCall), isTrue);
      expect(controller.landmarksComputeCount, equals(1));

      // Moving > 20m clears cache and computes once for the new coordinates.
      controller.locationNotifier.updateNow(
        _pos(anchor.latitude + 0.001, anchor.longitude + 0.001),
      );
      final List<LandmarkDistanceInfo> thirdCall =
          controller.landmarksFor(target, 'go');
      expect(identical(firstCall, thirdCall), isFalse);
      expect(controller.landmarksComputeCount, equals(2));

      controller.dispose();
    });

    test('updateSheetExtent updates mapPadding only at snap detents', () {
      final HomeController controller = HomeController(
        repository: _FakeTransportRepository(dataset),
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );

      final double initial = controller.mapBottomPadding;
      // Intermediate drag extent -> ignored.
      expect(controller.updateSheetExtent(0.31, 800), isFalse);
      expect(controller.mapBottomPadding, equals(initial));

      // Settled on 0.42 detent -> updated cleanly.
      expect(controller.updateSheetExtent(0.42, 800), isTrue);
      expect(controller.mapBottomPadding, closeTo(336.0, 0.1));

      // Tall detent 0.85 -> capped at 0.42 so map bounds stay valid.
      controller.updateSheetExtent(0.18, 800);
      expect(controller.updateSheetExtent(0.85, 800), isTrue);
      expect(controller.mapBottomPadding, closeTo(336.0, 0.1));

      controller.dispose();
    });
  });
}
