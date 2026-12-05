import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/providers/theme_provider.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/connectivity_service.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/firestore_service.dart';
import 'package:busui/core/services/local_favorites_service.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/features/admin/admin_dashboard_screen.dart';
import 'package:busui/features/admin/admin_login_screen.dart';
import 'package:busui/features/admin/state/admin_dashboard_controller.dart';
import 'package:busui/features/connectivity/connectivity_screen.dart';
import 'package:busui/features/favorites/favorites_screen.dart';
import 'package:busui/features/favorites/state/favorites_controller.dart';
import 'package:busui/features/more/about_me_screen.dart';
import 'package:busui/features/more/contact_us_screen.dart';
import 'package:busui/features/more/more_screen.dart';

class _OfflineConnectivityService implements ConnectivityService {
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();

  @override
  Stream<bool> get connectivityStream => _ctrl.stream;

  @override
  Future<bool> checkConnectivity() async => false;

  @override
  void startListening() {}

  @override
  void stopListening() => _ctrl.close();

  @override
  void dispose() => stopListening();
}

class _FakeAdminRepo implements ITransportRepository {
  final SanaaSeedDataset dataset;

  _FakeAdminRepo(this.dataset);

  @override
  Future<SettingsModel> getSettings({bool forceRefresh = false}) async =>
      dataset.settings;

  @override
  Future<List<CityModel>> getAllCitiesAdmin({bool forceRefresh = false}) async =>
      <CityModel>[dataset.city];

  @override
  Future<List<BusLineModel>> getAllBusLinesAdmin({
    String? cityId,
    bool forceRefresh = false,
  }) async =>
      dataset.busLines;

  @override
  Future<List<RouteDirectionModel>> getAllRouteDirectionsAdmin({
    String? cityId,
    String? lineId,
    bool forceRefresh = false,
  }) async =>
      dataset.routeDirections;

  @override
  Future<List<LandmarkModel>> getAllLandmarksAdmin({
    String? cityId,
    bool forceRefresh = false,
  }) async =>
      dataset.landmarks;

  @override
  Future<List<TransportVersionModel>> getAllTransportVersions({
    bool forceRefresh = false,
  }) async =>
      <TransportVersionModel>[dataset.version];

  @override
  Future<AdminModel?> verifySuperAdmin({String? uid, String? email}) async =>
      dataset.admin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SanaaSeedDataset dataset;
  late List<BusLine> sampleLines;

  setUpAll(() {
    dataset = DatabaseSeederService.buildSanaaDataset();
    sampleLines = dataset.composites
        .where((c) => c.primaryPolyline.isNotEmpty)
        .map(BusLine.fromComposite)
        .toList();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LocalFavoritesService.instance.clearFavorites();
  });

  Widget wrapDarkRtl({
    required ThemeProvider themeProvider,
    required Widget child,
  }) {
    return ChangeNotifierProvider<ThemeProvider>.value(
      value: themeProvider,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );
  }

  void assertNoBlackTextOnDark(WidgetTester tester, String surfaceName) {
    final Iterable<Text> texts = tester.widgetList<Text>(find.byType(Text));
    for (final Text t in texts) {
      final Color? c = t.style?.color;
      if (c != null) {
        expect(
          c == Colors.black ||
              c == Colors.black87 ||
              c == Colors.black54 ||
              c == Colors.black45,
          isFalse,
          reason:
              '$surfaceName rendered dark black ink (${c.toARGB32().toRadixString(16)}) for text "${t.data}" in dark mode',
        );
      }
    }
  }

