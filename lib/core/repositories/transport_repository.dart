import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/database_seeder_service.dart';

/// Repository contract for Mwasalati transportation data & administrative operations
/// strictly adhering to Mwasalati Firestore Architecture v1.1.
abstract class ITransportRepository {
  Future<bool> testConnection();
  Future<SettingsModel> getSettings({bool forceRefresh = false});
  Future<List<CityModel>> getActiveCities({bool forceRefresh = false});
  Future<List<BusLineModel>> getActiveBusLines({
    String cityId = 'sanaa',
    String? versionId,
    bool forceRefresh = false,
  });
  Future<List<RouteDirectionModel>> getActiveRouteDirections({
    String cityId = 'sanaa',
    String? lineId,
    String? versionId,
    bool forceRefresh = false,
  });
  Future<List<LandmarkModel>> getActiveLandmarks({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  });
  Future<List<BusRouteComposite>> getCompositeBusRoutes({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  });
  void clearCache();

  // Super Admin Read Operations (includes ACTIVE and ARCHIVED records)
  Future<List<CityModel>> getAllCitiesAdmin({bool forceRefresh = false});
  Future<List<BusLineModel>> getAllBusLinesAdmin({
    String? cityId,
    bool forceRefresh = false,
  });
  Future<List<RouteDirectionModel>> getAllRouteDirectionsAdmin({
    String? cityId,
    String? lineId,
    bool forceRefresh = false,
  });
  Future<List<LandmarkModel>> getAllLandmarksAdmin({
    String? cityId,
    bool forceRefresh = false,
  });
  Future<List<TransportVersionModel>> getAllTransportVersions({
    bool forceRefresh = false,
  });
  Future<List<AdminModel>> getAllAdmins({bool forceRefresh = false});
  Future<AdminModel?> verifySuperAdmin({String? uid, String? email});

  // Super Admin CRUD & Versioning Operations
  Future<void> saveCity(CityModel city);
  Future<void> updateCityStatus(
    String cityId,
    RecordStatus status, {
    required String updatedBy,
  });
  Future<void> saveBusLine(BusLineModel busLine);
  Future<void> updateBusLineStatus(
    String lineId,
    RecordStatus status, {
    required String updatedBy,
  });
  Future<void> saveRouteDirection(RouteDirectionModel direction);
  Future<void> updateRouteDirectionStatus(
    String directionId,
    RecordStatus status, {
    required String updatedBy,
  });
  Future<void> saveLandmark(LandmarkModel landmark);
  Future<void> updateLandmarkStatus(
    String landmarkId,
    RecordStatus status, {
    required String updatedBy,
  });
  Future<void> saveSettings(SettingsModel settings);
  Future<void> saveTransportVersion(TransportVersionModel version);
  Future<void> publishTransportVersion(
    String versionId, {
    required String updatedBy,
  });
}

/// Concrete Firestore repository implementation with in-memory caching,
/// local mutable state synchronization, and automatic fallback/auto-seed support
/// using [DatabaseSeederService] so both Passenger and Super Admin interfaces
/// work seamlessly online and offline.
class TransportRepository implements ITransportRepository {
  static final TransportRepository instance = TransportRepository._internal();
  factory TransportRepository({
    FirebaseFirestore? firestore,
    bool autoSeedWhenEmpty = true,
  }) {
    if (firestore != null) {
      return TransportRepository._custom(
        firestore,
        autoSeedWhenEmpty: autoSeedWhenEmpty,
      );
    }
    return instance;
  }

  TransportRepository._internal()
      : _customFirestore = null,
        _autoSeedWhenEmpty = true {
    _ensureLocalStoreInitialized();
  }

  TransportRepository._custom(
    this._customFirestore, {
    bool autoSeedWhenEmpty = true,
  }) : _autoSeedWhenEmpty = autoSeedWhenEmpty {
    _ensureLocalStoreInitialized();
  }

  final FirebaseFirestore? _customFirestore;
  final bool _autoSeedWhenEmpty;
  bool _hasAttemptedAutoSeed = false;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  bool get _isFirebaseReady =>
      _customFirestore != null || Firebase.apps.isNotEmpty;

