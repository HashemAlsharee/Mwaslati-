import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/local_favorites_service.dart';
import 'package:busui/core/services/route_service.dart';
import 'package:busui/core/utils/geo_math.dart';
import 'package:busui/core/utils/polyline_codec.dart';
import 'package:busui/features/admin/admin_auth_service.dart';

void main() {
  group('DatabaseSeederService (Architecture v1.1 - 194 Routes) Tests', () {
    late SanaaSeedDataset dataset;

    setUpAll(() {
      dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('Generates all 7 collection models strictly adhering to v1.1 schema',
        () {
      // 1. transport_versions
      expect(dataset.version.versionId, equals('v2'));
      expect(dataset.version.published, isTrue);

      // 2. settings/general
      expect(dataset.settings.transferThreshold, equals(150));
      expect(dataset.settings.walkingThreshold, equals(500));
      expect(dataset.settings.currentVersionId, equals('v2'));
      expect(dataset.settings.enabledCities, contains('sanaa'));

      // 3. cities
      expect(dataset.city.cityId, equals('sanaa'));
      expect(dataset.city.nameAr, equals('صنعاء'));
      expect(dataset.city.status, equals(RecordStatus.ACTIVE));

      // 4. admins
      expect(dataset.admin.uid, equals('admin001'));
      expect(dataset.admin.role, equals(AdminRole.SUPER_ADMIN));

      // 5. landmarks (deduplicated & categorized)
      expect(dataset.landmarks.length, greaterThanOrEqualTo(80));
      final Set<String> landmarkIds =
          dataset.landmarks.map((l) => l.landmarkId).toSet();
      expect(landmarkIds.length, equals(dataset.landmarks.length));

      final LandmarkModel univ = dataset.landmarks.firstWhere(
        (l) => l.nameAr.contains('جامعة') || l.nameAr.contains('الجامعة'),
      );
      expect(univ.category, equals(LandmarkCategory.EDUCATION));

      // 6. bus_lines (paired GO+BACK + single-direction lines)
      expect(dataset.busLines.length, greaterThanOrEqualTo(95));
      for (final BusLineModel line in dataset.busLines) {
        expect(
          <String>{'7', '14', '24', '7/14'},
          contains(line.passengerCapacity),
        );
      }
      expect(
        dataset.busLines.any((b) => b.nameAr.contains('تكاسي')),
        isTrue,
      );

      // 7. route_directions (all 194 directions)
      expect(dataset.routeDirections.length, equals(194));
      for (final RouteDirectionModel dir in dataset.routeDirections) {
        expect(dir.encodedPolyline, isNotEmpty);
        expect(dir.decodedPolyline.length, greaterThanOrEqualTo(2));
        expect(dir.landmarkIds, isNotEmpty);
        expect(dir.startLandmarkId, equals(dir.landmarkIds.first));
        expect(dir.endLandmarkId, equals(dir.landmarkIds.last));
        expect(dir.distanceKm, greaterThan(0));
        expect(
          <String>{'7', '14', '24', '7/14'},
          contains(dir.passengerCapacity),
        );
        expect(dir.fare.amount, greaterThanOrEqualTo(100));
        expect(dir.fare.currency, equals('YER'));
      }
    });

    test('Fixes duplicate OSM polylines so GO and BACK run in opposite directions',
        () {
      final RouteDirectionModel haylanaGo = dataset.routeDirections.firstWhere(
        (d) => d.displayNameAr.contains('الحثيلي ← هيلانة'),
      );
      final RouteDirectionModel haylanaBack = dataset.routeDirections.firstWhere(
        (d) => d.displayNameAr.contains('هيلانة ← الحثيلي'),
      );
      final List<LatLng> goPts = haylanaGo.decodedPolyline;
      final List<LatLng> backPts = haylanaBack.decodedPolyline;
      expect(
        GeoMath.haversineMeters(
          goPts.first.latitude,
          goPts.first.longitude,
          backPts.last.latitude,
          backPts.last.longitude,
        ),
        lessThan(5.0),
      );
      expect(
        GeoMath.haversineMeters(
          goPts.first.latitude,
          goPts.first.longitude,
          backPts.first.latitude,
          backPts.first.longitude,
        ),
        greaterThan(500.0),
      );
    });
  });

  group('RouteService & Landmark Search (194 Routes) Tests', () {
    setUpAll(() {
      final dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('searchLandmarks uses ArabicNormalizer and links passing routes',
        () async {
      final resultsUnnormalized = await RouteService.searchLandmarks(
        query: 'أرتل',
      );
      final resultsNormalized = await RouteService.searchLandmarks(
        query: 'ارتل',
      );
      expect(resultsUnnormalized, isNotEmpty);
      expect(
        resultsUnnormalized.first.landmark.landmarkId,
        equals(resultsNormalized.first.landmark.landmarkId),
      );
      expect(resultsUnnormalized.first.passingLines, isNotEmpty);

      final eduLandmarks = await RouteService.searchLandmarks(
        category: LandmarkCategory.EDUCATION,
      );
      expect(eduLandmarks, isNotEmpty);
    });

    test('findNearbyBusLines detects and sorts lines ascending by distance',
        () async {
      final nearby = await RouteService.findNearbyBusLines(
        const LatLng(15.354377, 44.205805), // Al-Tahrir
      );
      expect(nearby, isNotEmpty);
      final double d0 = <double>[
        if (nearby[0].polylineGo.isNotEmpty)
          GeoMath.calculateLatLngDistanceToPolyline(
            const LatLng(15.354377, 44.205805),
            nearby[0].polylineGo,
          ),
        if (nearby[0].polylineBack.isNotEmpty)
          GeoMath.calculateLatLngDistanceToPolyline(
            const LatLng(15.354377, 44.205805),
            nearby[0].polylineBack,
          ),
      ].reduce((a, b) => a < b ? a : b);
      final double dLast = <double>[
        if (nearby.last.polylineGo.isNotEmpty)
          GeoMath.calculateLatLngDistanceToPolyline(
            const LatLng(15.354377, 44.205805),
            nearby.last.polylineGo,
          ),
        if (nearby.last.polylineBack.isNotEmpty)
          GeoMath.calculateLatLngDistanceToPolyline(
            const LatLng(15.354377, 44.205805),
            nearby.last.polylineBack,
          ),
      ].reduce((a, b) => a < b ? a : b);
      expect(d0, lessThanOrEqualTo(dLast + 1e-6));
    });

    test(
        'planRoute suggests walking when origin and destination are within walkingThreshold (<500m)',
        () async {
      final result = await RouteService.planRoute(
        const LatLng(15.354377, 44.205805),
        const LatLng(15.355000, 44.206100),
      );
      expect(result.status, equals('walking'));
      expect(result.transferCount, equals(0));
    });

    test('planRoute finds direct GO and BACK routes and planRoutes returns alternatives',
        () async {
      // Artal -> Bayt Baws
      final RouteResult goResult = await RouteService.planRoute(
        const LatLng(15.241727, 44.202437),
        const LatLng(15.276741, 44.219769),
      );
      expect(goResult.status, equals('success'));
      expect(goResult.transferCount, equals(0));
      expect(goResult.segments, hasLength(1));
      expect(goResult.segments.first.passengerCapacity, isNotEmpty);

      // Bayt Baws -> Artal (BACK)
      final RouteResult backResult = await RouteService.planRoute(
        const LatLng(15.276741, 44.219769),
        const LatLng(15.241727, 44.202437),
      );
      expect(backResult.status, equals('success'));
      expect(backResult.transferCount, equals(0));

      // Direct Artal -> Bayt Baws returns ONLY 1 route (no multi-option bar)
      final List<RouteResult> directAlts = await RouteService.planRoutes(
        const LatLng(15.241727, 44.202437),
        const LatLng(15.276741, 44.219769),
        maxResults: 3,
      );
      expect(directAlts, hasLength(1));
      expect(directAlts.first.transferCount, equals(0));
      expect(directAlts.first.categoryLabel, equals('الأقرب والأسرع'));

      // Asr -> Jawlat Al-Saa (requires transfer -> 2 or 3 dynamic smart options)
      final List<RouteResult> alts = await RouteService.planRoutes(
        const LatLng(15.341371, 44.167109),
        const LatLng(15.383554, 44.210624),
        maxResults: 3,
      );
      expect(alts.length, greaterThanOrEqualTo(2));
      expect(alts.length, lessThanOrEqualTo(3));
      expect(alts.first.categoryLabel, equals('الأقرب والأسرع'));
      final Set<String> labels = <String>{};
      final Set<String> sequences = <String>{};
      for (final RouteResult alt in alts) {
        expect(alt.status, equals('success'));
        expect(alt.transferCount, greaterThanOrEqualTo(1));
        expect(alt.totalDistanceMeters, greaterThan(0));
        expect(labels.add(alt.categoryLabel), isTrue);
        expect(
          sequences.add(alt.segments.map((s) => s.busLineId).join('>')),
          isTrue,
        );
      }
    });
  });

  group('RouteEngine Smart Alternatives & Direct Selection Tests', () {
    BusRouteComposite makeLine(
      String id,
      String code,
      List<LatLng> points, {
      int fareAmount = 100,
    }) {
      final DateTime now = DateTime(2026, 12, 5);
      final BusLineModel line = BusLineModel(
        lineId: id,
        lineCode: code,
        cityId: 'sanaa',
        nameAr: 'خط $code',
        nameEn: 'Line $code',
        routeColor: '#1976D2',
        passengerCapacity: '14',
        versionId: 'v2',
        createdAt: now,
        updatedAt: now,
        createdBy: 'test',
        updatedBy: 'test',
      );
      final RouteDirectionModel dir = RouteDirectionModel(
        directionId: '${id}_go',
        lineId: id,
        cityId: 'sanaa',
        direction: DirectionType.GO,
        displayNameAr: 'أ ← ب',
        displayNameEn: 'A -> B',
        startLandmarkId: '${id}_s',
        endLandmarkId: '${id}_e',
        encodedPolyline: PolylineCodec.encodePolyline(points),
        landmarkIds: <String>['${id}_s', '${id}_e'],
        fare: FareModel(amount: fareAmount, currency: 'YER'),
        distanceKm: 2.5,
        versionId: 'v2',
        createdAt: now,
        updatedAt: now,
        createdBy: 'test',
        updatedBy: 'test',
      );
      return BusRouteComposite(
        busLine: line,
        goDirection: dir,
      );
    }

    test('Direct routes return ONLY 1 route picking closest & fastest among competing lines', () {
      const LatLng origin = LatLng(15.35000, 44.20000);
      const LatLng dest = LatLng(15.37000, 44.20000);

      final List<BusRouteComposite> composites = <BusRouteComposite>[
        // Far walk (~345m each side)
        makeLine('line_far_walk', 'F1', const <LatLng>[
          LatLng(15.35000, 44.20320),
          LatLng(15.37000, 44.20320),
        ]),
        // Huge bus detour loop (~7km)
        makeLine('line_long_loop', 'L1', const <LatLng>[
          LatLng(15.35000, 44.20020),
          LatLng(15.36000, 44.23000),
          LatLng(15.37000, 44.20020),
        ]),
        // Closest walk (~32m) and fastest ride (~2.22km)
        makeLine('line_best', 'B1', const <LatLng>[
          LatLng(15.35000, 44.20030),
          LatLng(15.37000, 44.20030),
        ]),
      ];

      final List<RouteResult> results = RouteEngine.computeAlternatives(
        RouteEngineInput(
          startLocation: origin,
          endLocation: dest,
          composites: composites,
          walkingThreshold: 500,
          transferThreshold: 150,
        ),
        maxResults: 3,
      );

      expect(results, hasLength(1));
      expect(results.first.transferCount, equals(0));
      expect(results.first.segments.single.busLineId, equals('line_best'));
      expect(results.first.categoryLabel, equals('الأقرب والأسرع'));
    });

    test('Transfer routes return only 1 or 2 results when only 1 or 2 exist (never padded to 3)', () {
      const LatLng origin = LatLng(15.35000, 44.20000);
      const LatLng dest = LatLng(15.37000, 44.21500);

      final List<BusRouteComposite> oneTransferOnly = <BusRouteComposite>[
        makeLine('l1', 'L1', const <LatLng>[
          LatLng(15.35000, 44.20000),
          LatLng(15.35000, 44.21500),
        ]),
        makeLine('l2', 'L2', const <LatLng>[
          LatLng(15.35040, 44.21500),
          LatLng(15.37000, 44.21500),
        ]),
      ];

      final List<RouteResult> singleTransfer = RouteEngine.computeAlternatives(
        RouteEngineInput(
          startLocation: origin,
          endLocation: dest,
          composites: oneTransferOnly,
          walkingThreshold: 500,
          transferThreshold: 150,
        ),
        maxResults: 3,
      );
      expect(singleTransfer, hasLength(1));
      expect(singleTransfer.first.transferCount, equals(1));
      expect(singleTransfer.first.categoryLabel, equals('الأقرب والأسرع'));

      // Add a second distinct transfer pair -> returns exactly 2 results
      final List<BusRouteComposite> twoTransfersOnly = <BusRouteComposite>[
        ...oneTransferOnly,
        makeLine('l3', 'L3', const <LatLng>[
          LatLng(15.35100, 44.20000),
          LatLng(15.36000, 44.20000),
        ]),
        makeLine('l4', 'L4', const <LatLng>[
          LatLng(15.36000, 44.20000),
          LatLng(15.37000, 44.21450),
        ]),
      ];

      final List<RouteResult> twoResults = RouteEngine.computeAlternatives(
        RouteEngineInput(
          startLocation: origin,
          endLocation: dest,
          composites: twoTransfersOnly,
          walkingThreshold: 500,
          transferThreshold: 150,
        ),
        maxResults: 3,
      );
      expect(twoResults, hasLength(2));
      expect(twoResults[0].categoryLabel, equals('الأقرب والأسرع'));
      expect(
        twoResults.map((r) => r.segments.map((s) => s.busLineId).join('>')).toSet(),
        hasLength(2),
      );
    });

    test('Transfer routes assign distinct Smart Dynamic Tags (الأقرب والأسرع، الأقل مشياً، أقصر مسافة)', () {
      const LatLng origin = LatLng(15.35000, 44.20000);
      const LatLng dest = LatLng(15.37000, 44.22000);

      final List<BusRouteComposite> composites = <BusRouteComposite>[
        // Fastest overall score: 150m walk + ~4210m ride
        makeLine('f1', 'F1', const <LatLng>[
          LatLng(15.35135, 44.20000),
          LatLng(15.35135, 44.22000),
        ]),
        makeLine('f2', 'F2', const <LatLng>[
          LatLng(15.35135, 44.22000),
          LatLng(15.37000, 44.22000),
        ]),
        // Least walk: ~22m walk + ~6060m ride
        makeLine('w1', 'W1', const <LatLng>[
          LatLng(15.35010, 44.20000),
          LatLng(15.35010, 44.22800),
        ]),
        makeLine('w2', 'W2', const <LatLng>[
          LatLng(15.35010, 44.22800),
          LatLng(15.37000, 44.22800),
          LatLng(15.37000, 44.22010),
        ]),
        // Shortest total distance: ~633m walk + ~2670m ride = ~3303m overall
        makeLine('s1', 'S1', const <LatLng>[
          LatLng(15.35300, 44.20000),
          LatLng(15.36000, 44.21000),
        ]),
        makeLine('s2', 'S2', const <LatLng>[
          LatLng(15.36000, 44.21000),
          LatLng(15.36730, 44.22000),
        ]),
      ];

      final List<RouteResult> results = RouteEngine.computeAlternatives(
        RouteEngineInput(
          startLocation: origin,
          endLocation: dest,
          composites: composites,
          walkingThreshold: 500,
          transferThreshold: 150,
        ),
        maxResults: 3,
      );

      expect(results, hasLength(3));
      expect(
        results.map((r) => r.categoryLabel).toList(),
        equals(<String>['الأقرب والأسرع', 'الأقل مشياً', 'أقصر مسافة']),
      );
      expect(
        results[1].totalWalkingMeters,
        lessThan(results[0].totalWalkingMeters - 60.0),
      );
      expect(
        results[2].totalDistanceMeters,
        lessThan(results[0].totalDistanceMeters - 300.0),
      );
    });
  });

  group('LocalFavoritesService (SharedPreferences Local Storage) Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalFavoritesService.instance.init(forceReload: true);
    });

    test('Persists and toggles favorite bus lines locally in SharedPreferences',
        () async {
      expect(LocalFavoritesService.instance.favorites, isEmpty);
      expect(LocalFavoritesService.instance.isFavorite('line_sna1'), isFalse);

      final bool added = await LocalFavoritesService.instance.toggleFavorite(
        'line_sna1',
        lineCode: 'SNA1',
      );
      expect(added, isTrue);
      expect(LocalFavoritesService.instance.isFavorite('line_sna1'), isTrue);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList('mwasalati_favorite_bus_lines'),
        contains('line_sna1'),
      );

      final bool stillFav = await LocalFavoritesService.instance.toggleFavorite(
        'line_sna1',
        lineCode: 'SNA1',
      );
      expect(stillFav, isFalse);
      expect(LocalFavoritesService.instance.isFavorite('line_sna1'), isFalse);
    });
  });

  group('Super Admin Dashboard & TransportRepository CRUD (Section 10 v1.1) Tests',
      () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('AdminAuthService verifies SUPER_ADMIN and persists session',
        () async {
      final admin = await AdminAuthService.instance.loginAsDemoSuperAdmin();
      expect(admin.role, equals(AdminRole.SUPER_ADMIN));
      expect(admin.status, equals(RecordStatus.ACTIVE));
      expect(AdminAuthService.instance.isAuthenticated, isTrue);

      await AdminAuthService.instance.logout();
      expect(AdminAuthService.instance.isAuthenticated, isFalse);
    });

    test(
        'Enforces Single Published Version constraint when publishing a new version',
        () async {
      final repo = TransportRepository.instance;
      final DateTime now = DateTime.now();

      await repo.saveTransportVersion(
        TransportVersionModel(
          versionId: 'v3',
          description: 'تحديث مسارات الفصل الثاني',
          published: false,
          createdAt: now,
          createdBy: 'admin001',
        ),
      );

      await repo.publishTransportVersion('v3', updatedBy: 'admin001');

      final versions = await repo.getAllTransportVersions();
      final publishedVersions = versions.where((v) => v.published).toList();
      expect(publishedVersions, hasLength(1));
      expect(publishedVersions.first.versionId, equals('v3'));

      final settings = await repo.getSettings();
      expect(settings.currentVersionId, equals('v3'));
    });

    test(
        'Archiving a bus line immediately removes it from active passenger queries',
        () async {
      final repo = TransportRepository.instance;
      final beforeActive = await repo.getActiveBusLines();
      expect(beforeActive.length, greaterThanOrEqualTo(95));

      await repo.updateBusLineStatus(
        'line_sna1',
        RecordStatus.ARCHIVED,
        updatedBy: 'admin001',
      );

      final afterActive = await repo.getActiveBusLines();
      expect(afterActive.length, equals(beforeActive.length - 1));
      expect(afterActive.map((l) => l.lineId), isNot(contains('line_sna1')));

      final allAdmin = await repo.getAllBusLinesAdmin();
      expect(allAdmin.length, equals(beforeActive.length));
    });
  });
}
