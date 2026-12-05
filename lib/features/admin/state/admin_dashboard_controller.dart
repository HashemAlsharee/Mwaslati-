import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/transport_repository.dart';
import '../../../core/services/database_seeder_service.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../admin_auth_service.dart';

/// The 7 Modules of the Super Admin Dashboard per Section 10.3 of
/// Mwasalati Firestore Architecture v1.1.
enum AdminModule {
  cities,
  busLines,
  routeDirections,
  landmarks,
  settings,
  versions,
  profile,
}

class AdminModuleMeta {
  final AdminModule module;
  final String titleAr;
  final String collectionName;
  final IconData icon;

  const AdminModuleMeta({
    required this.module,
    required this.titleAr,
    required this.collectionName,
    required this.icon,
  });
}

const List<AdminModuleMeta> kAdminModules = <AdminModuleMeta>[
  AdminModuleMeta(
    module: AdminModule.cities,
    titleAr: 'المدن',
    collectionName: 'cities',
    icon: Icons.location_city,
  ),
  AdminModuleMeta(
    module: AdminModule.busLines,
    titleAr: 'خطوط الباصات',
    collectionName: 'bus_lines',
    icon: Icons.directions_bus,
  ),
  AdminModuleMeta(
    module: AdminModule.routeDirections,
    titleAr: 'مسارات الاتجاهات',
    collectionName: 'route_directions',
    icon: Icons.alt_route,
  ),
  AdminModuleMeta(
    module: AdminModule.landmarks,
    titleAr: 'المعالم والمواقف',
    collectionName: 'landmarks',
    icon: Icons.place,
  ),
  AdminModuleMeta(
    module: AdminModule.settings,
    titleAr: 'الإعدادات',
    collectionName: 'settings/general',
    icon: Icons.tune,
  ),
  AdminModuleMeta(
    module: AdminModule.versions,
    titleAr: 'الإصدارات',
    collectionName: 'transport_versions',
    icon: Icons.published_with_changes,
  ),
  AdminModuleMeta(
    module: AdminModule.profile,
    titleAr: 'الملف الشخصي',
    collectionName: 'admins',
    icon: Icons.verified_user,
  ),
];