  // Collection names strictly matching Section 5.1 of Architecture v1.1
  static const String citiesCollection = 'cities';
  static const String busLinesCollection = 'bus_lines';
  static const String routeDirectionsCollection = 'route_directions';
  static const String landmarksCollection = 'landmarks';
  static const String adminsCollection = 'admins';
  static const String settingsCollection = 'settings';
  static const String settingsGeneralDoc = 'general';
  static const String transportVersionsCollection = 'transport_versions';

  // Local mutable store (synchronized with Admin mutations & used when offline)
  bool _localStoreInitialized = false;
  late SettingsModel _localSettings;
  final Map<String, CityModel> _localCities = {};
  final Map<String, BusLineModel> _localBusLines = {};
  final Map<String, RouteDirectionModel> _localDirections = {};
  final Map<String, LandmarkModel> _localLandmarks = {};
  final Map<String, TransportVersionModel> _localVersions = {};
  final Map<String, AdminModel> _localAdmins = {};

  // Read caches
  SettingsModel? _cachedSettings;
  List<CityModel>? _cachedCities;
  final Map<String, List<BusLineModel>> _cachedBusLinesByCity = {};
  final Map<String, List<RouteDirectionModel>> _cachedDirectionsByCity = {};
  final Map<String, List<LandmarkModel>> _cachedLandmarksByCity = {};
  final Map<String, List<BusRouteComposite>> _cachedCompositesByCity = {};

  void _ensureLocalStoreInitialized() {
    if (_localStoreInitialized) return;
    final SanaaSeedDataset seed = DatabaseSeederService.buildSanaaDataset();
    _applyDatasetToLocalStore(seed);
    _localStoreInitialized = true;
  }

  void _applyDatasetToLocalStore(SanaaSeedDataset dataset) {
    _localSettings = dataset.settings;
    _localCities
      ..clear()
      ..[dataset.city.cityId] = dataset.city
      ..['aden'] = CityModel(
        cityId: 'aden',
        nameAr: 'عدن',
        nameEn: 'Aden',
        country: 'YE',
        status: RecordStatus.ARCHIVED,
        versionId: dataset.version.versionId,
        createdAt: dataset.city.createdAt,
        updatedAt: dataset.city.updatedAt,
        createdBy: dataset.admin.uid,
        updatedBy: dataset.admin.uid,
      )
      ..['taiz'] = CityModel(
        cityId: 'taiz',
        nameAr: 'تعز',
        nameEn: 'Taiz',
        country: 'YE',
        status: RecordStatus.ARCHIVED,
        versionId: dataset.version.versionId,
        createdAt: dataset.city.createdAt,
        updatedAt: dataset.city.updatedAt,
        createdBy: dataset.admin.uid,
        updatedBy: dataset.admin.uid,
      )
      ..['ibb'] = CityModel(
        cityId: 'ibb',
        nameAr: 'إب',
        nameEn: 'Ibb',
        country: 'YE',
        status: RecordStatus.ARCHIVED,
        versionId: dataset.version.versionId,
        createdAt: dataset.city.createdAt,
        updatedAt: dataset.city.updatedAt,
        createdBy: dataset.admin.uid,
        updatedBy: dataset.admin.uid,
      );

    _localBusLines.clear();
    for (final BusLineModel line in dataset.busLines) {
      _localBusLines[line.lineId] = line;
    }

    _localDirections.clear();
    for (final RouteDirectionModel dir in dataset.routeDirections) {
      _localDirections[dir.directionId] = dir;
    }

    _localLandmarks.clear();
    for (final LandmarkModel lm in dataset.landmarks) {
      _localLandmarks[lm.landmarkId] = lm;
    }

    _localVersions
      ..clear()
      ..[dataset.version.versionId] = dataset.version;

    _localAdmins
      ..clear()
      ..[dataset.admin.uid] = dataset.admin;
  }

  /// Injects a pre-built dataset into the in-memory cache (useful for testing or offline startup).
  void primeCacheWithDataset(SanaaSeedDataset dataset) {
    _applyDatasetToLocalStore(dataset);
    _localStoreInitialized = true;
    clearCache();
    _cachedSettings = dataset.settings;
    _cachedCities = [dataset.city];
    _cachedBusLinesByCity['${dataset.city.cityId}_any'] = dataset.busLines;
    _cachedBusLinesByCity[
            '${dataset.city.cityId}_${dataset.version.versionId}'] =
        dataset.busLines;
    _cachedDirectionsByCity['${dataset.city.cityId}_all_any'] =
        dataset.routeDirections;
    _cachedDirectionsByCity[
            '${dataset.city.cityId}_all_${dataset.version.versionId}'] =
        dataset.routeDirections;
    _cachedLandmarksByCity[dataset.city.cityId] = dataset.landmarks;
    _cachedCompositesByCity[dataset.city.cityId] = dataset.composites;
  }

