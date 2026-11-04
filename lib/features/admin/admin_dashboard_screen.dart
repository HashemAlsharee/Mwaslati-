import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/repositories/transport_repository.dart';
import '../../core/services/database_seeder_service.dart';
import '../../core/services/maps_service.dart';
import '../../core/widgets/trip_details_widget.dart';
import 'admin_auth_service.dart';
import 'admin_login_screen.dart';
import 'widgets/landmark_editor_dialog.dart';
import 'widgets/route_direction_editor_dialog.dart';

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

class _AdminModuleMeta {
  final AdminModule module;
  final String titleAr;
  final String collectionName;
  final IconData icon;

  const _AdminModuleMeta({
    required this.module,
    required this.titleAr,
    required this.collectionName,
    required this.icon,
  });
}

const List<_AdminModuleMeta> _kAdminModules = <_AdminModuleMeta>[
  _AdminModuleMeta(
    module: AdminModule.cities,
    titleAr: 'المدن',
    collectionName: 'cities',
    icon: Icons.location_city,
  ),
  _AdminModuleMeta(
    module: AdminModule.busLines,
    titleAr: 'خطوط الباصات',
    collectionName: 'bus_lines',
    icon: Icons.directions_bus,
  ),
  _AdminModuleMeta(
    module: AdminModule.routeDirections,
    titleAr: 'مسارات الاتجاهات',
    collectionName: 'route_directions',
    icon: Icons.alt_route,
  ),
  _AdminModuleMeta(
    module: AdminModule.landmarks,
    titleAr: 'المعالم والمواقف',
    collectionName: 'landmarks',
    icon: Icons.place,
  ),
  _AdminModuleMeta(
    module: AdminModule.settings,
    titleAr: 'الإعدادات',
    collectionName: 'settings/general',
    icon: Icons.tune,
  ),
  _AdminModuleMeta(
    module: AdminModule.versions,
    titleAr: 'الإصدارات',
    collectionName: 'transport_versions',
    icon: Icons.published_with_changes,
  ),
  _AdminModuleMeta(
    module: AdminModule.profile,
    titleAr: 'الملف الشخصي',
    collectionName: 'admins',
    icon: Icons.verified_user,
  ),
];

