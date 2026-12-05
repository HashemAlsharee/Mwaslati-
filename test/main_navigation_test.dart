import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/widgets/main_navigation.dart';

class _StatefulTestTab extends StatefulWidget {
  final int tabIndex;

  const _StatefulTestTab({required this.tabIndex});

  @override
  State<_StatefulTestTab> createState() => _StatefulTestTabState();
}

class _StatefulTestTabState extends State<_StatefulTestTab> {
  int _counter = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Tab ${widget.tabIndex}'),
        Text('Count ${widget.tabIndex}: $_counter'),
        ElevatedButton(
          onPressed: () => setState(() => _counter++),
          child: Text('Inc ${widget.tabIndex}'),
        ),
        ElevatedButton(
          onPressed: () => MainNavigation.maybeSwitchTab(context, 2),
          child: Text('JumpTo2From${widget.tabIndex}'),
        ),
      ],
    );
  }
}

void main() {
  Widget buildTestHost() {
    return MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('ar'),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: MainNavigation(
          screens: <Widget>[
            _StatefulTestTab(tabIndex: 0),
            _StatefulTestTab(tabIndex: 1),
            _StatefulTestTab(tabIndex: 2),
            _StatefulTestTab(tabIndex: 3),
          ],
        ),
      ),
    );
  }

  group('MainNavigation Lazy IndexedStack Tests', () {
    testWidgets(
      'Renders 4 Arabic NavigationDestinations, builds tabs lazily, and preserves state across switches',
      (WidgetTester tester) async {
        await tester.pumpWidget(buildTestHost());

        // M3 NavigationBar destinations
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('ابدأ'), findsOneWidget);
        expect(find.text('خطط'), findsOneWidget);
        expect(find.text('المفضل'), findsOneWidget);
        expect(find.text('المزيد'), findsOneWidget);

        // Lazy initialization: only tab 0 built at start
        expect(find.text('Tab 0'), findsOneWidget);
        expect(find.text('Tab 1'), findsNothing);
        expect(find.text('Tab 2'), findsNothing);
        expect(find.text('Tab 3'), findsNothing);

        // Mutate state in tab 0
        await tester.tap(find.text('Inc 0'));
        await tester.pump();
        expect(find.text('Count 0: 1'), findsOneWidget);

        // Switch to tab 1 ('خطط')
        await tester.tap(find.text('خطط'));
        await tester.pumpAndSettle();
        expect(find.text('Tab 1'), findsOneWidget);

        // Switch back to tab 0 ('ابدأ') and verify state survived
        await tester.tap(find.text('ابدأ'));
        await tester.pumpAndSettle();
        expect(find.text('Count 0: 1'), findsOneWidget);
      },
    );

    testWidgets('MainNavigation.maybeSwitchTab switches active tab via scope',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildTestHost());

      await tester.tap(find.text('JumpTo2From0'));
      await tester.pumpAndSettle();

      expect(find.text('Tab 2'), findsOneWidget);
    });
  });
}
