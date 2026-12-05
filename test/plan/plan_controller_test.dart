import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/services/google_places_service.dart';
import 'package:busui/core/services/route_engine.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/widgets/trip_details_widget.dart';
import 'package:busui/features/plan/state/landmark_search_controller.dart';
import 'package:busui/features/plan/state/plan_controller.dart';
import 'package:busui/features/plan/widgets/landmark_suggestions.dart';
import 'package:busui/features/plan/widgets/quick_actions_row.dart';

LandmarkSearchResult _makeLandmarkResult({
  required String id,
  required String nameAr,
  required String nameEn,
  required double lat,
  required double lng,
}) {
  final DateTime now = DateTime(2026, 11, 14, 12);
  return LandmarkSearchResult(
    landmark: LandmarkModel(
      landmarkId: id,
      cityId: 'sanaa',
      nameAr: nameAr,
      nameEn: nameEn,
      category: LandmarkCategory.STATION,
      location: GeoPoint(lat, lng),
      createdAt: now,
      updatedAt: now,
      createdBy: 'test',
      updatedBy: 'test',
    ),
    passingDirections: const <RouteDirectionModel>[],
    passingLines: const <BusLineModel>[],
  );
}

class _MockPlacesService extends GooglePlacesService {
  final Future<List<GooglePlacePrediction>> Function(String query)?
      onAutocomplete;
  final Future<GooglePlaceDetails?> Function(String placeId)? onDetails;

  _MockPlacesService({this.onAutocomplete, this.onDetails})
      : super(apiKeyProvider: () => 'mock_key');

  @override
  Future<List<GooglePlacePrediction>> autocompleteInSanaa(String query) {
    if (onAutocomplete != null) return onAutocomplete!(query);
    return Future<List<GooglePlacePrediction>>.value(
      const <GooglePlacePrediction>[],
    );
  }

  @override
  Future<GooglePlaceDetails?> resolvePlaceDetails(String placeId) {
    if (onDetails != null) return onDetails!(placeId);
    return Future<GooglePlaceDetails?>.value(null);
  }
}

