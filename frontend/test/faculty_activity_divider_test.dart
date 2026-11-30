// The faculty dashboard's Recent Activity card is the admin card's twin, so it
// has to be divided the same way: one rim rule under the header and one between
// every pair of rows. The faculty feed used to stack rows with spacing only,
// which made it read as a different component from the admin feed.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/presentation/screens/faculty/faculty_dashboard_screen.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';

Widget _host(Widget screen) {
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (_, _) => screen),
      GoRoute(path: '/:rest(.*)', builder: (_, _) => screen),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

List<Map<String, dynamic>> _activity() => [
  {
    'id': 1,
    'title': 'A Published Study',
    'created_at': DateTime(2024).toIso8601String(),
    'status': 'published',
    'program': 'BSIT',
    'activity_type': 'New thesis added',
    'subtitle': 'Submitted by demo_faculty',
    'kind': 'submission',
  },
  {
    'id': 2,
    'title': 'Another Study',
    'created_at': DateTime(2024).toIso8601String(),
    'status': 'approved',
    'program': 'BSIT',
    'activity_type': 'Thesis approved',
    'subtitle': 'By demo_faculty',
    'kind': 'review',
  },
];

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  testWidgets('faculty activity divides its rows like the admin feed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          facultyActivityProvider.overrideWith((ref) async => _activity()),
        ],
        child: _host(const FacultyDashboardScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    // Both rows are on screen.
    expect(find.text('A Published Study'), findsOneWidget);
    expect(find.text('Another Study'), findsOneWidget);

    final card = find
        .ancestor(
          of: find.text('Recent Activity'),
          matching: find.byType(CScholarCard),
        )
        .first;
    final dividers = find.descendant(of: card, matching: find.byType(Divider));

    // One under the header, one between the two rows -- the same two rules the
    // admin feed draws for the same content.
    expect(dividers, findsNWidgets(2));
  });
}
