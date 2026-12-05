import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../data/sanaa_gtfs_routes_data.dart';
import '../models/models.dart';
import '../repositories/transport_repository.dart';
import '../utils/geo_math.dart';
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

class _TerminalCluster {
  double sumLat;
  double sumLng;
  int count;
  final Map<String, int> nameCounts = <String, int>{};

  _TerminalCluster(double lat, double lng, String name)
      : sumLat = lat,
        sumLng = lng,
        count = 1 {
    nameCounts[name] = 1;
  }

  double get centerLat => sumLat / count;
  double get centerLng => sumLng / count;

  void addSample(double lat, double lng, String name) {
    sumLat += lat;
    sumLng += lng;
    count++;
    nameCounts[name] = (nameCounts[name] ?? 0) + 1;
  }

  String get canonicalName {
    String bestName = nameCounts.keys.first;
    int bestCount = -1;
    for (final MapEntry<String, int> entry in nameCounts.entries) {
      if (entry.value > bestCount ||
          (entry.value == bestCount && entry.key.length < bestName.length)) {
        bestCount = entry.value;
        bestName = entry.key;
      }
    }
    return bestName;
  }
}

class _ProjectedStop {
  final String landmarkId;
  final double progress;

  const _ProjectedStop(this.landmarkId, this.progress);
}

class _BatchWriteOp {
  final DocumentReference<Map<String, dynamic>> ref;
  final Map<String, dynamic> data;
  final bool isUpdate;

  const _BatchWriteOp.set(this.ref, this.data) : isUpdate = false;
  const _BatchWriteOp.update(this.ref, this.data) : isUpdate = true;
}

/// Service responsible for building and seeding the Mwasalati v1.1 Firestore
/// database (7 collections: `transport_versions`, `settings`, `cities`,
/// `admins`, `landmarks`, `bus_lines`, `route_directions`) from the 194 Sana'a
/// GTFS routes and providing an immediate in-memory fallback dataset when
/// Firestore is empty or offline.
class DatabaseSeederService {
  static const String defaultVersionId = 'v2';
  static const String defaultCityId = 'sanaa';
  static const String defaultAdminUid = 'admin001';
  static const int _firestoreBatchLimit = 400;

  static const List<String> _routeColorPalette = <String>[
    '#E53935',
    '#1E88E5',
    '#43A047',
    '#FB8C00',
    '#8E24AA',
    '#00897B',
    '#3949AB',
    '#D81B60',
    '#6D4C41',
    '#546E7A',
  ];

  static SanaaSeedDataset? _cachedLocalDataset;