  @override
  void clearCache() {
    _cachedSettings = null;
    _cachedCities = null;
    _cachedBusLinesByCity.clear();
    _cachedDirectionsByCity.clear();
    _cachedLandmarksByCity.clear();
    _cachedCompositesByCity.clear();
  }

  @override
  Future<bool> testConnection() async {
    try {
      if (Firebase.apps.isEmpty && _customFirestore == null) {
        await Firebase.initializeApp();
      }
      await _firestore
          .collection(settingsCollection)
          .doc(settingsGeneralDoc)
          .get();
      return true;
    } catch (e) {
      debugPrint(
          'Firebase connection check failed (using in-memory v1.1 fallback): $e');
      return false;
    }
  }

  @override
  Future<SettingsModel> getSettings({bool forceRefresh = false}) async {
    _ensureLocalStoreInitialized();
    if (!forceRefresh && _cachedSettings != null) {
      return _cachedSettings!;
    }
    if (_isFirebaseReady) {
      try {
        final DocumentSnapshot doc = await _firestore
            .collection(settingsCollection)
            .doc(settingsGeneralDoc)
            .get();
        if (doc.exists && doc.data() != null) {
          _cachedSettings = SettingsModel.fromFirestore(doc);
          _localSettings = _cachedSettings!;
          return _cachedSettings!;
        }
      } catch (e) {
        debugPrint('Error fetching settings/general: $e');
      }
    }
    _cachedSettings = _localSettings;
    return _cachedSettings!;
  }