const List<String> kPresetRouteColors = <String>[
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

/// State controller managing the 7 Firestore collections, active module,
/// filters, seeder execution, and settings form controllers for [AdminDashboardScreen].
class AdminDashboardController extends ChangeNotifier {
  final ITransportRepository _repo;

  int _selectedModuleIndex = 0;
  bool _isLoading = true;
  bool _isSeeding = false;
  bool _isDisposed = false;

  List<CityModel> _cities = const <CityModel>[];
  List<BusLineModel> _busLines = const <BusLineModel>[];
  List<RouteDirectionModel> _routeDirections = const <RouteDirectionModel>[];
  List<LandmarkModel> _landmarks = const <LandmarkModel>[];
  SettingsModel? _settings;
  List<TransportVersionModel> _versions = const <TransportVersionModel>[];
  AdminModel? _currentAdmin;

  String? _selectedLineFilterForDirections;
  LandmarkCategory? _selectedCategoryFilterForLandmarks;
  String _landmarkSearchQuery = '';

  final TextEditingController transferThresholdCtrl = TextEditingController();
  final TextEditingController walkingThresholdCtrl = TextEditingController();
  final TextEditingController maintenanceMsgCtrl = TextEditingController();
  final TextEditingController currentVersionIdCtrl = TextEditingController();
  Set<String> _enabledCitiesSelection = <String>{'sanaa'};

  AdminDashboardController({ITransportRepository? repository})
      : _repo = repository ?? TransportRepository.instance;

  int get selectedModuleIndex => _selectedModuleIndex;
  AdminModule get selectedModule => AdminModule.values[_selectedModuleIndex];
  AdminModuleMeta get selectedModuleMeta => kAdminModules[_selectedModuleIndex];

  bool get isLoading => _isLoading;
  bool get isSeeding => _isSeeding;

  List<CityModel> get cities => List<CityModel>.unmodifiable(_cities);
  List<BusLineModel> get busLines => List<BusLineModel>.unmodifiable(_busLines);
  List<RouteDirectionModel> get routeDirections =>
      List<RouteDirectionModel>.unmodifiable(_routeDirections);
  List<LandmarkModel> get landmarks =>
      List<LandmarkModel>.unmodifiable(_landmarks);
  SettingsModel? get settings => _settings;
  List<TransportVersionModel> get versions =>
      List<TransportVersionModel>.unmodifiable(_versions);
  AdminModel? get currentAdmin => _currentAdmin;

  String? get selectedLineFilterForDirections =>
      _selectedLineFilterForDirections;
  LandmarkCategory? get selectedCategoryFilterForLandmarks =>
      _selectedCategoryFilterForLandmarks;
  String get landmarkSearchQuery => _landmarkSearchQuery;
  Set<String> get enabledCitiesSelection =>
      Set<String>.unmodifiable(_enabledCitiesSelection);

  String get adminUid => AdminAuthService.instance.currentAdminUid;
  String get currentVersionId => _settings?.currentVersionId ?? 'v1';

  Map<String, BusLineModel> get lineById => <String, BusLineModel>{
        for (final BusLineModel b in _busLines) b.lineId: b,
      };

  Map<String, LandmarkModel> get landmarkById => <String, LandmarkModel>{
        for (final LandmarkModel lm in _landmarks) lm.landmarkId: lm,
      };

  List<RouteDirectionModel> get filteredDirections {
    return _routeDirections.where((RouteDirectionModel d) {
      if (_selectedLineFilterForDirections != null &&
          _selectedLineFilterForDirections!.isNotEmpty) {
        return d.lineId == _selectedLineFilterForDirections;
      }
      return true;
    }).toList();
  }

  List<LandmarkModel> get filteredLandmarks {
    return _landmarks.where((LandmarkModel lm) {
      if (_selectedCategoryFilterForLandmarks != null &&
          lm.category != _selectedCategoryFilterForLandmarks) {
        return false;
      }
      if (_landmarkSearchQuery.trim().isNotEmpty) {
        final String q = ArabicNormalizer.normalize(_landmarkSearchQuery);
        return ArabicNormalizer.normalize(lm.nameAr).contains(q) ||
            ArabicNormalizer.normalize(lm.nameEn).contains(q) ||
            lm.landmarkId.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void selectModule(int index) {
    if (index < 0 || index >= kAdminModules.length) return;
    if (_selectedModuleIndex == index) return;
    _selectedModuleIndex = index;
    _safeNotify();
  }

  void openDirectionsForLine(String lineId) {
    _selectedLineFilterForDirections = lineId;
    _selectedModuleIndex = AdminModule.routeDirections.index;
    _safeNotify();
  }

  void setDirectionLineFilter(String? lineId) {
    _selectedLineFilterForDirections = lineId;
    _safeNotify();
  }

  void setLandmarkCategoryFilter(LandmarkCategory? category) {
    _selectedCategoryFilterForLandmarks = category;
    _safeNotify();
  }

  void setLandmarkSearchQuery(String query) {
    _landmarkSearchQuery = query;
    _safeNotify();
  }

  void toggleEnabledCity(String cityId, bool selected) {
    if (selected) {
      _enabledCitiesSelection.add(cityId);
      _safeNotify();
    } else if (_enabledCitiesSelection.length > 1) {
      _enabledCitiesSelection.remove(cityId);
      _safeNotify();
    }
  }

  Future<String?> initialize() async {
    if (!AdminAuthService.instance.isAuthenticated) {
      await AdminAuthService.instance.loginAsDemoSuperAdmin();
    }
    _currentAdmin = AdminAuthService.instance.currentAdmin;
    return reloadAllData();
  }

  Future<String?> reloadAllData() async {
    _isLoading = true;
    _safeNotify();
    try {
      final SettingsModel fetchedSettings =
          await _repo.getSettings(forceRefresh: true);
      final List<CityModel> fetchedCities =
          await _repo.getAllCitiesAdmin(forceRefresh: true);
      final List<BusLineModel> fetchedBusLines =
          await _repo.getAllBusLinesAdmin(forceRefresh: true);
      final List<RouteDirectionModel> fetchedDirections =
          await _repo.getAllRouteDirectionsAdmin(forceRefresh: true);
      final List<LandmarkModel> fetchedLandmarks =
          await _repo.getAllLandmarksAdmin(forceRefresh: true);
      final List<TransportVersionModel> fetchedVersions =
          await _repo.getAllTransportVersions(forceRefresh: true);

      if (_isDisposed) return null;

      _settings = fetchedSettings;
      _cities = fetchedCities;
      _busLines = fetchedBusLines;
      _routeDirections = fetchedDirections;
      _landmarks = fetchedLandmarks;
      _versions = fetchedVersions;

      transferThresholdCtrl.text = '${fetchedSettings.transferThreshold}';
      walkingThresholdCtrl.text = '${fetchedSettings.walkingThreshold}';
      maintenanceMsgCtrl.text = fetchedSettings.maintenanceMessage;
      currentVersionIdCtrl.text = fetchedSettings.currentVersionId;
      _enabledCitiesSelection =
          Set<String>.from(fetchedSettings.enabledCities);

      _isLoading = false;
      _safeNotify();
      return null;
    } catch (e) {
      if (_isDisposed) return null;
      _isLoading = false;
      _safeNotify();
      return 'حدث خطأ أثناء تحميل البيانات: $e';
    }
  }

  Future<({String message, bool isError})> runDatabaseSeeder() async {
    _isSeeding = true;
    _safeNotify();
    try {
      final bool seededOnline =
          await DatabaseSeederService.seedSanaaTransportData(forceReseed: true);
      await reloadAllData();
      _isSeeding = false;
      _safeNotify();
      return (
        message: seededOnline
            ? 'تمت مزامنة وزراعة بيانات صنعاء القياسية في المجموعات السبع بنجاح!'
            : 'تمت تهيئة ومزامنة بيانات صنعاء القياسية في الذاكرة المحلية بنجاح!',
        isError: false,
      );
    } catch (e) {
      _isSeeding = false;
      _safeNotify();
      return (
        message: 'تعذر تشغيل أداة الزراعة: $e',
        isError: true,
      );
    }
  }

  Future<void> saveCity(CityModel city) async {
    await _repo.saveCity(city);
    await reloadAllData();
  }

  Future<void> updateCityStatus(String cityId, RecordStatus nextStatus) async {
    await _repo.updateCityStatus(cityId, nextStatus, updatedBy: adminUid);
    await reloadAllData();
  }

  Future<void> saveBusLine(BusLineModel busLine) async {
    await _repo.saveBusLine(busLine);
    await reloadAllData();
  }

  Future<void> updateBusLineStatus(
    String lineId,
    RecordStatus nextStatus,
  ) async {
    await _repo.updateBusLineStatus(lineId, nextStatus, updatedBy: adminUid);
    await reloadAllData();
  }

  Future<void> saveRouteDirection(RouteDirectionModel direction) async {
    await _repo.saveRouteDirection(direction);
    await reloadAllData();
  }

  Future<void> updateRouteDirectionStatus(
    String directionId,
    RecordStatus nextStatus,
  ) async {
    await _repo.updateRouteDirectionStatus(
      directionId,
      nextStatus,
      updatedBy: adminUid,
    );
    await reloadAllData();
  }

  Future<void> saveLandmark(LandmarkModel landmark) async {
    await _repo.saveLandmark(landmark);
    await reloadAllData();
  }

  Future<void> updateLandmarkStatus(
    String landmarkId,
    RecordStatus nextStatus,
  ) async {
    await _repo.updateLandmarkStatus(
      landmarkId,
      nextStatus,
      updatedBy: adminUid,
    );
    await reloadAllData();
  }

  Future<void> saveSettingsChanges() async {
    final int transferMeters =
        int.tryParse(transferThresholdCtrl.text.trim()) ?? 150;
    final int walkingMeters =
        int.tryParse(walkingThresholdCtrl.text.trim()) ?? 500;
    final String maintenanceMsg = maintenanceMsgCtrl.text.trim();
    final String versionId = currentVersionIdCtrl.text.trim().isEmpty
        ? 'v1'
        : currentVersionIdCtrl.text.trim();
    final List<String> enabledCities = _enabledCitiesSelection.isEmpty
        ? <String>['sanaa']
        : _enabledCitiesSelection.toList();

    final SettingsModel updated = SettingsModel(
      transferThreshold: transferMeters,
      walkingThreshold: walkingMeters,
      maintenanceMessage: maintenanceMsg,
      currentVersionId: versionId,
      enabledCities: enabledCities,
      updatedAt: DateTime.now(),
      updatedBy: adminUid,
    );

    await _repo.saveSettings(updated);
    await reloadAllData();
  }

  Future<void> createVersion(TransportVersionModel version) async {
    await _repo.saveTransportVersion(version);
    if (version.published) {
      await _repo.publishTransportVersion(
        version.versionId,
        updatedBy: adminUid,
      );
    }
    await reloadAllData();
  }

  Future<void> publishVersion(String versionId) async {
    await _repo.publishTransportVersion(versionId, updatedBy: adminUid);
    await reloadAllData();
  }

  Future<void> logout() async {
    await AdminAuthService.instance.logout();
  }

  @override
  void dispose() {
    _isDisposed = true;
    transferThresholdCtrl.dispose();
    walkingThresholdCtrl.dispose();
    maintenanceMsgCtrl.dispose();
    currentVersionIdCtrl.dispose();
    super.dispose();
  }
}