const List<String> _kPresetRouteColors = <String>[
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

/// Responsive Super Admin Dashboard implementing all 7 modules specified in
/// Section 10 of `docs/Mwasalati_Firestore_Architecture_v1.1.md` and FR-11..FR-15.
///
/// - Wide screens (`>= 800px`): permanent RTL `NavigationRail` / Sidebar.
/// - Mobile screens (`< 800px`): `Drawer` + scrollable top module selector bar.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final ITransportRepository _repo = TransportRepository.instance;

  int _selectedModuleIndex = 0;
  bool _isLoading = true;
  bool _isSeeding = false;

  // Data state across the 7 collections
  List<CityModel> _cities = [];
  List<BusLineModel> _busLines = [];
  List<RouteDirectionModel> _routeDirections = [];
  List<LandmarkModel> _landmarks = [];
  SettingsModel? _settings;
  List<TransportVersionModel> _versions = [];
  AdminModel? _currentAdmin;

  // Filters
  String? _selectedLineFilterForDirections;
  LandmarkCategory? _selectedCategoryFilterForLandmarks;
  String _landmarkSearchQuery = '';

  // Settings form controllers
  final TextEditingController _transferThresholdCtrl = TextEditingController();
  final TextEditingController _walkingThresholdCtrl = TextEditingController();
  final TextEditingController _maintenanceMsgCtrl = TextEditingController();
  final TextEditingController _currentVersionIdCtrl = TextEditingController();
  Set<String> _enabledCitiesSelection = <String>{'sanaa'};

  @override
  void initState() {
    super.initState();
    _initDashboard();
  }

  @override
  void dispose() {
    _transferThresholdCtrl.dispose();
    _walkingThresholdCtrl.dispose();
    _maintenanceMsgCtrl.dispose();
    _currentVersionIdCtrl.dispose();
    super.dispose();
  }

  String get _adminUid => AdminAuthService.instance.currentAdminUid;
  String get _currentVersionId => _settings?.currentVersionId ?? 'v1';

  Future<void> _initDashboard() async {
    if (!AdminAuthService.instance.isAuthenticated) {
      await AdminAuthService.instance.loginAsDemoSuperAdmin();
    }
    _currentAdmin = AdminAuthService.instance.currentAdmin;
    await _reloadAllData();
  }

  Future<void> _reloadAllData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final SettingsModel settings =
          await _repo.getSettings(forceRefresh: true);
      final List<CityModel> cities =
          await _repo.getAllCitiesAdmin(forceRefresh: true);
      final List<BusLineModel> busLines =
          await _repo.getAllBusLinesAdmin(forceRefresh: true);
      final List<RouteDirectionModel> directions =
          await _repo.getAllRouteDirectionsAdmin(forceRefresh: true);
      final List<LandmarkModel> landmarks =
          await _repo.getAllLandmarksAdmin(forceRefresh: true);
      final List<TransportVersionModel> versions =
          await _repo.getAllTransportVersions(forceRefresh: true);

      if (!mounted) return;
      setState(() {
        _settings = settings;
        _cities = cities;
        _busLines = busLines;
        _routeDirections = directions;
        _landmarks = landmarks;
        _versions = versions;

        _transferThresholdCtrl.text = '${settings.transferThreshold}';
        _walkingThresholdCtrl.text = '${settings.walkingThreshold}';
        _maintenanceMsgCtrl.text = settings.maintenanceMessage;
        _currentVersionIdCtrl.text = settings.currentVersionId;
        _enabledCitiesSelection = Set<String>.from(settings.enabledCities);

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showSnack('حدث خطأ أثناء تحميل البيانات: $e', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red[700] : Colors.green[700],
      ),
    );
  }

  Future<void> _runDatabaseSeeder() async {
    setState(() {
      _isSeeding = true;
    });
    try {
      final bool seededOnline =
          await DatabaseSeederService.seedSanaaTransportData(forceReseed: true);
      await _reloadAllData();
      if (!mounted) return;
      setState(() {
        _isSeeding = false;
      });
      _showSnack(
        seededOnline
            ? 'تمت مزامنة وزراعة بيانات صنعاء القياسية في المجموعات السبع بنجاح!'
            : 'تمت تهيئة ومزامنة بيانات صنعاء القياسية في الذاكرة المحلية بنجاح!',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSeeding = false;
      });
      _showSnack('تعذر تشغيل أداة الزراعة: $e', isError: true);
    }
  }

  // ===========================================================================
  // MODULE 1: CITIES (القسم 10.4)
  // ===========================================================================

  Future<void> _showCityDialog({CityModel? existing}) async {
    final TextEditingController cityIdCtrl =
        TextEditingController(text: existing?.cityId ?? '');
    final TextEditingController nameArCtrl =
        TextEditingController(text: existing?.nameAr ?? '');
    final TextEditingController nameEnCtrl =
        TextEditingController(text: existing?.nameEn ?? '');
    final TextEditingController countryCtrl =
        TextEditingController(text: existing?.country ?? 'YE');
    final TextEditingController versionCtrl = TextEditingController(
      text: existing?.versionId ?? _currentVersionId,
    );
    RecordStatus status = existing?.status ?? RecordStatus.ACTIVE;

    final CityModel? result = await showDialog<CityModel>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text(
                  existing == null
                      ? 'إضافة مدينة جديدة (cities)'
                      : 'تعديل مدينة (${existing.nameAr})',
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: cityIdCtrl,
                        readOnly: existing != null,
                        decoration: const InputDecoration(
                          labelText: 'معرف المدينة (cityId مثل sanaa, aden)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nameArCtrl,
                        decoration: const InputDecoration(
                          labelText: 'الاسم بالعربية (nameAr)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nameEnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'الاسم بالإنجليزية (nameEn)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: countryCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الدولة (country)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: versionCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الإصدار (versionId)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<RecordStatus>(
                        value: status,
                        decoration: const InputDecoration(
                          labelText: 'الحالة (status)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: RecordStatus.ACTIVE,
                            child: Text('نشط (ACTIVE)'),
                          ),
                          DropdownMenuItem(
                            value: RecordStatus.ARCHIVED,
                            child: Text('مؤرشف (ARCHIVED)'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => status = val);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final String id = cityIdCtrl.text.trim().toLowerCase();
                      final String ar = nameArCtrl.text.trim();
                      if (id.isEmpty || ar.isEmpty) return;
                      final DateTime now = DateTime.now();
                      Navigator.of(ctx).pop(
                        CityModel(
                          cityId: id,
                          nameAr: ar,
                          nameEn: nameEnCtrl.text.trim().isEmpty
                              ? id
                              : nameEnCtrl.text.trim(),
                          country: countryCtrl.text.trim().isEmpty
                              ? 'YE'
                              : countryCtrl.text.trim(),
                          status: status,
                          versionId: versionCtrl.text.trim().isEmpty
                              ? _currentVersionId
                              : versionCtrl.text.trim(),
                          createdAt: existing?.createdAt ?? now,
                          updatedAt: now,
                          createdBy: existing?.createdBy ?? _adminUid,
                          updatedBy: _adminUid,
                        ),
                      );
                    },
                    child: const Text('حفظ'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      await _repo.saveCity(result);
      await _reloadAllData();
      _showSnack('تم حفظ المدينة (${result.nameAr}) بنجاح');
    }
  }

  Widget _buildCitiesModule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'إدارة المدن (Cities Module - مجموعة cities)',
          subtitle:
              'إضافة وتعديل المدن والتحكم في حالتها (ACTIVE / ARCHIVED) لدعم التوسع المستقبلي',
          actionLabel: 'إضافة مدينة جديدة',
          onAction: () => _showCityDialog(),
        ),
        const SizedBox(height: 12),
        ..._cities.map((city) {
          final bool isActive = city.status == RecordStatus.ACTIVE;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isActive
                    ? Colors.green.withValues(alpha: 0.15)
                    : Colors.grey.withValues(alpha: 0.2),
                child: Icon(
                  Icons.location_city,
                  color: isActive ? Colors.green[700] : Colors.grey[700],
                ),
              ),
              title: Row(
                children: [
                  Text(
                    '${city.nameAr} (${city.nameEn})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusBadge(city.status),
                ],
              ),
              subtitle: Text(
                'cityId: ${city.cityId} • الدولة: ${city.country} • الإصدار: ${city.versionId}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    tooltip: 'تعديل المدينة',
                    onPressed: () => _showCityDialog(existing: city),
                  ),
                  IconButton(
                    icon: Icon(
                      isActive ? Icons.archive : Icons.restore,
                      color: isActive ? Colors.orange : Colors.green,
                    ),
                    tooltip: isActive ? 'أرشفة (ARCHIVED)' : 'تفعيل (ACTIVE)',
                    onPressed: () async {
                      final RecordStatus nextStatus = isActive
                          ? RecordStatus.ARCHIVED
                          : RecordStatus.ACTIVE;
                      await _repo.updateCityStatus(
                        city.cityId,
                        nextStatus,
                        updatedBy: _adminUid,
                      );
                      await _reloadAllData();
                      _showSnack(
                        'تم تحديث حالة مدينة ${city.nameAr} إلى ${nextStatus.toFirestore()}',
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // MODULE 2: BUS LINES (القسم 10.5 & FR-11, FR-13)
  // ===========================================================================

  Future<void> _showBusLineDialog({BusLineModel? existing}) async {
    final int nextNum = _busLines.length + 1;
    final TextEditingController lineIdCtrl = TextEditingController(
      text: existing?.lineId ?? 'line_sna$nextNum',
    );
    final TextEditingController lineCodeCtrl = TextEditingController(
      text: existing?.lineCode ?? 'SNA$nextNum',
    );
    final TextEditingController nameArCtrl =
        TextEditingController(text: existing?.nameAr ?? '');
    final TextEditingController nameEnCtrl =
        TextEditingController(text: existing?.nameEn ?? '');
    final TextEditingController colorCtrl = TextEditingController(
      text: existing?.routeColor ?? _kPresetRouteColors.first,
    );
    final TextEditingController versionCtrl = TextEditingController(
      text: existing?.versionId ?? _currentVersionId,
    );
    String selectedCityId = existing?.cityId ??
        (_cities.isNotEmpty ? _cities.first.cityId : 'sanaa');
    RecordStatus status = existing?.status ?? RecordStatus.ACTIVE;

    final BusLineModel? result = await showDialog<BusLineModel>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final Color previewColor =
                MapsService.parseHexColor(colorCtrl.text);
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text(
                  existing == null
                      ? 'إضافة خط باص جديد (bus_lines)'
                      : 'تعديل خط الباص (${existing.lineCode})',
                ),
                content: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: lineIdCtrl,
                                readOnly: existing != null,
                                decoration: const InputDecoration(
                                  labelText: 'معرف الخط (lineId)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: lineCodeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'رمز الخط (lineCode مثل SNA1)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: nameArCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم الخط بالعربية (nameAr)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: nameEnCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم الخط بالإنجليزية (nameEn)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: selectedCityId,
                                decoration: const InputDecoration(
                                  labelText: 'المدينة (cityId)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: _cities.map((c) {
                                  return DropdownMenuItem<String>(
                                    value: c.cityId,
                                    child: Text('${c.nameAr} (${c.cityId})'),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setDialogState(() => selectedCityId = val);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<RecordStatus>(
                                value: status,
                                decoration: const InputDecoration(
                                  labelText: 'الحالة (status)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: RecordStatus.ACTIVE,
                                    child: Text('نشط (ACTIVE)'),
                                  ),
                                  DropdownMenuItem(
                                    value: RecordStatus.ARCHIVED,
                                    child: Text('مؤرشف (ARCHIVED)'),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setDialogState(() => status = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'لون الخط على الخريطة (routeColor Hex):',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _kPresetRouteColors.map((hex) {
                            final Color c = MapsService.parseHexColor(hex);
                            final bool selected =
                                colorCtrl.text.toUpperCase() ==
                                    hex.toUpperCase();
                            return InkWell(
                              onTap: () {
                                setDialogState(() {
                                  colorCtrl.text = hex;
                                });
                              },
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: c,
                                child: selected
                                    ? const Icon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: previewColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: colorCtrl,
                                onChanged: (_) => setDialogState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'كود اللون (Hex مثل #1E88E5)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: versionCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'الإصدار (versionId)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final String id = lineIdCtrl.text.trim();
                      final String code = lineCodeCtrl.text.trim();
                      final String ar = nameArCtrl.text.trim();
                      if (id.isEmpty || code.isEmpty || ar.isEmpty) return;
                      final DateTime now = DateTime.now();
                      Navigator.of(ctx).pop(
                        BusLineModel(
                          lineId: id,
                          lineCode: code,
                          cityId: selectedCityId,
                          nameAr: ar,
                          nameEn: nameEnCtrl.text.trim().isEmpty
                              ? ar
                              : nameEnCtrl.text.trim(),
                          routeColor: colorCtrl.text.trim().isEmpty
                              ? '#1976D2'
                              : colorCtrl.text.trim(),
                          status: status,
                          versionId: versionCtrl.text.trim().isEmpty
                              ? _currentVersionId
                              : versionCtrl.text.trim(),
                          createdAt: existing?.createdAt ?? now,
                          updatedAt: now,
                          publishedAt: existing?.publishedAt ?? now,
                          createdBy: existing?.createdBy ?? _adminUid,
                          updatedBy: _adminUid,
                        ),
                      );
                    },
                    child: const Text('حفظ خط الباص'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      await _repo.saveBusLine(result);
      await _reloadAllData();
      _showSnack('تم حفظ خط الباص (${result.lineCode}) بنجاح');
    }
  }

  Widget _buildBusLinesModule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'إدارة خطوط الباصات (BusLines Module - مجموعة bus_lines)',
          subtitle:
              'إضافة، تعديل، أرشفة (ARCHIVED) واستعادة (ACTIVE) خطوط النقل العام مع ألوانها القياسية',
          actionLabel: 'إضافة خط باص جديد',
          onAction: () => _showBusLineDialog(),
        ),
        const SizedBox(height: 12),
        ..._busLines.map((line) {
          final Color color = MapsService.parseHexColor(line.routeColor);
          final bool isActive = line.status == RecordStatus.ACTIVE;
          final int dirCount = _routeDirections
              .where((d) => d.lineId == line.lineId)
              .length;

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: color.withValues(alpha: 0.35)),
            ),
            child: ListTile(
              leading: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  line.lineCode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      line.nameAr,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildStatusBadge(line.status),
                ],
              ),
              subtitle: Text(
                '${line.nameEn} • المدينة: ${line.cityId} • اللون: ${line.routeColor} • الاتجاهات المسجلة: $dirCount • الإصدار: ${line.versionId}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.alt_route, color: Colors.indigo),
                    tooltip: 'استعراض مسارات الذهاب والعودة لهذا الخط',
                    onPressed: () {
                      setState(() {
                        _selectedLineFilterForDirections = line.lineId;
                        _selectedModuleIndex =
                            AdminModule.routeDirections.index;
                      });
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    tooltip: 'تعديل خط الباص',
                    onPressed: () => _showBusLineDialog(existing: line),
                  ),
                  IconButton(
                    icon: Icon(
                      isActive ? Icons.archive : Icons.restore,
                      color: isActive ? Colors.orange : Colors.green,
                    ),
                    tooltip: isActive ? 'أرشفة الخط' : 'استعادة وتفعيل الخط',
                    onPressed: () async {
                      final RecordStatus nextStatus = isActive
                          ? RecordStatus.ARCHIVED
                          : RecordStatus.ACTIVE;
                      await _repo.updateBusLineStatus(
                        line.lineId,
                        nextStatus,
                        updatedBy: _adminUid,
                      );
                      await _reloadAllData();
                      _showSnack(
                        'تم تحديث حالة خط ${line.lineCode} إلى ${nextStatus.toFirestore()}',
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // MODULE 3: ROUTE DIRECTIONS (القسم 10.6 & FR-12)
  // ===========================================================================

  Future<void> _openRouteDirectionEditor({
    RouteDirectionModel? existing,
  }) async {
    final RouteDirectionModel? saved =
        await showDialog<RouteDirectionModel>(
      context: context,
      builder: (_) => RouteDirectionEditorDialog(
        existing: existing,
        busLines: _busLines,
        cities: _cities,
        landmarks: _landmarks,
        allDirections: _routeDirections,
        currentVersionId: _currentVersionId,
        adminUid: _adminUid,
      ),
    );

    if (saved != null) {
      await _repo.saveRouteDirection(saved);
      await _reloadAllData();
      _showSnack(
        'تم حفظ مسار الاتجاه (${saved.displayNameAr}) وتحديث encodedPolyline بنجاح',
      );
    }
  }

  Widget _buildRouteDirectionsModule() {
    final List<RouteDirectionModel> filtered = _routeDirections.where((d) {
      if (_selectedLineFilterForDirections != null &&
          _selectedLineFilterForDirections!.isNotEmpty) {
        return d.lineId == _selectedLineFilterForDirections;
      }
      return true;
    }).toList();

    final Map<String, BusLineModel> lineById = {
      for (final b in _busLines) b.lineId: b,
    };
    final Map<String, LandmarkModel> landmarkById = {
      for (final lm in _landmarks) lm.landmarkId: lm,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title:
              'إدارة مسارات الاتجاهات ومحرر الخريطة (RouteDirections Module - مجموعة route_directions)',
          subtitle:
              'إدارة مسارات الذهاب (GO) والعودة (BACK)، المحطات المرتبطة (landmarkIds[])، والتسعيرة، ورسم المسار (encodedPolyline)',
          actionLabel: 'إضافة مسار اتجاه جديد (GO / BACK)',
          onAction: () => _openRouteDirectionEditor(),
        ),
        const SizedBox(height: 10),
        // Filter by Bus Line
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text('كل الخطوط (${_routeDirections.length})'),
                  selected: _selectedLineFilterForDirections == null,
                  onSelected: (_) {
                    setState(() => _selectedLineFilterForDirections = null);
                  },
                ),
              ),
              ..._busLines.map((line) {
                final bool selected =
                    _selectedLineFilterForDirections == line.lineId;
                final Color c = MapsService.parseHexColor(line.routeColor);
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${line.lineCode} - ${line.nameAr}',
                      style: TextStyle(
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                    selectedColor: c,
                    selected: selected,
                    onSelected: (val) {
                      setState(() {
                        _selectedLineFilterForDirections =
                            val ? line.lineId : null;
                      });
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...filtered.map((dir) {
          final BusLineModel? line = lineById[dir.lineId];
          final Color color =
              MapsService.parseHexColor(line?.routeColor ?? '#1976D2');
          final bool isActive = dir.status == RecordStatus.ACTIVE;
          final bool isGo = dir.direction == DirectionType.GO;
          final String startName =
              landmarkById[dir.startLandmarkId]?.nameAr ?? dir.startLandmarkId;
          final String endName =
              landmarkById[dir.endLandmarkId]?.nameAr ?? dir.endLandmarkId;

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: color.withValues(alpha: 0.3)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          line?.lineCode ?? dir.lineId,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isGo
                              ? Colors.blue.withValues(alpha: 0.12)
                              : Colors.purple.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isGo ? 'ذهاب (GO)' : 'عودة (BACK)',
                          style: TextStyle(
                            color: isGo ? Colors.blue[800] : Colors.purple[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          dir.displayNameAr,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      _buildStatusBadge(dir.status),
                      IconButton(
                        icon: const Icon(Icons.map, color: Colors.blue),
                        tooltip: 'تعديل المسار والمحطات على الخريطة التفاعلية',
                        onPressed: () =>
                            _openRouteDirectionEditor(existing: dir),
                      ),
                      IconButton(
                        icon: Icon(
                          isActive ? Icons.archive : Icons.restore,
                          color: isActive ? Colors.orange : Colors.green,
                        ),
                        tooltip:
                            isActive ? 'أرشفة الاتجاه' : 'استعادة الاتجاه',
                        onPressed: () async {
                          final RecordStatus nextStatus = isActive
                              ? RecordStatus.ARCHIVED
                              : RecordStatus.ACTIVE;
                          await _repo.updateRouteDirectionStatus(
                            dir.directionId,
                            nextStatus,
                            updatedBy: _adminUid,
                          );
                          await _reloadAllData();
                          _showSnack(
                            'تم تحديث حالة ${dir.directionId} إلى ${nextStatus.toFirestore()}',
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      Text(
                        'البداية: $startName ← النهاية: $endName',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'عدد المحطات: ${dir.landmarkIds.length}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      Text(
                        'المسافة: ${dir.distanceKm.toStringAsFixed(2)} كم',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      Text(
                        'الوقت: ${dir.estimatedMinutes} دقيقة',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      Text(
                        'التسعيرة: ${dir.fare.amount} ${dir.fare.currency}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'نقاط Polyline: ${dir.decodedPolyline.length} نقطة',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // MODULE 4: LANDMARKS (القسم 10.7 & FR-15)
  // ===========================================================================

  Future<void> _openLandmarkEditor({LandmarkModel? existing}) async {
    final LandmarkModel? saved = await showDialog<LandmarkModel>(
      context: context,
      builder: (_) => LandmarkEditorDialog(
        existing: existing,
        cities: _cities,
        adminUid: _adminUid,
        nextLandmarkNumber: _landmarks.length + 1,
      ),
    );

    if (saved != null) {
      await _repo.saveLandmark(saved);
      await _reloadAllData();
      _showSnack('تم حفظ المعلم (${saved.nameAr}) بنجاح');
    }
  }

  Widget _buildLandmarksModule() {
    final List<LandmarkModel> filtered = _landmarks.where((lm) {
      if (_selectedCategoryFilterForLandmarks != null &&
          lm.category != _selectedCategoryFilterForLandmarks) {
        return false;
      }
      if (_landmarkSearchQuery.trim().isNotEmpty) {
        final String q = _landmarkSearchQuery.trim().toLowerCase();
        return lm.nameAr.toLowerCase().contains(q) ||
            lm.nameEn.toLowerCase().contains(q) ||
            lm.landmarkId.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'إدارة المعالم والمواقف المستقلة (Landmarks Module - مجموعة landmarks)',
          subtitle:
              'إضافة وتعديل المعالم وتصنيفها (EDUCATION, HOSPITAL, MALL, STATION...) وتحديد موقعها الجغرافي على الخريطة',
          actionLabel: 'إضافة معلم جديد على الخريطة',
          onAction: () => _openLandmarkEditor(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (val) => setState(() => _landmarkSearchQuery = val),
                decoration: InputDecoration(
                  hintText: 'ابحث عن معلم بالاسم العربي أو الإنجليزي أو المعرف...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text('الكل (${_landmarks.length})'),
                  selected: _selectedCategoryFilterForLandmarks == null,
                  onSelected: (_) {
                    setState(() => _selectedCategoryFilterForLandmarks = null);
                  },
                ),
              ),
              ...LandmarkCategory.values.map((cat) {
                final bool selected =
                    _selectedCategoryFilterForLandmarks == cat;
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    avatar: Icon(
                      LandmarkCategoryUiHelper.iconFor(cat),
                      size: 16,
                      color: selected ? Colors.white : Colors.blueGrey,
                    ),
                    label: Text(
                      '${LandmarkCategoryUiHelper.labelAr(cat)} (${cat.toFirestore()})',
                      style: TextStyle(
                        fontSize: 12,
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                    selectedColor: Colors.orange[800],
                    selected: selected,
                    onSelected: (val) {
                      setState(() {
                        _selectedCategoryFilterForLandmarks =
                            val ? cat : null;
                      });
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...filtered.map((lm) {
          final bool isActive = lm.status == RecordStatus.ACTIVE;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.orange.withValues(alpha: 0.14),
                child: Icon(
                  LandmarkCategoryUiHelper.iconFor(lm.category),
                  color: Colors.orange[800],
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${lm.nameAr} (${lm.nameEn})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildStatusBadge(lm.status),
                ],
              ),
              subtitle: Text(
                '${lm.landmarkId} • الفئة: ${LandmarkCategoryUiHelper.labelAr(lm.category)} (${lm.category.toFirestore()}) • الإحداثيات: (${lm.location.latitude.toStringAsFixed(5)}, ${lm.location.longitude.toStringAsFixed(5)})',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_location_alt, color: Colors.blue),
                    tooltip: 'تعديل المعلم وموقعه على الخريطة',
                    onPressed: () => _openLandmarkEditor(existing: lm),
                  ),
                  IconButton(
                    icon: Icon(
                      isActive ? Icons.archive : Icons.restore,
                      color: isActive ? Colors.orange : Colors.green,
                    ),
                    tooltip: isActive ? 'أرشفة المعلم' : 'استعادة المعلم',
                    onPressed: () async {
                      final RecordStatus nextStatus = isActive
                          ? RecordStatus.ARCHIVED
                          : RecordStatus.ACTIVE;
                      await _repo.updateLandmarkStatus(
                        lm.landmarkId,
                        nextStatus,
                        updatedBy: _adminUid,
                      );
                      await _reloadAllData();
                      _showSnack(
                        'تم تحديث حالة المعلم ${lm.nameAr} إلى ${nextStatus.toFirestore()}',
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // MODULE 5: SETTINGS & DATABASE SEEDER (القسم 10.8 & 14)
  // ===========================================================================

  Future<void> _saveSettingsChanges() async {
    final int transferMeters =
        int.tryParse(_transferThresholdCtrl.text.trim()) ?? 150;
    final int walkingMeters =
        int.tryParse(_walkingThresholdCtrl.text.trim()) ?? 500;
    final String maintenanceMsg = _maintenanceMsgCtrl.text.trim();
    final String versionId = _currentVersionIdCtrl.text.trim().isEmpty
        ? 'v1'
        : _currentVersionIdCtrl.text.trim();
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
      updatedBy: _adminUid,
    );

    await _repo.saveSettings(updated);
    await _reloadAllData();
    _showSnack('تم حفظ إعدادات النظام (settings/general) وتحديث الكاش بنجاح');
  }

  Widget _buildSettingsModule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'إعدادات النظام وأداة الزراعة (Settings Module - وثيقة settings/general)',
          subtitle:
              'ضبط نطاق المشي والتحويل، رسالة الصيانة للركاب، المدن المفعلة، ومزامنة بيانات صنعاء القياسية',
          actionLabel: 'حفظ الإعدادات',
          onAction: _saveSettingsChanges,
        ),
        const SizedBox(height: 12),
        // Database Seeder Card
        Card(
          color: const Color(0xFFFFF8E1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFFFC107)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.storage, color: Color(0xFFF57C00)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مزامنة وزراعة بيانات صنعاء القياسية (Database Seeder v1.1)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'يقوم هذا الإجراء بزراعة وتحديث المجموعات السبع في Firestore (transport_versions, settings, cities, admins, 14 landmarks, 5 bus_lines, 10 route_directions) وفق معمارية v1.1 بضغطة زر واحدة.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC107),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isSeeding ? null : _runDatabaseSeeder,
                    icon: _isSeeding
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.cloud_upload),
                    label: const Text(
                      'مزامنة وزراعة بيانات صنعاء القياسية (Run Database Seeder)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _walkingThresholdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText:
                              'حد مسافة المشي بالمتر (walkingThreshold — افتراضي 500)',
                          prefixIcon: Icon(Icons.directions_walk),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _transferThresholdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText:
                              'حد مسافة التحويل بالمتر (transferThreshold — افتراضي 150)',
                          prefixIcon: Icon(Icons.transfer_within_a_station),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _maintenanceMsgCtrl,
                  decoration: const InputDecoration(
                    labelText:
                        'رسالة الصيانة والتنبيه للركاب (maintenanceMessage — اتركها فارغة لإخفاء التنبيه)',
                    prefixIcon: Icon(Icons.campaign_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _currentVersionIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الإصدار النشط الحالي (currentVersionId)',
                    prefixIcon: Icon(Icons.verified_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'المدن المفعلة في النظام (enabledCities):',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _cities.map((c) {
                    final bool isSelected =
                        _enabledCitiesSelection.contains(c.cityId);
                    return FilterChip(
                      label: Text('${c.nameAr} (${c.cityId})'),
                      selected: isSelected,
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _enabledCitiesSelection.add(c.cityId);
                          } else if (_enabledCitiesSelection.length > 1) {
                            _enabledCitiesSelection.remove(c.cityId);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saveSettingsChanges,
                    icon: const Icon(Icons.save),
                    label: const Text(
                      'حفظ وتطبيق إعدادات النظام فوراً',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // MODULE 6: VERSIONS (القسم 10.9)
  // ===========================================================================

  Future<void> _showCreateVersionDialog() async {
    final int nextVer = _versions.length + 1;
    final TextEditingController verIdCtrl =
        TextEditingController(text: 'v$nextVer');
    final TextEditingController descCtrl = TextEditingController();
    bool publishImmediately = false;

    final bool? created = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text(
                  'إنشاء إصدار بيانات جديد (transport_versions)',
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: verIdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'معرف الإصدار (versionId مثل v2)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'وصف الإصدار (description)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'نشر هذا الإصدار فوراً (يجعل published = true ويلغي نشر السابقة)',
                        style: TextStyle(fontSize: 13),
                      ),
                      value: publishImmediately,
                      onChanged: (val) {
                        setDialogState(
                            () => publishImmediately = val ?? false);
                      },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      final String id = verIdCtrl.text.trim();
                      if (id.isEmpty) return;
                      final DateTime now = DateTime.now();
                      final TransportVersionModel newVer =
                          TransportVersionModel(
                        versionId: id,
                        description: descCtrl.text.trim().isEmpty
                            ? 'تحديث بيانات شبكة خطوط النقل ($id)'
                            : descCtrl.text.trim(),
                        published: publishImmediately,
                        publishedAt: publishImmediately ? now : null,
                        createdAt: now,
                        createdBy: _adminUid,
                      );
                      await _repo.saveTransportVersion(newVer);
                      if (publishImmediately) {
                        await _repo.publishTransportVersion(
                          id,
                          updatedBy: _adminUid,
                        );
                      }
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop(true);
                      }
                    },
                    child: const Text('إنشاء الإصدار'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (created == true) {
      await _reloadAllData();
      _showSnack('تم إنشاء الإصدار الجديد بنجاح');
    }
  }

  Widget _buildVersionsModule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'إدارة إصدارات النقل (Versions Module - مجموعة transport_versions)',
          subtitle:
              'تطبيق القيد الصارم في v1.1: إصدار واحد فقط يكون منشوراً (published == true) ومرتبطاً بـ settings/general.currentVersionId',
          actionLabel: 'إنشاء إصدار جديد',
          onAction: _showCreateVersionDialog,
        ),
        const SizedBox(height: 12),
        ..._versions.map((ver) {
          final bool isPublished = ver.published;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: isPublished ? Colors.green : Colors.grey[300]!,
                width: isPublished ? 2 : 1,
              ),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isPublished
                    ? Colors.green.withValues(alpha: 0.15)
                    : Colors.grey.withValues(alpha: 0.15),
                child: Icon(
                  isPublished ? Icons.check_circle : Icons.history,
                  color: isPublished ? Colors.green[700] : Colors.grey[700],
                ),
              ),
              title: Row(
                children: [
                  Text(
                    'الإصدار: ${ver.versionId}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isPublished
                          ? Colors.green.withValues(alpha: 0.15)
                          : Colors.grey.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isPublished ? 'منشور حالياً (PUBLISHED)' : 'غير منشور',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color:
                            isPublished ? Colors.green[800] : Colors.grey[700],
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                '${ver.description}\nبواسطة: ${ver.createdBy} • تاريخ الإنشاء: ${ver.createdAt.toIso8601String().split('T').first}',
              ),
              isThreeLine: true,
              trailing: isPublished
                  ? const Chip(
                      label: Text(
                        'الإصدار المعتمد',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        await _repo.publishTransportVersion(
                          ver.versionId,
                          updatedBy: _adminUid,
                        );
                        await _reloadAllData();
                        _showSnack(
                          'تم نشر الإصدار ${ver.versionId} وتحويل بقية الإصدارات إلى published = false',
                        );
                      },
                      icon: const Icon(Icons.publish, size: 16),
                      label: const Text('نشر الإصدار (Publish)'),
                    ),
            ),
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // MODULE 7: ADMIN PROFILE (القسم 10.3)
  // ===========================================================================

  Widget _buildProfileModule() {
    final AdminModel? admin = _currentAdmin;
    final int activeLines =
        _busLines.where((l) => l.status == RecordStatus.ACTIVE).length;
    final int activeDirs =
        _routeDirections.where((d) => d.status == RecordStatus.ACTIVE).length;
    final int activeLandmarks =
        _landmarks.where((l) => l.status == RecordStatus.ACTIVE).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildModuleHeader(
          title: 'الملف الشخصي للمشرف العام وحالة النظام (Profile Module)',
          subtitle:
              'بيانات حساب المشرف المصرح له من مجموعة admins وملخص المجموعات السبع في النظام',
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Color(0xFFFFF8E1),
                      child: Icon(
                        Icons.verified_user,
                        size: 36,
                        color: Color(0xFFF57C00),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            admin?.email ?? 'admin@mwasalati.ye',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'المعرف (uid): ${admin?.uid ?? _adminUid}',
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.indigo.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'الصلاحية: ${admin?.role.toFirestore() ?? 'SUPER_ADMIN'}',
                                  style: const TextStyle(
                                    color: Colors.indigo,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildStatusBadge(
                                  admin?.status ?? RecordStatus.ACTIVE),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 30),
                const Text(
                  'ملخص حالة المجموعات السبع (Mwasalati Architecture v1.1):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildStatBox('المدن (cities)', '${_cities.length}', Colors.teal),
                    _buildStatBox(
                      'الخطوط النشطة (bus_lines)',
                      '$activeLines / ${_busLines.length}',
                      Colors.blue,
                    ),
                    _buildStatBox(
                      'مسارات الاتجاهات (route_directions)',
                      '$activeDirs / ${_routeDirections.length}',
                      Colors.green,
                    ),
                    _buildStatBox(
                      'المعالم المستقلة (landmarks)',
                      '$activeLandmarks / ${_landmarks.length}',
                      Colors.orange,
                    ),
                    _buildStatBox(
                      'الإصدار المنشور (transport_versions)',
                      _currentVersionId,
                      Colors.purple,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text(
                          'العودة لواجهة الراكب',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[700],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          await AdminAuthService.instance.logout();
                          if (!mounted) return;
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const AdminLoginScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text(
                          'تسجيل الخروج من لوحة المشرف',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SHARED UI HELPERS
  // ===========================================================================

  Widget _buildStatBox(String label, String value, Color color) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 20,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey[800]),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(RecordStatus status) {
    final bool isActive = status == RecordStatus.ACTIVE;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive
            ? Colors.green.withValues(alpha: 0.14)
            : Colors.grey.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isActive ? 'ACTIVE' : 'ARCHIVED',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.green[800] : Colors.grey[800],
        ),
      ),
    );
  }

  Widget _buildModuleHeader({
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveModuleBody() {
    switch (AdminModule.values[_selectedModuleIndex]) {
      case AdminModule.cities:
        return _buildCitiesModule();
      case AdminModule.busLines:
        return _buildBusLinesModule();
      case AdminModule.routeDirections:
        return _buildRouteDirectionsModule();
      case AdminModule.landmarks:
        return _buildLandmarksModule();
      case AdminModule.settings:
        return _buildSettingsModule();
      case AdminModule.versions:
        return _buildVersionsModule();
      case AdminModule.profile:
        return _buildProfileModule();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isWideScreen = MediaQuery.of(context).size.width >= 800;
    const Color primaryYellow = Color(0xFFFFC107);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: Text(
            'لوحة تحكم المشرف — ${_kAdminModules[_selectedModuleIndex].titleAr}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.cloud_upload_outlined),
              tooltip: 'مزامنة وزراعة بيانات صنعاء القياسية (Run Seeder)',
              onPressed: _isSeeding ? null : _runDatabaseSeeder,
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'تحديث البيانات',
              onPressed: _reloadAllData,
            ),
            IconButton(
              icon: const Icon(Icons.map_outlined),
              tooltip: 'العودة لواجهة الراكب',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        drawer: isWideScreen
            ? null
            : Drawer(
                child: Column(
                  children: [
                    UserAccountsDrawerHeader(
                      decoration: const BoxDecoration(color: Color(0xFF263238)),
                      currentAccountPicture: const CircleAvatar(
                        backgroundColor: primaryYellow,
                        child: Icon(
                          Icons.admin_panel_settings,
                          color: Colors.black,
                          size: 32,
                        ),
                      ),
                      accountName: const Text(
                        'المشرف العام (SUPER_ADMIN)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      accountEmail: Text(
                        _currentAdmin?.email ?? 'admin@mwasalati.ye',
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _kAdminModules.length,
                        itemBuilder: (ctx, idx) {
                          final _AdminModuleMeta m = _kAdminModules[idx];
                          final bool selected = _selectedModuleIndex == idx;
                          return ListTile(
                            leading: Icon(
                              m.icon,
                              color: selected ? Colors.amber[800] : null,
                            ),
                            title: Text(
                              m.titleAr,
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            subtitle: Text(
                              m.collectionName,
                              style: const TextStyle(fontSize: 11),
                            ),
                            selected: selected,
                            onTap: () {
                              setState(() => _selectedModuleIndex = idx);
                              Navigator.of(ctx).pop();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isWideScreen)
                    NavigationRail(
                      extended: MediaQuery.of(context).size.width >= 1050,
                      selectedIndex: _selectedModuleIndex,
                      onDestinationSelected: (idx) {
                        setState(() => _selectedModuleIndex = idx);
                      },
                      backgroundColor: Colors.white,
                      selectedIconTheme:
                          IconThemeData(color: Colors.amber[900]),
                      selectedLabelTextStyle: TextStyle(
                        color: Colors.amber[900],
                        fontWeight: FontWeight.bold,
                      ),
                      destinations: _kAdminModules.map((m) {
                        return NavigationRailDestination(
                          icon: Icon(m.icon),
                          label: Text(m.titleAr),
                        );
                      }).toList(),
                    ),
                  if (isWideScreen) const VerticalDivider(width: 1),
                  Expanded(
                    child: Column(
                      children: [
                        if (!isWideScreen)
                          Container(
                            color: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: List.generate(
                                  _kAdminModules.length,
                                  (idx) {
                                    final _AdminModuleMeta m =
                                        _kAdminModules[idx];
                                    final bool selected =
                                        _selectedModuleIndex == idx;
                                    return Padding(
                                      padding: const EdgeInsets.only(left: 6),
                                      child: ChoiceChip(
                                        avatar: Icon(
                                          m.icon,
                                          size: 16,
                                          color: selected
                                              ? Colors.black
                                              : Colors.blueGrey,
                                        ),
                                        label: Text(
                                          m.titleAr,
                                          style: TextStyle(
                                            fontWeight: selected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        selectedColor: primaryYellow,
                                        selected: selected,
                                        onSelected: (_) {
                                          setState(
                                              () => _selectedModuleIndex = idx);
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: _reloadAllData,
                            child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                _buildActiveModuleBody(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
