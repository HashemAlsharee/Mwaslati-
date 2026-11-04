import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../repositories/transport_repository.dart';
import '../utils/polyline_codec.dart';

/// Complete dataset bundle representing the 7 physical collections of
/// Mwasalati Firestore Architecture v1.1 for Sana'a, Yemen.
class SanaaSeedDataset {
  final TransportVersionModel version;
  final SettingsModel settings;
  final CityModel city;
  final AdminModel admin;
  final List<LandmarkModel> landmarks;
  final List<BusLineModel> busLines;
  final List<RouteDirectionModel> routeDirections;
  final List<BusRouteComposite> composites;

  const SanaaSeedDataset({
    required this.version,
    required this.settings,
    required this.city,
    required this.admin,
    required this.landmarks,
    required this.busLines,
    required this.routeDirections,
    required this.composites,
  });
}

/// Service responsible for building and seeding the Mwasalati v1.1 Firestore
/// database (7 collections: `transport_versions`, `settings`, `cities`,
/// `admins`, `landmarks`, `bus_lines`, `route_directions`) and providing
/// an immediate in-memory fallback dataset when Firestore is empty or offline.
class DatabaseSeederService {
  static const String defaultVersionId = 'v1';
  static const String defaultCityId = 'sanaa';
  static const String defaultAdminUid = 'admin001';

  static SanaaSeedDataset? _cachedLocalDataset;