  group('Dark Mode RTL Smoke Suite', () {
    testWidgets('FavoritesScreen renders populated expanded cards cleanly',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await LocalFavoritesService.instance.addFavorite(sampleLines.first.lineId);
      final FavoritesController controller = FavoritesController(
        favoritesService: LocalFavoritesService.instance,
        fetchAllBusLines: () async => sampleLines,
        fetchCurrentLocation: () async => null,
      );
      await controller.initialize();
      controller.toggleExpand(sampleLines.first.lineId);

      final ThemeProvider tp = ThemeProvider();
      await tp.setTheme(ThemeMode.dark);

      await tester.pumpWidget(
        wrapDarkRtl(
          themeProvider: tp,
          child: FavoritesScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      assertNoBlackTextOnDark(tester, 'FavoritesScreen');

      controller.dispose();
      tp.dispose();
    });

    testWidgets('ConnectivityScreen renders offline view in dark mode',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _OfflineConnectivityService fakeConn = _OfflineConnectivityService();
      final ThemeProvider tp = ThemeProvider();
      await tp.setTheme(ThemeMode.dark);

      await tester.pumpWidget(
        wrapDarkRtl(
          themeProvider: tp,
          child: ConnectivityScreen(connectivityService: fakeConn),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('يرجى التحقق من اتصال الإنترنت'), findsOneWidget);
      assertNoBlackTextOnDark(tester, 'ConnectivityScreen');

      fakeConn.dispose();
      tp.dispose();
    });

    testWidgets(
        'MoreScreen, SettingsScreen, AboutMeScreen, ContactUsScreen, and AdminLoginScreen render cleanly at 320px/360px Dark RTL',
        (WidgetTester tester) async {
      final ThemeProvider tp = ThemeProvider();
      await tp.setTheme(ThemeMode.dark);

      // MoreScreen on narrow 320px width
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapDarkRtl(themeProvider: tp, child: const MoreScreen()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('فاتح'), findsOneWidget);
      expect(find.text('داكن'), findsOneWidget);
      expect(find.text('تلقائي'), findsOneWidget);
      assertNoBlackTextOnDark(tester, 'MoreScreen');

      // Test switching theme via SegmentedButton
      await tester.tap(find.text('تلقائي'));
      await tester.pumpAndSettle();
      expect(tp.themeMode, equals(ThemeMode.system));

      // SettingsScreen, AboutMeScreen, ContactUsScreen, AdminLoginScreen at 360px
      await tester.binding.setSurfaceSize(const Size(360, 780));

      for (final ({String name, Widget widget}) item in <({
        String name,
        Widget widget,
      })>[
        (name: 'SettingsScreen', widget: const SettingsScreen()),
        (name: 'AboutMeScreen', widget: const AboutMeScreen()),
        (name: 'ContactUsScreen', widget: const ContactUsScreen()),
        (name: 'AdminLoginScreen', widget: const AdminLoginScreen()),
      ]) {
        await tester.pumpWidget(
          wrapDarkRtl(themeProvider: tp, child: item.widget),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${item.name} overflowed');
        assertNoBlackTextOnDark(tester, item.name);
      }

      tp.dispose();
    });

    testWidgets(
        'AdminDashboardScreen renders all 7 modules cleanly in Dark RTL at desktop & mobile sizes',
        (WidgetTester tester) async {
      final ThemeProvider tp = ThemeProvider();
      await tp.setTheme(ThemeMode.dark);

      final AdminDashboardController controller = AdminDashboardController(
        repository: _FakeAdminRepo(dataset),
      );
      await controller.initialize();

      // Desktop wide layout (>= 1050dp)
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapDarkRtl(
          themeProvider: tp,
          child: AdminDashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      for (int i = 0; i < kAdminModules.length; i++) {
        controller.selectModule(i);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Admin desktop module ${kAdminModules[i].module} overflowed',
        );
        assertNoBlackTextOnDark(
          tester,
          'AdminDesktop(${kAdminModules[i].module})',
        );
      }

      // Mobile layout (< 800dp)
      await tester.binding.setSurfaceSize(const Size(390, 844));
      controller.selectModule(0);
      await tester.pumpAndSettle();
      for (int i = 0; i < kAdminModules.length; i++) {
        controller.selectModule(i);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Admin mobile module ${kAdminModules[i].module} overflowed',
        );
        assertNoBlackTextOnDark(
          tester,
          'AdminMobile(${kAdminModules[i].module})',
        );
      }

      controller.dispose();
      tp.dispose();
    });
  });
}