  /// Builds the deterministic, deduplicated Sana'a transport dataset in memory
  /// strictly following `docs/Mwasalati_Firestore_Architecture_v1.1.md`.
  static SanaaSeedDataset buildSanaaDataset({DateTime? timestamp}) {
    if (_cachedLocalDataset != null && timestamp == null) {
      return _cachedLocalDataset!;
    }

    final DateTime now = timestamp ?? DateTime(2026, 12, 1, 12, 0, 0);

    // 1. transport_versions (v2)
    final TransportVersionModel version = TransportVersionModel(
      versionId: defaultVersionId,
      description: 'شبكة مسارات باصات أمانة العاصمة صنعاء (194 مسار)',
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
      enabledCities: const <String>[defaultCityId],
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

    // 5. Extract & spatially deduplicate landmarks from the 194 routes
    final List<_TerminalCluster> clusters = <_TerminalCluster>[];
    for (final RawSanaaRouteEntry entry in kSanaaRawRoutes) {
      final List<String> parts = entry.routeName
          .split('⟵')
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList();
      final String startName = parts.isNotEmpty ? parts.first : entry.routeName;
      final String endName = parts.isNotEmpty ? parts.last : entry.headsign;

      _addToCluster(clusters, entry.startLat, entry.startLon, startName);
      _addToCluster(clusters, entry.endLat, entry.endLon, endName);
    }

    final List<LandmarkModel> landmarks = <LandmarkModel>[];
    for (int i = 0; i < clusters.length; i++) {
      final _TerminalCluster cluster = clusters[i];
      final String nameAr = cluster.canonicalName;
      landmarks.add(
        LandmarkModel(
          landmarkId: 'land_${(i + 1).toString().padLeft(3, '0')}',
          cityId: defaultCityId,
          nameAr: nameAr,
          nameEn: _toEnglishName(nameAr),
          category: inferCategory(nameAr),
          location: GeoPoint(
            double.parse(cluster.centerLat.toStringAsFixed(6)),
            double.parse(cluster.centerLng.toStringAsFixed(6)),
          ),
          status: RecordStatus.ACTIVE,
          createdAt: now,
          updatedAt: now,
          createdBy: defaultAdminUid,
          updatedBy: defaultAdminUid,
        ),
      );
    }

    // Add notable central Sana'a landmarks if not already within 250m of a cluster
    const List<({String nameAr, String nameEn, double lat, double lng})>
        extraLandmarks = <({
      String nameAr,
      String nameEn,
      double lat,
      double lng,
    })>[
      (
        nameAr: 'مستشفى الكويت',
        nameEn: 'Kuwait Hospital',
        lat: 15.354500,
        lng: 44.198500,
      ),
      (
        nameAr: 'مستشفى لبنان',
        nameEn: 'Lebanon Hospital',
        lat: 15.335000,
        lng: 44.192000,
      ),
      (
        nameAr: 'سيتي مارت - الزبيري',
        nameEn: 'City Mart - Al-Zubairi',
        lat: 15.359880,
        lng: 44.189150,
      ),
      (
        nameAr: 'الديرة مول',
        nameEn: 'Al-Deira Mall',
        lat: 15.340480,
        lng: 44.198689,
      ),
      (
        nameAr: 'مول الكميم',
        nameEn: 'Al-Kumaim Mall',
        lat: 15.338163,
        lng: 44.198683,
      ),
    ];

    for (final extra in extraLandmarks) {
      final bool nearExisting = landmarks.any(
        (LandmarkModel lm) =>
            GeoMath.haversineMeters(
              extra.lat,
              extra.lng,
              lm.location.latitude,
              lm.location.longitude,
            ) <=
            250.0,
      );
      if (!nearExisting) {
        final int idx = landmarks.length + 1;
        landmarks.add(
          LandmarkModel(
            landmarkId: 'land_${idx.toString().padLeft(3, '0')}',
            cityId: defaultCityId,
            nameAr: extra.nameAr,
            nameEn: extra.nameEn,
            category: inferCategory(extra.nameAr),
            location: GeoPoint(extra.lat, extra.lng),
            status: RecordStatus.ACTIVE,
            createdAt: now,
            updatedAt: now,
            createdBy: defaultAdminUid,
            updatedBy: defaultAdminUid,
          ),
        );
      }
    }

    final Map<String, LandmarkModel> landmarkById = <String, LandmarkModel>{
      for (final LandmarkModel lm in landmarks) lm.landmarkId: lm,
    };

    // 6. Pair bidirectional routes (GO + BACK) and build bus_lines + route_directions
    final List<bool> used = List<bool>.filled(kSanaaRawRoutes.length, false);
    final List<({RawSanaaRouteEntry go, RawSanaaRouteEntry? back})> grouped =
        <({RawSanaaRouteEntry go, RawSanaaRouteEntry? back})>[];

    for (int i = 0; i < kSanaaRawRoutes.length; i++) {
      if (used[i]) continue;
      final RawSanaaRouteEntry r1 = kSanaaRawRoutes[i];
      int? bestJ;
      double bestScore = double.infinity;

      for (int j = i + 1; j < kSanaaRawRoutes.length; j++) {
        if (used[j]) continue;
        final RawSanaaRouteEntry r2 = kSanaaRawRoutes[j];
        if (r1.busNumber != r2.busNumber) continue;

        final double dStartEnd = GeoMath.haversineMeters(
          r1.startLat,
          r1.startLon,
          r2.endLat,
          r2.endLon,
        );
        final double dEndStart = GeoMath.haversineMeters(
          r1.endLat,
          r1.endLon,
          r2.startLat,
          r2.startLon,
        );
        final double sumDist = dStartEnd + dEndStart;
        if (sumDist < 800.0 && (r1.distanceKm - r2.distanceKm).abs() < 2.5) {
          if (sumDist < bestScore) {
            bestScore = sumDist;
            bestJ = j;
          }
        }
      }

      used[i] = true;
      if (bestJ != null) {
        used[bestJ] = true;
        grouped.add((go: r1, back: kSanaaRawRoutes[bestJ]));
      } else {
        grouped.add((go: r1, back: null));
      }
    }

    final List<BusLineModel> busLines = <BusLineModel>[];
    final List<RouteDirectionModel> routeDirections = <RouteDirectionModel>[];
    final List<BusRouteComposite> composites = <BusRouteComposite>[];

    for (int idx = 0; idx < grouped.length; idx++) {
      final ({RawSanaaRouteEntry go, RawSanaaRouteEntry? back}) pair =
          grouped[idx];
      final int lineIndex = idx + 1;
      final String lineId = 'line_sna$lineIndex';
      final String lineCode = 'SNA$lineIndex';
      final String routeColor =
          _routeColorPalette[idx % _routeColorPalette.length];

      final String cleanLineNameAr = pair.go.routeName
          .replaceAll('⟵', '-')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final BusLineModel busLine = BusLineModel(
        lineId: lineId,
        lineCode: lineCode,
        cityId: defaultCityId,
        nameAr: cleanLineNameAr,
        nameEn: _toEnglishName(cleanLineNameAr),
        routeColor: routeColor,
        passengerCapacity: pair.go.busNumber,
        status: RecordStatus.ACTIVE,
        versionId: defaultVersionId,
        createdAt: now,
        updatedAt: now,
        publishedAt: now,
        createdBy: defaultAdminUid,
        updatedBy: defaultAdminUid,
      );
      busLines.add(busLine);

      final RouteDirectionModel goDir = _buildDirectionModel(
        entry: pair.go,
        direction: DirectionType.GO,
        lineId: lineId,
        lineCode: lineCode,
        landmarks: landmarks,
        now: now,
      );
      routeDirections.add(goDir);

      RouteDirectionModel? backDir;
      if (pair.back != null) {
        backDir = _buildDirectionModel(
          entry: pair.back!,
          direction: DirectionType.BACK,
          lineId: lineId,
          lineCode: lineCode,
          landmarks: landmarks,
          now: now,
        );
        routeDirections.add(backDir);
      }

      final List<LandmarkModel> landmarksGo = goDir.landmarkIds
          .map((String id) => landmarkById[id])
          .whereType<LandmarkModel>()
          .toList();
      final List<LandmarkModel> landmarksBack = backDir != null
          ? backDir.landmarkIds
              .map((String id) => landmarkById[id])
              .whereType<LandmarkModel>()
              .toList()
          : const <LandmarkModel>[];

      composites.add(
        BusRouteComposite(
          busLine: busLine,
          goDirection: goDir,
          backDirection: backDir,
          landmarksGo: landmarksGo,
          landmarksBack: landmarksBack,
        ),
      );
    }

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

  static void _addToCluster(
    List<_TerminalCluster> clusters,
    double lat,
    double lng,
    String name,
  ) {
    _TerminalCluster? bestCluster;
    double bestDist = 250.0;
    for (final _TerminalCluster c in clusters) {
      final double d = GeoMath.haversineMeters(
        lat,
        lng,
        c.centerLat,
        c.centerLng,
      );
      if (d <= bestDist) {
        bestDist = d;
        bestCluster = c;
      }
    }
    if (bestCluster != null) {
      bestCluster.addSample(lat, lng, name);
    } else {
      clusters.add(_TerminalCluster(lat, lng, name));
    }
  }

  static RouteDirectionModel _buildDirectionModel({
    required RawSanaaRouteEntry entry,
    required DirectionType direction,
    required String lineId,
    required String lineCode,
    required List<LandmarkModel> landmarks,
    required DateTime now,
  }) {
    final List<LatLng> pts = PolylineCodec.decodePolyline(entry.encodedPolyline);
    final List<String> landmarkIds = _linkLandmarksToPolyline(pts, landmarks);

    final String displayAr = entry.routeName
        .replaceAll('⟵', '←')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final String displayEn = _toEnglishName(displayAr);
    final int fareAmount = entry.distanceKm > 15.0 ? 200 : 100;
    final int estimatedMinutes = max(5, (entry.distanceKm / 0.35).round());

    return RouteDirectionModel(
      directionId: 'dir_${lineCode.toLowerCase()}_${direction == DirectionType.GO ? 'go' : 'back'}',
      lineId: lineId,
      cityId: defaultCityId,
      direction: direction,
      displayNameAr: displayAr,
      displayNameEn: displayEn,
      startLandmarkId: landmarkIds.first,
      endLandmarkId: landmarkIds.last,
      encodedPolyline: entry.encodedPolyline,
      landmarkIds: landmarkIds,
      fare: FareModel(amount: fareAmount, currency: 'YER'),
      distanceKm: entry.distanceKm,
      estimatedMinutes: estimatedMinutes,
      passengerCapacity: entry.busNumber,
      status: RecordStatus.ACTIVE,
      versionId: defaultVersionId,
      createdAt: now,
      updatedAt: now,
      createdBy: defaultAdminUid,
      updatedBy: defaultAdminUid,
    );
  }

  static List<String> _linkLandmarksToPolyline(
    List<LatLng> pts,
    List<LandmarkModel> landmarks,
  ) {
    if (pts.isEmpty || landmarks.isEmpty) {
      return const <String>['land_001'];
    }

    double minLat = pts.first.latitude;
    double maxLat = pts.first.latitude;
    double minLng = pts.first.longitude;
    double maxLng = pts.first.longitude;
    for (final LatLng p in pts) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    const double padDeg = 0.002; // ~220 m

    final List<_ProjectedStop> matched = <_ProjectedStop>[];
    for (final LandmarkModel lm in landmarks) {
      final double lat = lm.location.latitude;
      final double lng = lm.location.longitude;
      if (lat < minLat - padDeg ||
          lat > maxLat + padDeg ||
          lng < minLng - padDeg ||
          lng > maxLng + padDeg) {
        continue;
      }

      final ({double distanceMeters, double progress}) proj =
          _projectOntoPolyline(lm.latLng, pts);
      if (proj.distanceMeters <= 150.0) {
        matched.add(_ProjectedStop(lm.landmarkId, proj.progress));
      }
    }

    matched.sort((a, b) => a.progress.compareTo(b.progress));

    final String startId = _nearestLandmarkId(pts.first, landmarks);
    final String endId = _nearestLandmarkId(pts.last, landmarks);

    final List<String> ordered = <String>[
      startId,
      ...matched.map((e) => e.landmarkId),
      endId,
    ];

    final List<String> deduped = <String>[];
    for (final String id in ordered) {
      if (deduped.isEmpty || deduped.last != id) {
        deduped.add(id);
      }
    }
    if (deduped.length == 1) {
      deduped.add(endId);
    }
    return deduped;
  }

  static String _nearestLandmarkId(
    LatLng point,
    List<LandmarkModel> landmarks,
  ) {
    LandmarkModel best = landmarks.first;
    double bestDist = double.infinity;
    for (final LandmarkModel lm in landmarks) {
      final double d = GeoMath.haversineMeters(
        point.latitude,
        point.longitude,
        lm.location.latitude,
        lm.location.longitude,
      );
      if (d < bestDist) {
        bestDist = d;
        best = lm;
      }
    }
    return best.landmarkId;
  }

  static ({double distanceMeters, double progress}) _projectOntoPolyline(
    LatLng location,
    List<LatLng> polyline,
  ) {
    if (polyline.length == 1) {
      return (
        distanceMeters: GeoMath.haversineMeters(
          location.latitude,
          location.longitude,
          polyline.first.latitude,
          polyline.first.longitude,
        ),
        progress: 0.0,
      );
    }

    double minDist = double.infinity;
    double bestProgress = 0.0;
    for (int i = 0; i < polyline.length - 1; i++) {
      final LatLng v = polyline[i];
      final LatLng w = polyline[i + 1];
      final double dx = w.latitude - v.latitude;
      final double dy = w.longitude - v.longitude;
      final double lenSq = dx * dx + dy * dy;
      double t = 0.0;
      if (lenSq > 0) {
        t = (((location.latitude - v.latitude) * dx) +
                ((location.longitude - v.longitude) * dy)) /
            lenSq;
        t = t.clamp(0.0, 1.0);
      }
      final double cLat = v.latitude + t * dx;
      final double cLng = v.longitude + t * dy;
      final double dist = GeoMath.haversineMeters(
        location.latitude,
        location.longitude,
        cLat,
        cLng,
      );
      if (dist < minDist) {
        minDist = dist;
        bestProgress = i + t;
      }
    }
    return (distanceMeters: minDist, progress: bestProgress);
  }

  /// Intelligently infers [LandmarkCategory] from Arabic/English landmark names.
  static LandmarkCategory inferCategory(String name) {
    final String lower = name.toLowerCase();
    if (lower.contains('جامعة') ||
        lower.contains('مدرسة') ||
        lower.contains('معهد') ||
        lower.contains('كلية') ||
        lower.contains('الكلية') ||
        lower.contains('university') ||
        lower.contains('school') ||
        lower.contains('seeds')) {
      return LandmarkCategory.EDUCATION;
    }
    if (lower.contains('مستشفى') ||
        lower.contains('طبي') ||
        lower.contains('مجمع طبي') ||
        lower.contains('عيادة') ||
        lower.contains('hospital')) {
      return LandmarkCategory.HOSPITAL;
    }
    if (lower.contains('سفارة') ||
        lower.contains('وزارة') ||
        lower.contains('حكوم') ||
        lower.contains('أمانة') ||
        lower.contains('البريد') ||
        lower.contains('بريد') ||
        lower.contains('القيادة') ||
        lower.contains('embassy')) {
      return LandmarkCategory.GOVERNMENT;
    }
    if (lower.contains('مول') ||
        lower.contains('مارت') ||
        lower.contains('سنتر') ||
        lower.contains('هايبر') ||
        lower.contains('الهايبر') ||
        lower.contains('mall') ||
        lower.contains('mart')) {
      return LandmarkCategory.MALL;
    }
    if (lower.contains('سوق') ||
        lower.contains('باب اليمن') ||
        lower.contains('الخضار') ||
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
        lower.contains('دوار') ||
        lower.contains('جسر') ||
        lower.contains('موقف') ||
        lower.contains('شارع') ||
        lower.contains('خط') ||
        lower.contains('المطار') ||
        lower.contains('station')) {
      return LandmarkCategory.STATION;
    }
    return LandmarkCategory.OTHER;
  }

  static const Map<String, String> _knownTokensEn = <String, String>{
    'التحرير': 'Al-Tahrir',
    'باب اليمن': 'Bab Al-Yaman',
    'الجامعة الجديدة': 'New University',
    'الجامعة القديمة': 'Old University',
    'الجامعة': 'Sanaa University',
    'الرويشان': 'Al-Ruwishan',
    'المصباحي': 'Al-Misbahi',
    'الحصبة': 'Al-Hasaba',
    'بيت بوس': 'Bayt Baws',
    'شميلة': 'Shamila',
    'حده': 'Hadda',
    'عصر': 'Asr',
    'جدر': 'Jader',
    'الحثيلي': 'Al-Hutayli',
    'سعوان': 'Sawan',
    'شعوب': 'Shuub',
    'مذبح': 'Madhbah',
    'دار سلم': 'Dar Salm',
    'جولة عمران': 'Amran R/A',
    'جولة اية': 'Ayah R/A',
    'جولة الساعة': 'Clock R/A',
    'جولة 45': '45 R/A',
    'جولة 48': '48 R/A',
    'جولة تعز': 'Taiz R/A',
    'الصافية': 'Al-Safiyah',
    'هايل': 'Hayel',
    'بغداد': 'Baghdad',
    'الدائري': 'Ring Rd',
    'الستين': '60th St',
    'الخمسين': '50th St',
    'الاربعين': '40th St',
    'الثلاثين': '30th St',
    'الصباحة': 'Al-Sabaha',
    'حزيز': 'Hizyaz',
    'نقم': 'Nuqum',
    'ارتل': 'Artal',
    'الجمنة': 'Al-Jumna',
    'الروضة': 'Al-Rawda',
    'دارس': 'Daris',
    'صرف': 'Sarf',
    'المشهد': 'Al-Mashhad',
    'الامجاد': 'Al-Amjad',
    'ريماس': 'Rimas',
    'الكميم': 'Al-Kumaim',
    'فج عطان': 'Faj Attan',
    'العشاش': 'Al-Ashash',
    'قاع القيضي': 'Qaa Al-Qaydi',
    'جامعة ارحب': 'Arhab University',
    'المطار': 'Airport',
    'وادي ظهر': 'Wadi Dhahr',
    'شملان': 'Shamlan',
    'كلية المجتمع': 'Community College',
    'خط عمران': 'Amran Rd',
    'مازدا': 'Mazda',
    'الحتارش': 'Al-Hatarish',
    'بينون': 'Baynun',
    'ضبوة': 'Dhabwa',
    'هيلانة': 'Haylana',
    'العرة': 'Al-Arra',
    'العميري': 'Al-Umayri',
  };

  static const Map<String, String> _arabicCharMap = <String, String>{
    'ا': 'a',
    'أ': 'a',
    'إ': 'i',
    'آ': 'a',
    'ب': 'b',
    'ت': 't',
    'ث': 'th',
    'ج': 'j',
    'ح': 'h',
    'خ': 'kh',
    'د': 'd',
    'ذ': 'dh',
    'ر': 'r',
    'ز': 'z',
    'س': 's',
    'ش': 'sh',
    'ص': 's',
    'ض': 'd',
    'ط': 't',
    'ظ': 'z',
    'ع': 'a',
    'غ': 'gh',
    'ف': 'f',
    'ق': 'q',
    'ك': 'k',
    'ل': 'l',
    'م': 'm',
    'ن': 'n',
    'ه': 'h',
    'ة': 'a',
    'و': 'w',
    'ي': 'y',
    'ى': 'a',
    'ئ': 'y',
    'ؤ': 'w',
    'ء': '',
    '←': '->',
  };

  static String _toEnglishName(String arabic) {
    String out = arabic;
    final List<String> sortedKeys = _knownTokensEn.keys.toList()
      ..sort((String a, String b) => b.length.compareTo(a.length));
    for (final String key in sortedKeys) {
      if (out.contains(key)) {
        out = out.replaceAll(key, _knownTokensEn[key]!);
      }
    }

    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < out.length; i++) {
      final String ch = out[i];
      sb.write(_arabicCharMap[ch] ?? ch);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Seeds all 7 physical collections in Firestore using chunked [WriteBatch]
  /// operations (`<= 400` writes per batch to stay well under Firestore's 500 limit).
  /// If [forceReseed] is false, skips only if `transport_versions/v2` already exists.
  static Future<bool> seedSanaaTransportData({
    FirebaseFirestore? firestore,
    bool forceReseed = false,
  }) async {
    try {
      final FirebaseFirestore db = firestore ?? FirebaseFirestore.instance;

      if (!forceReseed) {
        final DocumentSnapshot<Map<String, dynamic>> v2Doc = await db
            .collection(TransportRepository.transportVersionsCollection)
            .doc(defaultVersionId)
            .get();
        if (v2Doc.exists) {
          debugPrint(
            'Firestore already contains transport_versions/$defaultVersionId; skipping seed.',
          );
          return false;
        }
      }

      final SanaaSeedDataset dataset = buildSanaaDataset();
      final List<_BatchWriteOp> ops = <_BatchWriteOp>[];

      // Enforce Single Published Version invariant on existing versions
      final QuerySnapshot<Map<String, dynamic>> publishedVersions = await db
          .collection(TransportRepository.transportVersionsCollection)
          .where('published', isEqualTo: true)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in publishedVersions.docs) {
        if (doc.id != dataset.version.versionId) {
          ops.add(_BatchWriteOp.update(doc.reference, {'published': false}));
        }
      }

      // 1. transport_versions
      ops.add(
        _BatchWriteOp.set(
          db
              .collection(TransportRepository.transportVersionsCollection)
              .doc(dataset.version.versionId),
          dataset.version.toFirestore(),
        ),
      );

      // 2. settings/general
      ops.add(
        _BatchWriteOp.set(
          db
              .collection(TransportRepository.settingsCollection)
              .doc(TransportRepository.settingsGeneralDoc),
          dataset.settings.toFirestore(),
        ),
      );

      // 3. cities/sanaa
      ops.add(
        _BatchWriteOp.set(
          db
              .collection(TransportRepository.citiesCollection)
              .doc(dataset.city.cityId),
          dataset.city.toFirestore(),
        ),
      );

      // 4. admins/admin001
      ops.add(
        _BatchWriteOp.set(
          db
              .collection(TransportRepository.adminsCollection)
              .doc(dataset.admin.uid),
          dataset.admin.toFirestore(),
        ),
      );

      // 5. landmarks
      for (final LandmarkModel landmark in dataset.landmarks) {
        ops.add(
          _BatchWriteOp.set(
            db
                .collection(TransportRepository.landmarksCollection)
                .doc(landmark.landmarkId),
            landmark.toFirestore(),
          ),
        );
      }

      // 6. bus_lines
      for (final BusLineModel busLine in dataset.busLines) {
        ops.add(
          _BatchWriteOp.set(
            db
                .collection(TransportRepository.busLinesCollection)
                .doc(busLine.lineId),
            busLine.toFirestore(),
          ),
        );
      }

      // 7. route_directions
      for (final RouteDirectionModel direction in dataset.routeDirections) {
        ops.add(
          _BatchWriteOp.set(
            db
                .collection(TransportRepository.routeDirectionsCollection)
                .doc(direction.directionId),
            direction.toFirestore(),
          ),
        );
      }

      // Commit in chunks of <= 400 writes per batch
      for (int i = 0; i < ops.length; i += _firestoreBatchLimit) {
        final int end = min(i + _firestoreBatchLimit, ops.length);
        final WriteBatch batch = db.batch();
        for (final _BatchWriteOp op in ops.sublist(i, end)) {
          if (op.isUpdate) {
            batch.update(op.ref, op.data);
          } else {
            batch.set(op.ref, op.data);
          }
        }
        await batch.commit();
      }

      TransportRepository.instance.primeCacheWithDataset(dataset);
      TransportRepository.instance.clearCache();
      debugPrint(
        'Successfully seeded Mwasalati $defaultVersionId collections: '
        '${dataset.busLines.length} lines, '
        '${dataset.routeDirections.length} directions, '
        '${dataset.landmarks.length} landmarks.',
      );
      return true;
    } catch (e) {
      debugPrint(
        'Error seeding Sanaa transport data to Firestore (local dataset primed): $e',
      );
      final SanaaSeedDataset dataset = buildSanaaDataset();
      TransportRepository.instance.primeCacheWithDataset(dataset);
      TransportRepository.instance.clearCache();
      return false;
    }
  }
}