  /// Builds the deterministic, deduplicated Sana'a transport dataset in memory
  /// strictly following `docs/Mwasalati_Firestore_Architecture_v1.1.md`.
  static SanaaSeedDataset buildSanaaDataset({DateTime? timestamp}) {
    if (_cachedLocalDataset != null && timestamp == null) {
      return _cachedLocalDataset!;
    }

    final DateTime now = timestamp ?? DateTime.now();

    // 1. transport_versions (v1)
    final TransportVersionModel version = TransportVersionModel(
      versionId: defaultVersionId,
      description: 'الإصدار الأساسي لشبكة باصات أمانة العاصمة صنعاء',
      published: true,
      publishedAt: now,
      createdAt: now,
      createdBy: defaultAdminUid,
    );

    // 2. settings (general)
    final SettingsModel settings = SettingsModel(
      transferThreshold: 150,
      walkingThreshold: 500,
      maintenanceMessage: '',
      currentVersionId: defaultVersionId,
      enabledCities: const [defaultCityId],
      updatedAt: now,
      updatedBy: defaultAdminUid,
    );

    // 3. cities (sanaa)
    final CityModel city = CityModel(
      cityId: defaultCityId,
      nameAr: 'صنعاء',
      nameEn: 'Sanaa',
      country: 'YE',
      status: RecordStatus.ACTIVE,
      versionId: defaultVersionId,
      createdAt: now,
      updatedAt: now,
      createdBy: defaultAdminUid,
      updatedBy: defaultAdminUid,
    );

    // 4. admins (admin001)
    final AdminModel admin = AdminModel(
      uid: defaultAdminUid,
      email: 'admin@mwasalati.ye',
      role: AdminRole.SUPER_ADMIN,
      status: RecordStatus.ACTIVE,
      createdAt: now,
    );

    // 5. landmarks (Deduplicated across SNA1..SNA5 with intelligent categorization)
    final List<LandmarkModel> landmarks = [
      LandmarkModel(
        landmarkId: 'land_001',
        cityId: defaultCityId,
        nameAr: 'ميدان التحرير',
        nameEn: 'Al-Tahrir Square',
        category: inferCategory('ميدان التحرير'),
        location: const GeoPoint(15.352200, 44.191700),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_002',
        cityId: defaultCityId,
        nameAr: 'شارع تعز - مستشفى الكويت',
        nameEn: 'Taiz St - Kuwait Hospital',
        category: inferCategory('مستشفى الكويت'),
        location: const GeoPoint(15.354500, 44.198500),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_003',
        cityId: defaultCityId,
        nameAr: 'باب اليمن',
        nameEn: 'Bab Al-Yaman',
        category: inferCategory('سوق باب اليمن'),
        location: const GeoPoint(15.350410, 44.214970),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_004',
        cityId: defaultCityId,
        nameAr: 'بداية شارع حدة',
        nameEn: 'Hadda Street Start',
        category: inferCategory('محطة شارع حدة'),
        location: const GeoPoint(15.344855, 44.197764),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_005',
        cityId: defaultCityId,
        nameAr: 'مستشفى لبنان',
        nameEn: 'Lebanon Hospital',
        category: inferCategory('مستشفى لبنان'),
        location: const GeoPoint(15.335000, 44.192000),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_006',
        cityId: defaultCityId,
        nameAr: 'جولة السبعين',
        nameEn: 'Al-Sabeen Roundabout',
        category: inferCategory('حديقة وميدان السبعين'),
        location: const GeoPoint(15.345500, 44.204500),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_007',
        cityId: defaultCityId,
        nameAr: 'سيتي مارت - الزبيري',
        nameEn: 'City Mart - Al-Zubairi',
        category: inferCategory('سيتي مارت مول'),
        location: const GeoPoint(15.359880, 44.189150),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_008',
        cityId: defaultCityId,
        nameAr: 'معهد سيدز (Seeds)',
        nameEn: 'Seeds Institute',
        category: inferCategory('معهد تعليمي Seeds'),
        location: const GeoPoint(15.341855, 44.191275),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_009',
        cityId: defaultCityId,
        nameAr: 'جولة الرويشان',
        nameEn: 'Al-Ruwishan Roundabout',
        category: inferCategory('محطة جولة الرويشان'),
        location: const GeoPoint(15.334728, 44.198575),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_010',
        cityId: defaultCityId,
        nameAr: 'جامعة صنعاء',
        nameEn: 'Sanaa University',
        category: inferCategory('جامعة صنعاء'),
        location: const GeoPoint(15.364800, 44.189440),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_011',
        cityId: defaultCityId,
        nameAr: 'الديرة مول',
        nameEn: 'Al-Deira Mall',
        category: inferCategory('الديرة مول'),
        location: const GeoPoint(15.340480, 44.198689),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_012',
        cityId: defaultCityId,
        nameAr: 'مول الكميم',
        nameEn: 'Al-Kumaim Mall',
        category: inferCategory('مول الكميم'),
        location: const GeoPoint(15.338163, 44.198683),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_013',
        cityId: defaultCityId,
        nameAr: 'السفارة الليبية - جولة ريماس',
        nameEn: 'Libyan Embassy - Rimas R/A',
        category: inferCategory('السفارة الليبية'),
        location: const GeoPoint(15.330776, 44.198951),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      LandmarkModel(
        landmarkId: 'land_014',
        cityId: defaultCityId,
        nameAr: 'نهاية شارع حدة',
        nameEn: 'Hadda Street End',
        category: inferCategory('محطة نهاية شارع حدة'),
        location: const GeoPoint(15.328800, 44.188300),
        status: RecordStatus.ACTIVE,
        createdAt: now,
        updatedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
    ];

    final Map<String, LandmarkModel> landmarkById = {
      for (final LandmarkModel lm in landmarks) lm.landmarkId: lm,
    };

    // 6. bus_lines (line_sna1 .. line_sna5)
    final List<BusLineModel> busLines = [
      BusLineModel(
        lineId: 'line_sna1',
        lineCode: 'SNA1',
        cityId: defaultCityId,
        nameAr: 'ميدان التحرير - باب اليمن',
        nameEn: 'Al-Tahrir Square - Bab Al-Yaman',
        routeColor: '#E53935',
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      BusLineModel(
        lineId: 'line_sna2',
        lineCode: 'SNA2',
        cityId: defaultCityId,
        nameAr: 'شارع حدة - جولة السبعين',
        nameEn: 'Hadda Street - Al-Sabeen R/A',
        routeColor: '#1E88E5',
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      BusLineModel(
        lineId: 'line_sna3',
        lineCode: 'SNA3',
        cityId: defaultCityId,
        nameAr: 'سيتي مارت - الرويشان',
        nameEn: 'City Mart - Al-Ruwishan',
        routeColor: '#43A047',
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      BusLineModel(
        lineId: 'line_sna4',
        lineCode: 'SNA4',
        cityId: defaultCityId,
        nameAr: 'جامعة صنعاء - باب اليمن',
        nameEn: 'Sanaa University - Bab Al-Yaman',
        routeColor: '#FB8C00',
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
      BusLineModel(
        lineId: 'line_sna5',
        lineCode: 'SNA5',
        cityId: defaultCityId,
        nameAr: 'شارع الزبيري - جولة ريماس',
        nameEn: 'Al-Zubairi St - Rimas R/A',
        routeColor: '#8E24AA',
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      ),
    ];

    // 7. route_directions (GO & BACK for each bus line with encodedPolyline)
    final List<RouteDirectionModel> routeDirections = [];

    void addLineDirections({
      required BusLineModel line,
      required List<LatLng> goPoints,
      required List<String> goLandmarkIds,
      required String goDisplayAr,
      required String goDisplayEn,
      required String backDisplayAr,
      required String backDisplayEn,
    }) {
      final List<LatLng> backPoints = goPoints.reversed.toList();
      final List<String> backLandmarkIds = goLandmarkIds.reversed.toList();

      final double distanceKm = _calculateDistanceKm(goPoints);
      final int estimatedMinutes = max(5, (distanceKm / 0.35).round()); // ~21 km/h city speed
      const FareModel fare = FareModel(amount: 100, currency: 'YER');

      routeDirections.add(
        RouteDirectionModel(
          directionId: 'dir_${line.lineCode.toLowerCase()}_go',
          lineId: line.lineId,
          cityId: defaultCityId,
          direction: DirectionType.GO,
          displayNameAr: goDisplayAr,
          displayNameEn: goDisplayEn,
          startLandmarkId: goLandmarkIds.first,
          endLandmarkId: goLandmarkIds.last,
          encodedPolyline: PolylineCodec.encodePolyline(goPoints),
          landmarkIds: goLandmarkIds,
          fare: fare,
          distanceKm: distanceKm,
          estimatedMinutes: estimatedMinutes,
          status: RecordStatus.ACTIVE,
          versionId: defaultVersionId,
          createdAt: now,
          updatedAt: now,
          createdBy: defaultAdminUid,
          updatedBy: defaultAdminUid,
        ),
      );

      routeDirections.add(
        RouteDirectionModel(
          directionId: 'dir_${line.lineCode.toLowerCase()}_back',
          lineId: line.lineId,
          cityId: defaultCityId,
          direction: DirectionType.BACK,
          displayNameAr: backDisplayAr,
          displayNameEn: backDisplayEn,
          startLandmarkId: backLandmarkIds.first,
          endLandmarkId: backLandmarkIds.last,
          encodedPolyline: PolylineCodec.encodePolyline(backPoints),
          landmarkIds: backLandmarkIds,
          fare: fare,
          distanceKm: distanceKm,
          estimatedMinutes: estimatedMinutes,
          status: RecordStatus.ACTIVE,
          versionId: defaultVersionId,
          createdAt: now,
          updatedAt: now,
          createdBy: defaultAdminUid,
          updatedBy: defaultAdminUid,
        ),
      );
    }

    // SNA1
    addLineDirections(
      line: busLines[0],
      goPoints: _sna1Points,
      goLandmarkIds: const ['land_001', 'land_002', 'land_003'],
      goDisplayAr: 'ميدان التحرير ← باب اليمن',
      goDisplayEn: 'Al-Tahrir Square → Bab Al-Yaman',
      backDisplayAr: 'باب اليمن ← ميدان التحرير',
      backDisplayEn: 'Bab Al-Yaman → Al-Tahrir Square',
    );

    // SNA2
    addLineDirections(
      line: busLines[1],
      goPoints: _sna2Points,
      goLandmarkIds: const ['land_014', 'land_005', 'land_006'],
      goDisplayAr: 'شارع حدة ← جولة السبعين',
      goDisplayEn: 'Hadda Street → Al-Sabeen R/A',
      backDisplayAr: 'جولة السبعين ← شارع حدة',
      backDisplayEn: 'Al-Sabeen R/A → Hadda Street',
    );

    // SNA3
    addLineDirections(
      line: busLines[2],
      goPoints: _sna3Points,
      goLandmarkIds: const ['land_007', 'land_008', 'land_009'],
      goDisplayAr: 'سيتي مارت ← جولة الرويشان',
      goDisplayEn: 'City Mart → Al-Ruwishan R/A',
      backDisplayAr: 'جولة الرويشان ← سيتي مارت',
      backDisplayEn: 'Al-Ruwishan R/A → City Mart',
    );

    // SNA4
    addLineDirections(
      line: busLines[3],
      goPoints: _sna4Points,
      goLandmarkIds: const ['land_010', 'land_001', 'land_004', 'land_006', 'land_003'],
      goDisplayAr: 'جامعة صنعاء ← باب اليمن',
      goDisplayEn: 'Sanaa University → Bab Al-Yaman',
      backDisplayAr: 'باب اليمن ← جامعة صنعاء',
      backDisplayEn: 'Bab Al-Yaman → Sanaa University',
    );

    // SNA5
    addLineDirections(
      line: busLines[4],
      goPoints: _sna5Points,
      goLandmarkIds: const ['land_004', 'land_011', 'land_012', 'land_009', 'land_013'],
      goDisplayAr: 'شارع الزبيري ← جولة ريماس',
      goDisplayEn: 'Al-Zubairi St → Rimas R/A',
      backDisplayAr: 'جولة ريماس ← شارع الزبيري',
      backDisplayEn: 'Rimas R/A → Al-Zubairi St',
    );

    // Build Composite DTOs
    final List<BusRouteComposite> composites = busLines.map((line) {
      final RouteDirectionModel goDir = routeDirections.firstWhere(
        (d) => d.lineId == line.lineId && d.direction == DirectionType.GO,
      );
      final RouteDirectionModel backDir = routeDirections.firstWhere(
        (d) => d.lineId == line.lineId && d.direction == DirectionType.BACK,
      );

      final List<LandmarkModel> landmarksGo = goDir.landmarkIds
          .map((id) => landmarkById[id])
          .whereType<LandmarkModel>()
          .toList();
      final List<LandmarkModel> landmarksBack = backDir.landmarkIds
          .map((id) => landmarkById[id])
          .whereType<LandmarkModel>()
          .toList();

      return BusRouteComposite(
        busLine: line,
        goDirection: goDir,
        backDirection: backDir,
        landmarksGo: landmarksGo,
        landmarksBack: landmarksBack,
      );
    }).toList();

    final SanaaSeedDataset dataset = SanaaSeedDataset(
      version: version,
      settings: settings,
      city: city,
      admin: admin,
      landmarks: landmarks,
      busLines: busLines,
      routeDirections: routeDirections,
      composites: composites,
    );

    if (timestamp == null) {
      _cachedLocalDataset = dataset;
    }
    return dataset;
  }

  /// Intelligently infers [LandmarkCategory] from Arabic/English landmark names.
  static LandmarkCategory inferCategory(String name) {
    final String lower = name.toLowerCase();
    if (lower.contains('جامعة') ||
        lower.contains('مدرسة') ||
        lower.contains('معهد') ||
        lower.contains('كلية') ||
        lower.contains('university') ||
        lower.contains('school') ||
        lower.contains('seeds')) {
      return LandmarkCategory.EDUCATION;
    }
    if (lower.contains('مستشفى') ||
        lower.contains('طبي') ||
        lower.contains('عيادة') ||
        lower.contains('hospital')) {
      return LandmarkCategory.HOSPITAL;
    }
    if (lower.contains('سفارة') ||
        lower.contains('وزارة') ||
        lower.contains('حكوم') ||
        lower.contains('أمانة') ||
        lower.contains('embassy')) {
      return LandmarkCategory.GOVERNMENT;
    }
    if (lower.contains('مول') ||
        lower.contains('مارت') ||
        lower.contains('سنتر') ||
        lower.contains('mall') ||
        lower.contains('mart')) {
      return LandmarkCategory.MALL;
    }
    if (lower.contains('سوق') ||
        lower.contains('باب اليمن') ||
        lower.contains('market')) {
      return LandmarkCategory.MARKET;
    }
    if (lower.contains('حديقة') ||
        lower.contains('ميدان') ||
        lower.contains('منتزه') ||
        lower.contains('park')) {
      return LandmarkCategory.PARK;
    }
    if (lower.contains('محطة') ||
        lower.contains('جولة') ||
        lower.contains('فرزة') ||
        lower.contains('موقف') ||
        lower.contains('شارع') ||
        lower.contains('station')) {
      return LandmarkCategory.STATION;
    }
    return LandmarkCategory.OTHER;
  }

  static double _calculateDistanceKm(List<LatLng> points) {
    if (points.length < 2) return 0.0;
    double totalMeters = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      totalMeters += Geolocator.distanceBetween(
        points[i].latitude,
        points[i].longitude,
        points[i + 1].latitude,
        points[i + 1].longitude,
      );
    }
    return double.parse((totalMeters / 1000.0).toStringAsFixed(2));
  }

  /// Seeds all 7 physical collections in Firestore using a single atomic [WriteBatch].
  /// If [forceReseed] is false, checks whether `route_directions` already has active documents.
  static Future<bool> seedSanaaTransportData({
    FirebaseFirestore? firestore,
    bool forceReseed = false,
  }) async {
    try {
      final FirebaseFirestore db = firestore ?? FirebaseFirestore.instance;

      if (!forceReseed) {
        final QuerySnapshot existing = await db
            .collection(TransportRepository.routeDirectionsCollection)
            .limit(1)
            .get();
        if (existing.docs.isNotEmpty) {
          debugPrint('Firestore already contains route_directions; skipping seed.');
          return false;
        }
      }

      final SanaaSeedDataset dataset = buildSanaaDataset();
      final WriteBatch batch = db.batch();

      // 1. transport_versions
      batch.set(
        db
            .collection(TransportRepository.transportVersionsCollection)
            .doc(dataset.version.versionId),
        dataset.version.toFirestore(),
      );

      // 2. settings/general
      batch.set(
        db
            .collection(TransportRepository.settingsCollection)
            .doc(TransportRepository.settingsGeneralDoc),
        dataset.settings.toFirestore(),
      );

      // 3. cities/sanaa
      batch.set(
        db
            .collection(TransportRepository.citiesCollection)
            .doc(dataset.city.cityId),
        dataset.city.toFirestore(),
      );

      // 4. admins/admin001
      batch.set(
        db
            .collection(TransportRepository.adminsCollection)
            .doc(dataset.admin.uid),
        dataset.admin.toFirestore(),
      );

      // 5. landmarks
      for (final LandmarkModel landmark in dataset.landmarks) {
        batch.set(
          db
              .collection(TransportRepository.landmarksCollection)
              .doc(landmark.landmarkId),
          landmark.toFirestore(),
        );
      }

      // 6. bus_lines
      for (final BusLineModel busLine in dataset.busLines) {
        batch.set(
          db
              .collection(TransportRepository.busLinesCollection)
              .doc(busLine.lineId),
          busLine.toFirestore(),
        );
      }

      // 7. route_directions
      for (final RouteDirectionModel direction in dataset.routeDirections) {
        batch.set(
          db
              .collection(TransportRepository.routeDirectionsCollection)
              .doc(direction.directionId),
          direction.toFirestore(),
        );
      }

      await batch.commit();
      TransportRepository.instance.primeCacheWithDataset(dataset);
      TransportRepository.instance.clearCache();
      debugPrint(
        'Successfully seeded Mwasalati v1.1 collections: '
        '${dataset.busLines.length} lines, '
        '${dataset.routeDirections.length} directions, '
        '${dataset.landmarks.length} landmarks.',
      );
      return true;
    } catch (e) {
      debugPrint('Error seeding Sanaa transport data to Firestore (local dataset primed): $e');
      final SanaaSeedDataset dataset = buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
      TransportRepository.instance.clearCache();
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Raw Polylines for Sana'a Bus Lines (SNA1 .. SNA5)
  // ---------------------------------------------------------------------------

  static const List<LatLng> _sna1Points = [
    LatLng(15.35220, 44.19170),
    LatLng(15.35450, 44.19850),
    LatLng(15.35600, 44.20400),
    LatLng(15.35041, 44.21497),
  ];

  static const List<LatLng> _sna2Points = [
    LatLng(15.32880, 44.18830),
    LatLng(15.33500, 44.19200),
    LatLng(15.34200, 44.19700),
    LatLng(15.34550, 44.20450),
  ];

  static const List<LatLng> _sna3Points = [
    LatLng(15.35988, 44.18915),
    LatLng(15.35913, 44.18912),
    LatLng(15.35895, 44.18912),
    LatLng(15.35805, 44.18910),
    LatLng(15.35802, 44.18909),
    LatLng(15.35746, 44.18907),
    LatLng(15.35730, 44.18906),
    LatLng(15.35728, 44.18906),
    LatLng(15.35674, 44.18904),
    LatLng(15.35664, 44.18904),
    LatLng(15.35569, 44.18901),
    LatLng(15.35550, 44.18901),
    LatLng(15.35525, 44.18901),
    LatLng(15.35471, 44.18899),
    LatLng(15.35443, 44.18899),
    LatLng(15.35380, 44.18898),
    LatLng(15.35329, 44.18897),
    LatLng(15.35275, 44.18895),
    LatLng(15.35271, 44.18895),
    LatLng(15.35179, 44.18893),
    LatLng(15.35134, 44.18892),
    LatLng(15.35119, 44.18892),
    LatLng(15.35095, 44.18893),
    LatLng(15.35089, 44.18893),
    LatLng(15.35077, 44.18894),
    LatLng(15.35045, 44.18900),
    LatLng(15.35036, 44.18901),
    LatLng(15.34998, 44.18908),
    LatLng(15.34948, 44.18919),
    LatLng(15.34898, 44.18930),
    LatLng(15.34881, 44.18933),
    LatLng(15.34845, 44.18940),
    LatLng(15.34828, 44.18943),
    LatLng(15.34739, 44.18959),
    LatLng(15.34721, 44.18963),
    LatLng(15.34719, 44.18954),
    LatLng(15.34693, 44.18958),
    LatLng(15.34673, 44.18963),
    LatLng(15.34626, 44.18975),
    LatLng(15.34586, 44.18989),
    LatLng(15.34533, 44.19006),
    LatLng(15.34521, 44.19010),
    LatLng(15.34508, 44.19014),
    LatLng(15.34469, 44.19025),
    LatLng(15.34450, 44.19025),
    LatLng(15.34418, 44.19035),
    LatLng(15.34415, 44.19035),
    LatLng(15.34411, 44.19037),
    LatLng(15.34408, 44.19038),
    LatLng(15.34404, 44.19039),
    LatLng(15.34398, 44.19042),
    LatLng(15.34381, 44.19047),
    LatLng(15.34330, 44.19064),
    LatLng(15.34296, 44.19076),
    LatLng(15.34220, 44.19101),
    LatLng(15.34190, 44.19112),
    LatLng(15.34144, 44.19131),
    LatLng(15.34114, 44.19142),
    LatLng(15.34111, 44.19143),
    LatLng(15.34060, 44.19161),
    LatLng(15.34014, 44.19174),
    LatLng(15.33965, 44.19189),
    LatLng(15.33945, 44.19195),
    LatLng(15.33851, 44.19228),
    LatLng(15.33809, 44.19246),
    LatLng(15.33750, 44.19265),
    LatLng(15.33746, 44.19266),
    LatLng(15.33686, 44.19287),
    LatLng(15.33664, 44.19294),
    LatLng(15.33661, 44.19295),
    LatLng(15.33610, 44.19314),
    LatLng(15.33567, 44.19328),
    LatLng(15.33536, 44.19340),
    LatLng(15.33517, 44.19345),
    LatLng(15.33505, 44.19352),
    LatLng(15.33493, 44.19361),
    LatLng(15.33492, 44.19372),
    LatLng(15.33490, 44.19410),
    LatLng(15.33490, 44.19416),
    LatLng(15.33486, 44.19482),
    LatLng(15.33484, 44.19536),
    LatLng(15.33484, 44.19547),
    LatLng(15.33481, 44.19603),
    LatLng(15.33480, 44.19626),
    LatLng(15.33478, 44.19678),
    LatLng(15.33477, 44.19682),
    LatLng(15.33474, 44.19752),
    LatLng(15.33474, 44.19756),
    LatLng(15.33473, 44.19784),
    LatLng(15.33472, 44.19803),
    LatLng(15.33471, 44.19822),
    LatLng(15.33470, 44.19845),
  ];

  static const List<LatLng> _sna4Points = [
    LatLng(15.36480, 44.18944),
    LatLng(15.36456, 44.18984),
    LatLng(15.36383, 44.19100),
    LatLng(15.36335, 44.19187),
    LatLng(15.36241, 44.19188),
    LatLng(15.36135, 44.19196),
    LatLng(15.36055, 44.19203),
    LatLng(15.35960, 44.19236),
    LatLng(15.35861, 44.19270),
    LatLng(15.35768, 44.19302),
    LatLng(15.35680, 44.19328),
    LatLng(15.35600, 44.19345),
    LatLng(15.35518, 44.19330),
    LatLng(15.35448, 44.19313),
    LatLng(15.35358, 44.19278),
    LatLng(15.35283, 44.19243),
    LatLng(15.35196, 44.19234),
    LatLng(15.35114, 44.19229),
    LatLng(15.35036, 44.19217),
    LatLng(15.34965, 44.19172),
    LatLng(15.34867, 44.19179),
    LatLng(15.34742, 44.19191),
    LatLng(15.34732, 44.19263),
    LatLng(15.34756, 44.19352),
    LatLng(15.34799, 44.19455),
    LatLng(15.34859, 44.19576),
    LatLng(15.34878, 44.19639),
    LatLng(15.34837, 44.19687),
    LatLng(15.34773, 44.19730),
    LatLng(15.34706, 44.19744),
    LatLng(15.34641, 44.19742),
    LatLng(15.34675, 44.19824),
    LatLng(15.34704, 44.19890),
    LatLng(15.34614, 44.19915),
    LatLng(15.34545, 44.19876),
    LatLng(15.34507, 44.19790),
    LatLng(15.34528, 44.19888),
    LatLng(15.34571, 44.19983),
    LatLng(15.34627, 44.20142),
    LatLng(15.34663, 44.20226),
    LatLng(15.34695, 44.20309),
    LatLng(15.34705, 44.20334),
    LatLng(15.34715, 44.20360),
    LatLng(15.34747, 44.20441),
    LatLng(15.34806, 44.20589),
    LatLng(15.34869, 44.20758),
    LatLng(15.34912, 44.20883),
    LatLng(15.34937, 44.20990),
    LatLng(15.34964, 44.21107),
    LatLng(15.35003, 44.21277),
    LatLng(15.35034, 44.21423),
    LatLng(15.35041, 44.21497),
  ];

  static const List<LatLng> _sna5Points = [
    LatLng(15.34478, 44.19769),
    LatLng(15.34461, 44.19774),
    LatLng(15.34404, 44.19789),
    LatLng(15.34352, 44.19802),
    LatLng(15.34331, 44.19808),
    LatLng(15.34283, 44.19821),
    LatLng(15.34227, 44.19836),
    LatLng(15.34175, 44.19850),
    LatLng(15.34150, 44.19856),
    LatLng(15.34122, 44.19860),
    LatLng(15.34068, 44.19868),
    LatLng(15.34046, 44.19871),
    LatLng(15.34026, 44.19874),
    LatLng(15.34022, 44.19874),
    LatLng(15.34006, 44.19875),
    LatLng(15.33971, 44.19875),
    LatLng(15.33950, 44.19874),
    LatLng(15.33881, 44.19872),
    LatLng(15.33813, 44.19868),
    LatLng(15.33777, 44.19867),
    LatLng(15.33667, 44.19861),
    LatLng(15.33631, 44.19859),
    LatLng(15.33559, 44.19855),
    LatLng(15.33552, 44.19855),
    LatLng(15.33509, 44.19853),
    LatLng(15.33479, 44.19852),
    LatLng(15.33470, 44.19851),
    LatLng(15.33446, 44.19851),
    LatLng(15.33392, 44.19850),
    LatLng(15.33374, 44.19851),
    LatLng(15.33313, 44.19856),
    LatLng(15.33296, 44.19860),
    LatLng(15.33223, 44.19868),
    LatLng(15.33157, 44.19875),
    LatLng(15.33117, 44.19878),
    LatLng(15.33045, 44.19883),
    LatLng(15.32925, 44.19896),
    LatLng(15.32858, 44.19901),
    LatLng(15.32850, 44.19901),
    LatLng(15.32837, 44.19902),
    LatLng(15.32816, 44.19905),
    LatLng(15.32779, 44.19910),
    LatLng(15.32769, 44.19911),
    LatLng(15.32754, 44.19911),
  ];
}
