import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/theme/map_styles.dart';
import 'package:busui/core/widgets/map_widget.dart';
import 'package:busui/core/widgets/ui/map_type_toggle_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Position dummyPosition = Position(
    latitude: 15.3694,
    longitude: 44.1910,
    timestamp: DateTime(2026, 12, 5),
    accuracy: 0,
    altitude: 0,
    heading: 0,
    speed: 0,
    speedAccuracy: 0,
    altitudeAccuracy: 0,
    headingAccuracy: 0,
  );

  setUp(() {
    BusMapTypeController.reset();
  });

  tearDown(() {
    BusMapTypeController.reset();
  });

  test('kOfficialGoogleMapStyle is null for authentic Google Maps rendering', () {
    expect(kOfficialGoogleMapStyle, isNull);
  });

  testWidgets(
      'MapTypeToggleButton has >= 48x48 target and toggles normal <-> hybrid in light & dark themes',
      (WidgetTester tester) async {
    for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
      BusMapTypeController.reset();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Center(
                child: MapTypeToggleButton(),
              ),
            ),
          ),
        ),
      );

      final Finder buttonFinder = find.byType(IconButton);
      expect(buttonFinder, findsOneWidget);
      final Size size = tester.getSize(buttonFinder);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));

      expect(BusMapTypeController.notifier.value, equals(MapType.normal));
      expect(find.byIcon(Icons.layers_outlined), findsOneWidget);

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      expect(BusMapTypeController.notifier.value, equals(MapType.hybrid));
      expect(find.byIcon(Icons.layers_rounded), findsOneWidget);

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      expect(BusMapTypeController.notifier.value, equals(MapType.normal));
      expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
    }
  });

  testWidgets(
      'BusMapWidget configures official unstyled GoogleMap in Dark theme and reacts to MapTypeToggleButton',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Stack(
              children: [
                BusMapWidget(userLocation: dummyPosition),
                const MapTypeToggleButton(),
              ],
            ),
          ),
        ),
      ),
    );

    GoogleMap googleMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(googleMap.style, isNull);
    expect(googleMap.buildingsEnabled, isTrue);
    expect(googleMap.indoorViewEnabled, isTrue);
    expect(googleMap.mapType, equals(MapType.normal));

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    googleMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(googleMap.style, isNull);
    expect(googleMap.mapType, equals(MapType.hybrid));
  });
}