  @override
  Future<List<CityModel>> getActiveCities({bool forceRefresh = false}) async {
    _ensureLocalStoreInitialized();
    if (!forceRefresh && _cachedCities != null) {
      return _cachedCities!;
    }
    if (_isFirebaseReady) {
      try {
        final QuerySnapshot snapshot = await _firestore
            .collection(citiesCollection)
            .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore())
            .get();
        if (snapshot.docs.isNotEmpty) {
          final List<CityModel> cities = snapshot.docs
              .map((doc) => CityModel.fromFirestore(doc))
              .toList();
          for (final c in cities) {
            _localCities[c.cityId] = c;
          }
          _cachedCities = cities;
          return _cachedCities!;
        }
      } catch (e) {
        debugPrint('Error fetching active cities: $e');
      }
    }
    _cachedCities = _localCities.values
        .where((c) => c.status == RecordStatus.ACTIVE)
        .toList();
    return _cachedCities!;
  }

  @override
  Future<List<BusLineModel>> getActiveBusLines({
    String cityId = 'sanaa',
    String? versionId,
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    final String cacheKey = '${cityId}_${versionId ?? 'any'}';
    if (!forceRefresh && _cachedBusLinesByCity.containsKey(cacheKey)) {
      return _cachedBusLinesByCity[cacheKey]!;
    }
    if (_isFirebaseReady) {
      try {
        Query query = _firestore
            .collection(busLinesCollection)
            .where('cityId', isEqualTo: cityId)
            .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore());

        if (versionId != null && versionId.isNotEmpty) {
          query = query.where('versionId', isEqualTo: versionId);
        }

        final QuerySnapshot snapshot = await query.get();
        if (snapshot.docs.isNotEmpty) {
          final List<BusLineModel> result = snapshot.docs
              .map((doc) => BusLineModel.fromFirestore(doc))
              .toList();
          for (final l in result) {
            _localBusLines[l.lineId] = l;
          }
          _cachedBusLinesByCity[cacheKey] = result;
          return result;
        }
      } catch (e) {
        debugPrint('Error fetching active bus lines for $cityId: $e');
      }
    }

    final List<BusLineModel> localActive = _localBusLines.values
        .where((l) =>
            l.cityId == cityId &&
            l.status == RecordStatus.ACTIVE &&
            (versionId == null ||
                versionId.isEmpty ||
                l.versionId == versionId))
        .toList();
    _cachedBusLinesByCity[cacheKey] = localActive;
    return localActive;
  }

  @override
  Future<List<RouteDirectionModel>> getActiveRouteDirections({
    String cityId = 'sanaa',
    String? lineId,
    String? versionId,
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    final String cacheKey =
        '${cityId}_${lineId ?? 'all'}_${versionId ?? 'any'}';
    if (!forceRefresh && _cachedDirectionsByCity.containsKey(cacheKey)) {
      return _cachedDirectionsByCity[cacheKey]!;
    }
    if (_isFirebaseReady) {
      try {
        Query query = _firestore
            .collection(routeDirectionsCollection)
            .where('cityId', isEqualTo: cityId)
            .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore());

        if (lineId != null && lineId.isNotEmpty) {
          query = query.where('lineId', isEqualTo: lineId);
        }
        if (versionId != null && versionId.isNotEmpty) {
          query = query.where('versionId', isEqualTo: versionId);
        }

        final QuerySnapshot snapshot = await query.get();
        if (snapshot.docs.isNotEmpty) {
          final List<RouteDirectionModel> result = snapshot.docs
              .map((doc) => RouteDirectionModel.fromFirestore(doc))
              .toList();
          for (final d in result) {
            _localDirections[d.directionId] = d;
          }
          _cachedDirectionsByCity[cacheKey] = result;
          return result;
        }
      } catch (e) {
        debugPrint('Error fetching active route directions for $cityId: $e');
      }
    }

    final List<RouteDirectionModel> localActive = _localDirections.values
        .where((d) =>
            d.cityId == cityId &&
            d.status == RecordStatus.ACTIVE &&
            (lineId == null || lineId.isEmpty || d.lineId == lineId) &&
            (versionId == null ||
                versionId.isEmpty ||
                d.versionId == versionId))
        .toList();
    _cachedDirectionsByCity[cacheKey] = localActive;
    return localActive;
  }

  @override
  Future<List<LandmarkModel>> getActiveLandmarks({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (!forceRefresh && _cachedLandmarksByCity.containsKey(cityId)) {
      return _cachedLandmarksByCity[cityId]!;
    }
    if (_isFirebaseReady) {
      try {
        final QuerySnapshot snapshot = await _firestore
            .collection(landmarksCollection)
            .where('cityId', isEqualTo: cityId)
            .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore())
            .get();

        if (snapshot.docs.isNotEmpty) {
          final List<LandmarkModel> result = snapshot.docs
              .map((doc) => LandmarkModel.fromFirestore(doc))
              .toList();
          for (final lm in result) {
            _localLandmarks[lm.landmarkId] = lm;
          }
          _cachedLandmarksByCity[cityId] = result;
          return result;
        }
      } catch (e) {
        debugPrint('Error fetching active landmarks for $cityId: $e');
      }
    }

    final List<LandmarkModel> localActive = _localLandmarks.values
        .where((lm) => lm.cityId == cityId && lm.status == RecordStatus.ACTIVE)
        .toList();
    _cachedLandmarksByCity[cityId] = localActive;
    return localActive;
  }

  List<BusRouteComposite> _buildCompositesFromEntities({
    required List<BusLineModel> lines,
    required List<RouteDirectionModel> directions,
    required List<LandmarkModel> landmarks,
  }) {
    final Map<String, LandmarkModel> landmarkMap = {
      for (final LandmarkModel lm in landmarks) lm.landmarkId: lm,
    };

    final List<BusRouteComposite> composites = [];

    for (final BusLineModel line in lines) {
      final List<RouteDirectionModel> lineDirections =
          directions.where((d) => d.lineId == line.lineId).toList();

      RouteDirectionModel? goDir;
      RouteDirectionModel? backDir;

      for (final RouteDirectionModel dir in lineDirections) {
        if (dir.direction == DirectionType.GO) {
          goDir = dir;
        } else if (dir.direction == DirectionType.BACK) {
          backDir = dir;
        }
      }

      final List<LandmarkModel> landmarksGo = goDir != null
          ? goDir.landmarkIds
              .map((id) => landmarkMap[id])
              .whereType<LandmarkModel>()
              .toList()
          : const <LandmarkModel>[];

      final List<LandmarkModel> landmarksBack = backDir != null
          ? backDir.landmarkIds
              .map((id) => landmarkMap[id])
              .whereType<LandmarkModel>()
              .toList()
          : const <LandmarkModel>[];

      composites.add(
        BusRouteComposite(
          busLine: line,
          goDirection: goDir,
          backDirection: backDir,
          landmarksGo: landmarksGo,
          landmarksBack: landmarksBack,
        ),
      );
    }

    return composites;
  }

  @override
  Future<List<BusRouteComposite>> getCompositeBusRoutes({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (!forceRefresh && _cachedCompositesByCity.containsKey(cityId)) {
      return _cachedCompositesByCity[cityId]!;
    }

    if (_isFirebaseReady) {
      try {
        final SettingsModel settings =
            await getSettings(forceRefresh: forceRefresh);
        final String? targetVersionId = settings.currentVersionId.isNotEmpty
            ? settings.currentVersionId
            : null;

        bool upgradedToV2 = false;
        if (targetVersionId != DatabaseSeederService.defaultVersionId &&
            _autoSeedWhenEmpty &&
            !_hasAttemptedAutoSeed &&
            cityId == DatabaseSeederService.defaultCityId) {
          _hasAttemptedAutoSeed = true;
          upgradedToV2 = await DatabaseSeederService.seedSanaaTransportData(
            firestore: _firestore,
            forceReseed: false,
          );
        }

        if (!upgradedToV2) {
          final QuerySnapshot linesSnap = await _firestore
              .collection(busLinesCollection)
              .where('cityId', isEqualTo: cityId)
              .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore())
              .get();

          final QuerySnapshot dirsSnap = await _firestore
              .collection(routeDirectionsCollection)
              .where('cityId', isEqualTo: cityId)
              .where('status', isEqualTo: RecordStatus.ACTIVE.toFirestore())
              .get();

          if (linesSnap.docs.isEmpty || dirsSnap.docs.isEmpty) {
            if (_autoSeedWhenEmpty &&
                !_hasAttemptedAutoSeed &&
                cityId == DatabaseSeederService.defaultCityId) {
              _hasAttemptedAutoSeed = true;
              await DatabaseSeederService.seedSanaaTransportData(
                firestore: _firestore,
                forceReseed: true,
              );
            }
          } else {
            List<BusLineModel> lines = linesSnap.docs
                .map((doc) => BusLineModel.fromFirestore(doc))
                .toList();
            for (final l in lines) {
              _localBusLines[l.lineId] = l;
            }
            if (targetVersionId != null) {
              final List<BusLineModel> versionFiltered =
                  lines.where((l) => l.versionId == targetVersionId).toList();
              if (versionFiltered.isNotEmpty) {
                lines = versionFiltered;
              }
            }

            List<RouteDirectionModel> directions = dirsSnap.docs
                .map((doc) => RouteDirectionModel.fromFirestore(doc))
                .toList();
            for (final d in directions) {
              _localDirections[d.directionId] = d;
            }
            if (targetVersionId != null) {
              final List<RouteDirectionModel> versionFiltered = directions
                  .where((d) => d.versionId == targetVersionId)
                  .toList();
              if (versionFiltered.isNotEmpty) {
                directions = versionFiltered;
              }
            }

            final List<LandmarkModel> landmarks = await getActiveLandmarks(
              cityId: cityId,
              forceRefresh: forceRefresh,
            );

            final List<BusRouteComposite> composites =
                _buildCompositesFromEntities(
              lines: lines,
              directions: directions,
              landmarks: landmarks,
            );

            if (composites.any((c) => c.primaryPolyline.isNotEmpty)) {
              _cachedCompositesByCity[cityId] = composites;
              return composites;
            }
          }
        }
      } catch (e) {
        debugPrint(
            'Error building composite routes from Firestore, falling back to local v1.1 store: $e');
      }
    }

    // Build composites dynamically from local mutable store (reflects all offline Admin edits!)
    final List<BusLineModel> localLines = _localBusLines.values
        .where((l) => l.cityId == cityId && l.status == RecordStatus.ACTIVE)
        .toList();
    final List<RouteDirectionModel> localDirs = _localDirections.values
        .where((d) => d.cityId == cityId && d.status == RecordStatus.ACTIVE)
        .toList();
    final List<LandmarkModel> localLandmarks = _localLandmarks.values
        .where((lm) => lm.cityId == cityId && lm.status == RecordStatus.ACTIVE)
        .toList();

    final List<BusRouteComposite> localComposites =
        _buildCompositesFromEntities(
      lines: localLines,
      directions: localDirs,
      landmarks: localLandmarks,
    );
    _cachedCompositesByCity[cityId] = localComposites;
    return localComposites;
  }

  // ---------------------------------------------------------------------------
  // Super Admin Read Operations (ACTIVE + ARCHIVED)
  // ---------------------------------------------------------------------------

  @override
  Future<List<CityModel>> getAllCitiesAdmin({bool forceRefresh = false}) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        final QuerySnapshot snapshot =
            await _firestore.collection(citiesCollection).get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final CityModel city = CityModel.fromFirestore(doc);
            _localCities[city.cityId] = city;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllCities fallback to local store: $e');
      }
    }
    final List<CityModel> list = _localCities.values.toList()
      ..sort((a, b) => a.cityId.compareTo(b.cityId));
    return list;
  }

  @override
  Future<List<BusLineModel>> getAllBusLinesAdmin({
    String? cityId,
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        Query query = _firestore.collection(busLinesCollection);
        if (cityId != null && cityId.isNotEmpty) {
          query = query.where('cityId', isEqualTo: cityId);
        }
        final QuerySnapshot snapshot = await query.get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final BusLineModel line = BusLineModel.fromFirestore(doc);
            _localBusLines[line.lineId] = line;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllBusLines fallback to local store: $e');
      }
    }
    final List<BusLineModel> list = _localBusLines.values
        .where((l) => cityId == null || cityId.isEmpty || l.cityId == cityId)
        .toList()
      ..sort((a, b) => a.lineCode.compareTo(b.lineCode));
    return list;
  }

  @override
  Future<List<RouteDirectionModel>> getAllRouteDirectionsAdmin({
    String? cityId,
    String? lineId,
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        Query query = _firestore.collection(routeDirectionsCollection);
        if (cityId != null && cityId.isNotEmpty) {
          query = query.where('cityId', isEqualTo: cityId);
        }
        if (lineId != null && lineId.isNotEmpty) {
          query = query.where('lineId', isEqualTo: lineId);
        }
        final QuerySnapshot snapshot = await query.get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final RouteDirectionModel dir =
                RouteDirectionModel.fromFirestore(doc);
            _localDirections[dir.directionId] = dir;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllRouteDirections fallback to local store: $e');
      }
    }
    final List<RouteDirectionModel> list = _localDirections.values
        .where((d) =>
            (cityId == null || cityId.isEmpty || d.cityId == cityId) &&
            (lineId == null || lineId.isEmpty || d.lineId == lineId))
        .toList()
      ..sort((a, b) => a.directionId.compareTo(b.directionId));
    return list;
  }

  @override
  Future<List<LandmarkModel>> getAllLandmarksAdmin({
    String? cityId,
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        Query query = _firestore.collection(landmarksCollection);
        if (cityId != null && cityId.isNotEmpty) {
          query = query.where('cityId', isEqualTo: cityId);
        }
        final QuerySnapshot snapshot = await query.get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final LandmarkModel lm = LandmarkModel.fromFirestore(doc);
            _localLandmarks[lm.landmarkId] = lm;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllLandmarks fallback to local store: $e');
      }
    }
    final List<LandmarkModel> list = _localLandmarks.values
        .where((lm) => cityId == null || cityId.isEmpty || lm.cityId == cityId)
        .toList()
      ..sort((a, b) => a.landmarkId.compareTo(b.landmarkId));
    return list;
  }

  @override
  Future<List<TransportVersionModel>> getAllTransportVersions({
    bool forceRefresh = false,
  }) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        final QuerySnapshot snapshot =
            await _firestore.collection(transportVersionsCollection).get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final TransportVersionModel v =
                TransportVersionModel.fromFirestore(doc);
            _localVersions[v.versionId] = v;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllTransportVersions fallback to local store: $e');
      }
    }
    final List<TransportVersionModel> list = _localVersions.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<AdminModel>> getAllAdmins({bool forceRefresh = false}) async {
    _ensureLocalStoreInitialized();
    if (_isFirebaseReady) {
      try {
        final QuerySnapshot snapshot =
            await _firestore.collection(adminsCollection).get();
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final AdminModel admin = AdminModel.fromFirestore(doc);
            _localAdmins[admin.uid] = admin;
          }
        }
      } catch (e) {
        debugPrint('Admin getAllAdmins fallback to local store: $e');
      }
    }
    return _localAdmins.values.toList();
  }

  @override
  Future<AdminModel?> verifySuperAdmin({String? uid, String? email}) async {
    final List<AdminModel> admins = await getAllAdmins(forceRefresh: true);
    for (final AdminModel admin in admins) {
      final bool uidMatches =
          uid != null && uid.isNotEmpty && admin.uid == uid.trim();
      final bool emailMatches = email != null &&
          email.isNotEmpty &&
          admin.email.toLowerCase() == email.trim().toLowerCase();
      if ((uidMatches || emailMatches) &&
          admin.role == AdminRole.SUPER_ADMIN &&
          admin.status == RecordStatus.ACTIVE) {
        return admin;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Super Admin CRUD & Versioning Operations (Soft Delete via RecordStatus)
  // ---------------------------------------------------------------------------

  @override
  Future<void> saveCity(CityModel city) async {
    _ensureLocalStoreInitialized();
    _localCities[city.cityId] = city;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(citiesCollection)
            .doc(city.cityId)
            .set(city.toFirestore());
      } catch (e) {
        debugPrint('Firestore saveCity failed (saved in local store): $e');
      }
    }
  }

  @override
  Future<void> updateCityStatus(
    String cityId,
    RecordStatus status, {
    required String updatedBy,
  }) async {
    _ensureLocalStoreInitialized();
    final CityModel? existing = _localCities[cityId];
    if (existing != null) {
      _localCities[cityId] = existing.copyWith(
        status: status,
        updatedAt: DateTime.now(),
        updatedBy: updatedBy,
      );
    }
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore.collection(citiesCollection).doc(cityId).update({
          'status': status.toFirestore(),
          'updatedAt': Timestamp.now(),
          'updatedBy': updatedBy,
        });
      } catch (e) {
        debugPrint(
            'Firestore updateCityStatus failed (updated in local store): $e');
      }
    }
  }

  @override
  Future<void> saveBusLine(BusLineModel busLine) async {
    _ensureLocalStoreInitialized();
    _localBusLines[busLine.lineId] = busLine;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(busLinesCollection)
            .doc(busLine.lineId)
            .set(busLine.toFirestore());
      } catch (e) {
        debugPrint('Firestore saveBusLine failed (saved in local store): $e');
      }
    }
  }

  @override
  Future<void> updateBusLineStatus(
    String lineId,
    RecordStatus status, {
    required String updatedBy,
  }) async {
    _ensureLocalStoreInitialized();
    final BusLineModel? existing = _localBusLines[lineId];
    if (existing != null) {
      _localBusLines[lineId] = existing.copyWith(
        status: status,
        updatedAt: DateTime.now(),
        updatedBy: updatedBy,
      );
    }
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore.collection(busLinesCollection).doc(lineId).update({
          'status': status.toFirestore(),
          'updatedAt': Timestamp.now(),
          'updatedBy': updatedBy,
        });
      } catch (e) {
        debugPrint(
            'Firestore updateBusLineStatus failed (updated in local store): $e');
      }
    }
  }

  @override
  Future<void> saveRouteDirection(RouteDirectionModel direction) async {
    _ensureLocalStoreInitialized();
    _localDirections[direction.directionId] = direction;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(routeDirectionsCollection)
            .doc(direction.directionId)
            .set(direction.toFirestore());
      } catch (e) {
        debugPrint(
            'Firestore saveRouteDirection failed (saved in local store): $e');
      }
    }
  }

  @override
  Future<void> updateRouteDirectionStatus(
    String directionId,
    RecordStatus status, {
    required String updatedBy,
  }) async {
    _ensureLocalStoreInitialized();
    final RouteDirectionModel? existing = _localDirections[directionId];
    if (existing != null) {
      _localDirections[directionId] = existing.copyWith(
        status: status,
        updatedAt: DateTime.now(),
        updatedBy: updatedBy,
      );
    }
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(routeDirectionsCollection)
            .doc(directionId)
            .update({
          'status': status.toFirestore(),
          'updatedAt': Timestamp.now(),
          'updatedBy': updatedBy,
        });
      } catch (e) {
        debugPrint(
            'Firestore updateRouteDirectionStatus failed (updated in local store): $e');
      }
    }
  }

  @override
  Future<void> saveLandmark(LandmarkModel landmark) async {
    _ensureLocalStoreInitialized();
    _localLandmarks[landmark.landmarkId] = landmark;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(landmarksCollection)
            .doc(landmark.landmarkId)
            .set(landmark.toFirestore());
      } catch (e) {
        debugPrint('Firestore saveLandmark failed (saved in local store): $e');
      }
    }
  }

  @override
  Future<void> updateLandmarkStatus(
    String landmarkId,
    RecordStatus status, {
    required String updatedBy,
  }) async {
    _ensureLocalStoreInitialized();
    final LandmarkModel? existing = _localLandmarks[landmarkId];
    if (existing != null) {
      _localLandmarks[landmarkId] = existing.copyWith(
        status: status,
        updatedAt: DateTime.now(),
        updatedBy: updatedBy,
      );
    }
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(landmarksCollection)
            .doc(landmarkId)
            .update({
          'status': status.toFirestore(),
          'updatedAt': Timestamp.now(),
          'updatedBy': updatedBy,
        });
      } catch (e) {
        debugPrint(
            'Firestore updateLandmarkStatus failed (updated in local store): $e');
      }
    }
  }

  @override
  Future<void> saveSettings(SettingsModel settings) async {
    _ensureLocalStoreInitialized();
    _localSettings = settings;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(settingsCollection)
            .doc(settingsGeneralDoc)
            .set(settings.toFirestore());
      } catch (e) {
        debugPrint('Firestore saveSettings failed (saved in local store): $e');
      }
    }
  }

  @override
  Future<void> saveTransportVersion(TransportVersionModel version) async {
    _ensureLocalStoreInitialized();
    _localVersions[version.versionId] = version;
    clearCache();
    if (_isFirebaseReady) {
      try {
        await _firestore
            .collection(transportVersionsCollection)
            .doc(version.versionId)
            .set(version.toFirestore());
      } catch (e) {
        debugPrint(
            'Firestore saveTransportVersion failed (saved in local store): $e');
      }
    }
  }

  /// Publishes a single [versionId] and ensures all other documents in
  /// `transport_versions` have `published = false` (Single Published Version Constraint),
  /// while updating `settings/general.currentVersionId`.
  @override
  Future<void> publishTransportVersion(
    String versionId, {
    required String updatedBy,
  }) async {
    _ensureLocalStoreInitialized();
    final DateTime nowDt = DateTime.now();

    for (final String key in _localVersions.keys.toList()) {
      final TransportVersionModel ver = _localVersions[key]!;
      final bool isTarget = key == versionId;
      _localVersions[key] = ver.copyWith(
        published: isTarget,
        publishedAt: isTarget ? nowDt : ver.publishedAt,
      );
    }

    _localSettings = _localSettings.copyWith(
      currentVersionId: versionId,
      updatedAt: nowDt,
      updatedBy: updatedBy,
    );
    clearCache();

    if (_isFirebaseReady) {
      try {
        final WriteBatch batch = _firestore.batch();
        final Timestamp now = Timestamp.fromDate(nowDt);

        final QuerySnapshot allVersions =
            await _firestore.collection(transportVersionsCollection).get();

        for (final QueryDocumentSnapshot doc in allVersions.docs) {
          final bool isTarget = doc.id == versionId;
          batch.update(doc.reference, {
            'published': isTarget,
            if (isTarget) 'publishedAt': now,
          });
        }

        final DocumentReference settingsRef =
            _firestore.collection(settingsCollection).doc(settingsGeneralDoc);
        batch.set(
          settingsRef,
          {
            'currentVersionId': versionId,
            'updatedAt': now,
            'updatedBy': updatedBy,
          },
          SetOptions(merge: true),
        );

        await batch.commit();
      } catch (e) {
        debugPrint(
            'Firestore publishTransportVersion failed (updated in local store): $e');
      }
    }
  }
}
