import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_tokens.dart';
import 'modules/bus_lines_module.dart';
import 'modules/cities_module.dart';
import 'modules/landmarks_module.dart';
import 'modules/profile_module.dart';
import 'modules/route_directions_module.dart';
import 'modules/settings_module.dart';
import 'modules/versions_module.dart';
import 'state/admin_dashboard_controller.dart';
import 'widgets/admin_nav.dart';

export 'state/admin_dashboard_controller.dart' show AdminModule;

/// Responsive Super Admin Dashboard implementing all 7 modules specified in
/// Section 10 of `docs/Mwasalati_Firestore_Architecture_v1.1.md` and FR-11..FR-15.
///
/// - Wide screens (`>= 800dp`): permanent RTL `NavigationRail` (extended `>= 1050dp`).
/// - Mobile screens (`< 800dp`): `Drawer` + horizontal module chip strip.
class AdminDashboardScreen extends StatefulWidget {
  final AdminDashboardController? controller;

  const AdminDashboardScreen({super.key, this.controller});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final AdminDashboardController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AdminDashboardController();
    if (_ownsController) {
      _bootstrap();
    }
  }

  Future<void> _bootstrap() async {
    final String? error = await _controller.initialize();
    if (error != null && mounted) {
      _showSnack(error, isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? scheme.error : scheme.tertiary,
      ),
    );
  }

  Future<void> _handleSeed() async {
    final ({String message, bool isError}) res =
        await _controller.runDatabaseSeeder();
    _showSnack(res.message, isError: res.isError);
  }

  Future<void> _handleRefresh() async {
    final String? error = await _controller.reloadAllData();
    if (error != null) {
      _showSnack(error, isError: true);
    }
  }

  Widget _buildActiveModuleBody(AdminDashboardController vm) {
    return switch (vm.selectedModule) {
      AdminModule.cities => CitiesModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.busLines => BusLinesModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.routeDirections => RouteDirectionsModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.landmarks => LandmarksModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.settings => SettingsModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.versions => VersionsModule(
          controller: vm,
          onNotify: _showSnack,
        ),
      AdminModule.profile => ProfileModule(controller: vm),
    };
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWideScreen = width >= 800;

    return ChangeNotifierProvider<AdminDashboardController>.value(
      value: _controller,
      child: Consumer<AdminDashboardController>(
        builder: (
          BuildContext context,
          AdminDashboardController vm,
          Widget? _,
        ) {
          return Scaffold(
            backgroundColor: scheme.surface,
            appBar: AppBar(
              title: Text(
                'لوحة تحكم المشرف — ${vm.selectedModuleMeta.titleAr}',
              ),
              actions: <Widget>[
                IconButton(
                  icon: const Icon(Icons.cloud_upload_outlined),
                  tooltip: 'مزامنة وزراعة بيانات صنعاء القياسية (Run Seeder)',
                  onPressed: vm.isSeeding ? null : _handleSeed,
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'تحديث البيانات',
                  onPressed: _handleRefresh,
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
                : AdminNavigationDrawer(
                    selectedIndex: vm.selectedModuleIndex,
                    adminEmail:
                        vm.currentAdmin?.email ?? 'admin@mwasalati.ye',
                    onSelected: vm.selectModule,
                  ),
            body: vm.isLoading
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (isWideScreen)
                        AdminNavigationRail(
                          selectedIndex: vm.selectedModuleIndex,
                          extended: width >= 1050,
                          onSelected: vm.selectModule,
                        ),
                      if (isWideScreen) const VerticalDivider(width: 1),
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            if (!isWideScreen)
                              AdminMobileModuleStrip(
                                selectedIndex: vm.selectedModuleIndex,
                                onSelected: vm.selectModule,
                              ),
                            Expanded(
                              child: RefreshIndicator(
                                onRefresh: _handleRefresh,
                                child: ListView(
                                  padding: const EdgeInsetsDirectional.all(
                                    AppSpace.lg,
                                  ),
                                  children: <Widget>[
                                    Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 1200,
                                        ),
                                        child: _buildActiveModuleBody(vm),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
