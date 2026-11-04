import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/route_service.dart';
import 'package:busui/core/services/local_favorites_service.dart';
import 'package:busui/features/admin/admin_auth_service.dart';

void main() {
  group('DatabaseSeederService (Architecture v1.1) Tests', () {
    late SanaaSeedDataset dataset;

    setUpAll(() {
      dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('Generates all 7 collection models strictly adhering to v1.1 schema', () {
      // 1. transport_versions
      expect(dataset.version.versionId, equals('v1'));
      expect(dataset.version.published, isTrue);

      // 2. settings/general
      expect(dataset.settings.transferThreshold, equals(150));
      expect(dataset.settings.walkingThreshold, equals(500));
      expect(dataset.settings.currentVersionId, equals('v1'));
      expect(dataset.settings.enabledCities, contains('sanaa'));

      // 3. cities
      expect(dataset.city.cityId, equals('sanaa'));
      expect(dataset.city.nameAr, equals('صنعاء'));
      expect(dataset.city.status, equals(RecordStatus.ACTIVE));

      // 4. admins
      expect(dataset.admin.uid, equals('admin001'));
      expect(dataset.admin.role, equals(AdminRole.SUPER_ADMIN));

      // 5. landmarks (deduplicated & categorized)
      expect(dataset.landmarks.length, equals(14));
      final landmarkIds = dataset.landmarks.map((l) => l.landmarkId).toSet();
      expect(landmarkIds.length, equals(dataset.landmarks.length));

      // Check intelligent categorization
      final university = dataset.landmarks.firstWhere((l) => l.landmarkId == 'land_010');
      expect(university.category, equals(LandmarkCategory.EDUCATION));
      final hospital = dataset.landmarks.firstWhere((l) => l.landmarkId == 'land_005');
      expect(hospital.category, equals(LandmarkCategory.HOSPITAL));
      final mall = dataset.landmarks.firstWhere((l) => l.landmarkId == 'land_011');
      expect(mall.category, equals(LandmarkCategory.MALL));

      // 6. bus_lines (SNA1..SNA5)
      expect(dataset.busLines.length, equals(5));
      expect(
        dataset.busLines.map((b) => b.lineCode).toList(),
        containsAll(['SNA1', 'SNA2', 'SNA3', 'SNA4', 'SNA5']),
      );

      // 7. route_directions (GO & BACK for each line = 10 directions)
      expect(dataset.routeDirections.length, equals(10));
      for (final dir in dataset.routeDirections) {
        expect(dir.encodedPolyline, isNotEmpty);
        expect(dir.decodedPolyline.length, greaterThanOrEqualTo(2));
        expect(dir.landmarkIds, isNotEmpty);
        expect(dir.startLandmarkId, equals(dir.landmarkIds.first));
        expect(dir.endLandmarkId, equals(dir.landmarkIds.last));
        expect(dir.distanceKm, greaterThan(0));
        expect(dir.estimatedMinutes, greaterThan(0));
        expect(dir.fare.amount, equals(100));
        expect(dir.fare.currency, equals('YER'));
      }
    });
  });

  group('RouteService & Landmark Search (Architecture v1.1) Tests', () {
    setUpAll(() {
      final dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('searchLandmarks queries by Arabic/English name and category and links routes', () async {
      final resultsAr = await RouteService.searchLandmarks(query: 'الرويشان');
      expect(resultsAr, isNotEmpty);
      expect(resultsAr.first.landmark.landmarkId, equals('land_009'));
      // Al-Ruwishan is shared by SNA3 and SNA5
      expect(
        resultsAr.first.passingLines.map((l) => l.lineCode).toSet(),
        containsAll(['SNA3', 'SNA5']),
      );

      final eduLandmarks = await RouteService.searchLandmarks(
        category: LandmarkCategory.EDUCATION,
      );
      expect(eduLandmarks.length, greaterThanOrEqualTo(2));
    });

    test('findNearbyBusLines detects lines using decoded GO and BACK polylines', () async {
      // Near Sanaa University (start of SNA4)
      final nearby = await RouteService.findNearbyBusLines(
        const LatLng(15.36480, 44.18944),
      );
      expect(nearby, isNotEmpty);
      expect(nearby.map((b) => b.lineCode), contains('SNA4'));
    });

    test('planRoute suggests walking when origin and destination are within walkingThreshold (<500m)', () async {
      final result = await RouteService.planRoute(
        const LatLng(15.35220, 44.19170),
        const LatLng(15.35300, 44.19200),
      );
      expect(result.status, equals('walking'));
      expect(result.transferCount, equals(0));
    });

    test('planRoute selects GO direction when traveling from Sanaa University to Bab Al-Yaman', () async {
      final result = await RouteService.planRoute(
        const LatLng(15.36480, 44.18944), // Sanaa University
        const LatLng(15.35041, 44.21497), // Bab Al-Yaman
      );
      expect(result.status, equals('success'));
      expect(result.transferCount, equals(0));
      expect(result.segments, hasLength(1));

      final segment = result.segments.first;
      expect(segment.lineCode, equals('SNA4'));
      expect(segment.direction, equals(DirectionType.GO));
      expect(segment.displayNameAr, contains('جامعة صنعاء ← باب اليمن'));
      expect(segment.routeColor, isNotEmpty);
      expect(segment.fare.amount, equals(100));
      expect(segment.estimatedMinutes, greaterThan(0));
    });

    test('planRoute selects BACK direction when traveling in reverse (Bab Al-Yaman to Sanaa University)', () async {
      final result = await RouteService.planRoute(
        const LatLng(15.35041, 44.21497), // Bab Al-Yaman
        const LatLng(15.36480, 44.18944), // Sanaa University
      );
      expect(result.status, equals('success'));
      expect(result.transferCount, equals(0));
      expect(result.segments, hasLength(1));

      final segment = result.segments.first;
      expect(segment.lineCode, equals('SNA4'));
      expect(segment.direction, equals(DirectionType.BACK));
      expect(segment.displayNameAr, contains('باب اليمن ← جامعة صنعاء'));
    });

    test('planRoute computes 1-transfer route between City Mart (SNA3) and Libyan Embassy (SNA5) via Al-Ruwishan', () async {
      final result = await RouteService.planRoute(
        const LatLng(15.35988, 44.18915), // City Mart (SNA3 start)
        const LatLng(15.32754, 44.19911), // Rimas / Libyan Embassy (SNA5 end)
      );
      expect(result.status, equals('success'));
      expect(result.transferCount, equals(1));
      expect(result.segments, hasLength(2));
      expect(result.segments[0].lineCode, equals('SNA3'));
      expect(result.segments[0].direction, equals(DirectionType.GO));
      expect(result.segments[1].lineCode, equals('SNA5'));
      expect(result.segments[1].direction, equals(DirectionType.GO));
      expect(result.totalFare.amount, equals(200));
    });
  });

  group('LocalFavoritesService (SharedPreferences Local Storage) Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalFavoritesService.instance.init(forceReload: true);
    });

    test('Persists and toggles favorite bus lines locally in SharedPreferences', () async {
      expect(LocalFavoritesService.instance.favorites, isEmpty);
      expect(LocalFavoritesService.instance.isFavorite('line_001'), isFalse);

      final bool added = await LocalFavoritesService.instance.toggleFavorite(
        'line_001',
        lineCode: 'SNA1',
      );
      expect(added, isTrue);
      expect(LocalFavoritesService.instance.isFavorite('line_001'), isTrue);

      // Verify persisted in SharedPreferences
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList('mwasalati_favorite_bus_lines'),
        contains('line_001'),
      );

      // Toggle again to remove
      final bool stillFav = await LocalFavoritesService.instance.toggleFavorite(
        'line_001',
        lineCode: 'SNA1',
      );
      expect(stillFav, isFalse);
      expect(LocalFavoritesService.instance.isFavorite('line_001'), isFalse);
    });
  });

  group('Super Admin Dashboard & TransportRepository CRUD (Section 10 v1.1) Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dataset = DatabaseSeederService.buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
    });

    test('AdminAuthService verifies SUPER_ADMIN and persists session', () async {
      final admin = await AdminAuthService.instance.loginAsDemoSuperAdmin();
      expect(admin.role, equals(AdminRole.SUPER_ADMIN));
      expect(admin.status, equals(RecordStatus.ACTIVE));
      expect(AdminAuthService.instance.isAuthenticated, isTrue);

      await AdminAuthService.instance.logout();
      expect(AdminAuthService.instance.isAuthenticated, isFalse);
    });

    test('Enforces Single Published Version constraint when publishing a new version', () async {
      final repo = TransportRepository.instance;
      final DateTime now = DateTime.now();

      await repo.saveTransportVersion(
        TransportVersionModel(
          versionId: 'v2',
          description: 'تحديث مسارات الفصل الثاني',
          published: false,
          createdAt: now,
          createdBy: 'admin001',
        ),
      );

      await repo.publishTransportVersion('v2', updatedBy: 'admin001');

      final versions = await repo.getAllTransportVersions();
      final publishedVersions = versions.where((v) => v.published).toList();
      expect(publishedVersions, hasLength(1));
      expect(publishedVersions.first.versionId, equals('v2'));

      final settings = await repo.getSettings();
      expect(settings.currentVersionId, equals('v2'));
    });

    test('Archiving a bus line immediately removes it from active passenger queries', () async {
      final repo = TransportRepository.instance;
      final beforeActive = await repo.getActiveBusLines();
      expect(beforeActive.length, equals(5));

      await repo.updateBusLineStatus(
        'line_sna1',
        RecordStatus.ARCHIVED,
        updatedBy: 'admin001',
      );

      final afterActive = await repo.getActiveBusLines();
      expect(afterActive.length, equals(4));
      expect(afterActive.map((l) => l.lineId), isNot(contains('line_sna1')));

      // Admin query still returns all 5 (including ARCHIVED)
      final allAdmin = await repo.getAllBusLinesAdmin();
      expect(allAdmin.length, equals(5));
    });
  });
}