void main() {
  final List<LandmarkSearchResult> fixtures = <LandmarkSearchResult>[
    _makeLandmarkResult(
      id: 'lm_univ',
      nameAr: 'جامعة صنعاء',
      nameEn: 'Sanaa University',
      lat: 15.3520,
      lng: 44.1910,
    ),
    _makeLandmarkResult(
      id: 'lm_bab',
      nameAr: 'باب اليمن',
      nameEn: 'Bab Al-Yaman',
      lat: 15.3600,
      lng: 44.2120,
    ),
  ];

  group('PlanController validation & selection', () {
    test('emits exact legacy Arabic validation messages when endpoints are missing',
        () async {
      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
      );
      addTearDown(controller.dispose);

      // Missing both -> asks for start location first.
      expect(await controller.planRoute(), isNull);
      expect(controller.routeStatus, equals(PlanRouteStatus.error));
      expect(controller.errorMessage, equals('الرجاء تحديد موقع البداية'));

      // Provide start only -> asks for destination.
      controller.startLocation = const LatLng(15.3520, 44.1910);
      controller.fromController.text = 'موقعي الحالي';
      expect(await controller.planRoute(), isNull);
      expect(controller.routeStatus, equals(PlanRouteStatus.error));
      expect(
        controller.errorMessage,
        equals('الرجاء تحديد الوجهة من المعالم أو الخريطة'),
      );
    });

    test('swapFields exchanges text and coordinates accurately', () {
      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
      );
      addTearDown(controller.dispose);

      const LatLng fromCoord = LatLng(15.3520, 44.1910);
      const LatLng toCoord = LatLng(15.3600, 44.2120);
      controller.fromController.text = 'جامعة صنعاء';
      controller.toController.text = 'باب اليمن';
      controller.startLocation = fromCoord;
      controller.endLocation = toCoord;

      controller.swapFields();

      expect(controller.fromController.text, equals('باب اليمن'));
      expect(controller.toController.text, equals('جامعة صنعاء'));
      expect(controller.startLocation, equals(toCoord));
      expect(controller.endLocation, equals(fromCoord));
    });

    test(
        'selectLocationFromMap labels within 350m as قرب landmark and beyond 350m as موقع مختار من الخريطة',
        () {
      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
      );
      addTearDown(controller.dispose);

      // ~111m north of باب اليمن (15.3600, 44.2120) -> 'قرب باب اليمن'.
      controller.startMapPick(forFromField: false);
      expect(controller.isSelectingLocation, isTrue);
      final String feedback1 =
          controller.selectLocationFromMap(const LatLng(15.3610, 44.2120));
      expect(feedback1, equals('تم اختيار الموقع بنجاح'));
      expect(controller.isSelectingLocation, isFalse);
      expect(controller.toController.text, equals('قرب باب اليمن'));
      expect(controller.endLocation, equals(const LatLng(15.3610, 44.2120)));

      // Far away coordinate (> 350m) for from-field -> 'موقع مختار من الخريطة'.
      controller.startMapPick(forFromField: true);
      final String feedback2 =
          controller.selectLocationFromMap(const LatLng(15.4200, 44.2800));
      expect(feedback2, equals('تم اختيار الموقع بنجاح'));
      expect(controller.fromController.text, equals('موقع مختار من الخريطة'));
      expect(controller.startLocation, equals(const LatLng(15.4200, 44.2800)));
    });

    test('resolves typed Arabic-normalized landmark names without tapping suggestion',
        () async {
      bool routeCalled = false;
      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
        routePlanner: (LatLng start, LatLng end) async {
          routeCalled = true;
          return const RouteResult(
            routeId: 'walking_test',
            segments: <RouteSegment>[],
            totalDistanceMeters: 250,
            totalEstimatedMinutes: 3,
            transferCount: 0,
            status: 'walking',
            message: 'ok',
          );
        },
        fetchDirectionsPolyline: (LatLng a, LatLng b) async => <LatLng>[a, b],
      );
      addTearDown(controller.dispose);

      controller.fromController.text = 'جامعه صنعاء'; // Normalized ة -> ه
      controller.toController.text = 'باب اليمن';
      final LatLngBounds? bounds = await controller.planRoute();

      expect(routeCalled, isTrue);
      expect(bounds, isNotNull);
      expect(controller.startLocation, equals(const LatLng(15.3520, 44.1910)));
      expect(controller.endLocation, equals(const LatLng(15.3600, 44.2120)));
      expect(controller.routeStatus, equals(PlanRouteStatus.result));
      expect(
        controller.mapLayers.value.polylines.map((Polyline p) => p.polylineId.value),
        contains('walking_only'),
      );
    });
  });

  group('PlanController map layers & sheet extent tracking', () {
    test('builds preserved marker/polyline IDs and fetches walk legs concurrently',
        () async {
      int concurrentInFlight = 0;
      int maxConcurrentInFlight = 0;

      const LatLng origin = LatLng(15.3500, 44.1900);
      const LatLng dest = LatLng(15.3720, 44.2220);

      const RouteSegment seg0 = RouteSegment(
        busLineId: 'l1',
        lineCode: 'SAN-001',
        busLineName: 'خط 1',
        routeColor: '#1976D2',
        directionId: 'l1_go',
        direction: DirectionType.GO,
        displayNameAr: 'جامعة صنعاء ← الرويشان',
        displayNameEn: 'Sanaa Univ - Ruwayshan',
        startPoint: LatLng(15.3520, 44.1910), // >10m from origin
        endPoint: LatLng(15.3600, 44.2000),
        startLandmarkId: 'lm1',
        endLandmarkId: 'lm2',
        startLandmarkName: 'جامعة صنعاء',
        endLandmarkName: 'الرويشان',
        distanceMeters: 1500,
        distanceKm: 1.5,
        estimatedMinutes: 8,
        fare: FareModel(amount: 100, currency: 'YER'),
        segmentPolyline: <LatLng>[
          LatLng(15.3520, 44.1910),
          LatLng(15.3600, 44.2000),
        ],
      );

      const RouteSegment seg1 = RouteSegment(
        busLineId: 'l2',
        lineCode: 'SAN-002',
        busLineName: 'خط 2',
        routeColor: '#2E7D32',
        directionId: 'l2_go',
        direction: DirectionType.GO,
        displayNameAr: 'الرويشان ← باب اليمن',
        displayNameEn: 'Ruwayshan - Bab',
        startPoint: LatLng(15.3606, 44.2006), // >5m transfer walk
        endPoint: LatLng(15.3700, 44.2200), // >10m to dest
        startLandmarkId: 'lm2b',
        endLandmarkId: 'lm3',
        startLandmarkName: 'الرويشان 2',
        endLandmarkName: 'باب اليمن',
        distanceMeters: 2200,
        distanceKm: 2.2,
        estimatedMinutes: 12,
        fare: FareModel(amount: 100, currency: 'YER'),
        segmentPolyline: <LatLng>[
          LatLng(15.3606, 44.2006),
          LatLng(15.3700, 44.2200),
        ],
      );

      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
        routePlanner: (LatLng start, LatLng end) async {
          return const RouteResult(
            routeId: 'r_transfer',
            segments: <RouteSegment>[seg0, seg1],
            totalDistanceMeters: 3700,
            totalDistanceKm: 3.7,
            totalEstimatedMinutes: 20,
            totalFare: FareModel(amount: 200, currency: 'YER'),
            transferCount: 1,
            status: 'success',
            message: 'ok',
          );
        },
        fetchDirectionsPolyline: (LatLng a, LatLng b) async {
          concurrentInFlight++;
          if (concurrentInFlight > maxConcurrentInFlight) {
            maxConcurrentInFlight = concurrentInFlight;
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
          concurrentInFlight--;
          return <LatLng>[a, b];
        },
      );
      addTearDown(controller.dispose);

      controller.startLocation = origin;
      controller.endLocation = dest;
      controller.fromController.text = 'البداية';
      controller.toController.text = 'النهاية';

      final LatLngBounds? bounds = await controller.planRoute();
      expect(bounds, isNotNull);
      expect(maxConcurrentInFlight, equals(3));

      final Set<String> markerIds = controller.mapLayers.value.markers
          .map((Marker m) => m.markerId.value)
          .toSet();
      expect(
        markerIds,
        equals(<String>{
          'start_origin',
          'end_destination',
          'boarding_0',
          'transfer_0',
          'boarding_1',
          'dropoff_1',
        }),
      );

      final Set<String> polylineIds = controller.mapLayers.value.polylines
          .map((Polyline p) => p.polylineId.value)
          .toSet();
      expect(
        polylineIds,
        equals(<String>{
          'walk_to_first_boarding',
          'segment_0',
          'walk_transfer_0',
          'segment_1',
          'walk_from_last_dropoff',
        }),
      );
    });

    test('onSheetExtentChanged updates extent notifier without rebuilding screen until snap detent',
        () {
      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
      );
      addTearDown(controller.dispose);

      int controllerNotifications = 0;
      controller.addListener(() => controllerNotifications++);

      // Mid-drag extent (not at detent) -> sheetExtentNotifier updates, zero controller notifications.
      final bool updated1 =
          controller.onSheetExtentChanged(0.37, viewportHeight: 800);
      expect(updated1, isFalse);
      expect(controller.sheetExtentNotifier.value, equals(0.37));
      expect(controllerNotifications, equals(0));

      // Settled at 0.15 detent -> updates mapBottomPadding and notifies listeners once.
      final bool updated2 =
          controller.onSheetExtentChanged(0.15, viewportHeight: 800);
      expect(updated2, isTrue);
      expect(controller.mapBottomPadding, equals(120.0));
      expect(controllerNotifications, equals(1));
    });

    test('planRoute stores top-3 alternatives and selectAlternative switches routeResult & mapLayers',
        () async {
      const RouteSegment segA = RouteSegment(
        busLineId: 'l1',
        lineCode: 'SNA1',
        busLineName: 'خط 1',
        routeColor: '#1976D2',
        directionId: 'l1_go',
        direction: DirectionType.GO,
        displayNameAr: 'أ ← ب',
        displayNameEn: 'A -> B',
        startPoint: LatLng(15.3520, 44.1910),
        endPoint: LatLng(15.3600, 44.2120),
        startLandmarkName: 'أ',
        endLandmarkName: 'ب',
        distanceMeters: 2100,
        distanceKm: 2.1,
        passengerCapacity: '7',
        fare: FareModel(amount: 100, currency: 'YER'),
        segmentPolyline: <LatLng>[
          LatLng(15.3520, 44.1910),
          LatLng(15.3600, 44.2120),
        ],
      );
      const RouteSegment segB = RouteSegment(
        busLineId: 'l2',
        lineCode: 'SNA2',
        busLineName: 'خط 2',
        routeColor: '#2E7D32',
        directionId: 'l2_go',
        direction: DirectionType.GO,
        displayNameAr: 'أ ← ج',
        displayNameEn: 'A -> C',
        startPoint: LatLng(15.3522, 44.1912),
        endPoint: LatLng(15.3602, 44.2122),
        startLandmarkName: 'أ',
        endLandmarkName: 'ج',
        distanceMeters: 2500,
        distanceKm: 2.5,
        passengerCapacity: '14',
        fare: FareModel(amount: 100, currency: 'YER'),
        segmentPolyline: <LatLng>[
          LatLng(15.3522, 44.1912),
          LatLng(15.3602, 44.2122),
        ],
      );

      final PlanController controller = PlanController(
        searchController: LandmarkSearchController(initialLandmarks: fixtures),
        multiRoutePlanner: (LatLng s, LatLng e) async => const <RouteResult>[
          RouteResult(
            routeId: 'alt_1',
            segments: <RouteSegment>[segA],
            totalDistanceMeters: 2100,
            totalDistanceKm: 2.1,
            totalFare: FareModel(amount: 100, currency: 'YER'),
            transferCount: 0,
            status: 'success',
            message: 'alt1',
          ),
          RouteResult(
            routeId: 'alt_2',
            segments: <RouteSegment>[segB],
            totalDistanceMeters: 2500,
            totalDistanceKm: 2.5,
            totalFare: FareModel(amount: 100, currency: 'YER'),
            transferCount: 0,
            status: 'success',
            message: 'alt2',
          ),
        ],
        fetchDirectionsPolyline: (LatLng a, LatLng b) async => <LatLng>[a, b],
      );
      addTearDown(controller.dispose);

      controller.startLocation = const LatLng(15.3520, 44.1910);
      controller.endLocation = const LatLng(15.3600, 44.2120);
      controller.fromController.text = 'أ';
      controller.toController.text = 'ب';

      await controller.planRoute();
      expect(controller.routeAlternatives, hasLength(2));
      expect(controller.selectedAlternativeIndex, equals(0));
      expect(controller.routeResult?.routeId, equals('alt_1'));

      final LatLngBounds? nextBounds = await controller.selectAlternative(1);
      expect(nextBounds, isNotNull);
      expect(controller.selectedAlternativeIndex, equals(1));
      expect(controller.routeResult?.routeId, equals('alt_2'));
    });

    test(
        'selectPlacePrediction updates from/to coordinates for Sanaa and rejects out-of-Sanaa places',
        () async {
      final _MockPlacesService places = _MockPlacesService(
        onDetails: (String id) async {
          if (id == 'p_from') {
            return const GooglePlaceDetails(
              placeId: 'p_from',
              name: 'مستشفى الكويت',
              location: LatLng(15.3545, 44.1985),
            );
          }
          if (id == 'p_to') {
            return const GooglePlaceDetails(
              placeId: 'p_to',
              name: 'حديقة السبعين',
              location: LatLng(15.3240, 44.1980),
            );
          }
          return null;
        },
      );

      final LandmarkSearchController searchCtrl =
          LandmarkSearchController(placesService: places);
      final PlanController controller = PlanController(
        searchController: searchCtrl,
      );
      addTearDown(controller.dispose);

      // Select origin ('from')
      searchCtrl.activateField(ActiveSearchField.from);
      final LatLng? fromLoc = await controller.selectPlacePrediction(
        const GooglePlacePrediction(
          placeId: 'p_from',
          mainText: 'مستشفى الكويت',
          secondaryText: 'صنعاء',
        ),
      );
      expect(fromLoc, equals(const LatLng(15.3545, 44.1985)));
      expect(controller.startLocation, equals(const LatLng(15.3545, 44.1985)));
      expect(controller.fromController.text, equals('مستشفى الكويت'));

      // Select destination ('to')
      searchCtrl.activateField(ActiveSearchField.to);
      final LatLng? toLoc = await controller.selectPlacePrediction(
        const GooglePlacePrediction(
          placeId: 'p_to',
          mainText: 'حديقة السبعين',
          secondaryText: 'صنعاء',
        ),
      );
      expect(toLoc, equals(const LatLng(15.3240, 44.1980)));
      expect(controller.endLocation, equals(const LatLng(15.3240, 44.1980)));
      expect(controller.toController.text, equals('حديقة السبعين'));

      // Out-of-bounds null details -> errorMessage & clears location
      searchCtrl.activateField(ActiveSearchField.to);
      final LatLng? badLoc = await controller.selectPlacePrediction(
        const GooglePlacePrediction(
          placeId: 'p_outside',
          mainText: 'مكان خارج صنعاء',
        ),
      );
      expect(badLoc, isNull);
      expect(controller.endLocation, isNull);
      expect(
        controller.errorMessage,
        equals('تعذر تحديد موقع هذا المكان داخل نطاق صنعاء وضواحيها'),
      );
    });
  });

  group('Plan Search Widgets (Stage 3)', () {
    testWidgets(
        'LandmarkSuggestions & QuickActionsRow render Google predictions cleanly at 320px RTL Light & Dark without CategoryFilterBar',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _MockPlacesService places = _MockPlacesService(
        onAutocomplete: (String query) async => <GooglePlacePrediction>[
          GooglePlacePrediction(
            placeId: 'g1',
            mainText: 'مطعم الشيباني',
            secondaryText: 'شارع حدة، صنعاء',
            types: const <String>['restaurant'],
          ),
        ],
      );

      for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
        final LandmarkSearchController searchCtrl =
            LandmarkSearchController(placesService: places);
        final PlanController planCtrl = PlanController(
          searchController: searchCtrl,
        );
        GooglePlacePrediction? tapped;

        searchCtrl.flushQuery('الشيباني', field: ActiveSearchField.to);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<PlanController>.value(value: planCtrl),
              ChangeNotifierProvider<LandmarkSearchController>.value(
                value: searchCtrl,
              ),
            ],
            child: MaterialApp(
              theme: theme,
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        QuickActionsRow(
                          onUseMyLocation: () {},
                          onMapPickTo: () {},
                        ),
                        LandmarkSuggestions(
                          onSelectPrediction: (GooglePlacePrediction p) {
                            tapped = p;
                          },
                          onPickFromMap: (_) {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Legacy controls removed:
        expect(find.textContaining('تصفح المعالم'), findsNothing);
        expect(find.text('تعليم'), findsNothing);
        expect(find.text('مستشفى'), findsNothing);

        // New Google predictions rendered:
        expect(find.text('مطعم الشيباني'), findsOneWidget);
        expect(find.text('شارع حدة، صنعاء'), findsOneWidget);

        await tester.tap(find.text('مطعم الشيباني'));
        await tester.pumpAndSettle();
        expect(tapped?.placeId, equals('g1'));

        planCtrl.dispose();
      }
    });
  });
}
