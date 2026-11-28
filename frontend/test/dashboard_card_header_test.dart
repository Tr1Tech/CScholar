// Card headers put the title on the leading edge and the controls packed on
// the trailing edge, separated by their designed gap only.
//
// "Recommended for You" used to hold a Flexible info button next to a Flexible
// "View All" pill. Two loose flex children split the row between them, and
// `spaceBetween` then spread the share the pill did not use BETWEEN the two
// controls — a ~70px dead gap at 1100px wide, wider on bigger screens. The
// title now takes the slack and both controls stay intrinsic.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/student/student_dashboard_screen.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';

User _user() => User(
  id: 1,
  username: 'radj.delarmente',
  email: 'radj@example.com',
  passwordHash: '',
  role: 'student',
  isActive: true,
  createdAt: DateTime(2024, 1, 1),
  updatedAt: DateTime(2024, 1, 1),
);

Widget _host() {
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(
        path: '/screen',
        builder: (_, _) => const StudentDashboardScreen(),
      ),
      // Any `context.go(...)` target still resolves to something.
      GoRoute(
        path: '/:rest(.*)',
        builder: (_, _) => const StudentDashboardScreen(),
      ),
    ],
  );
  return ProviderScope(
    overrides: [currentUserProvider.overrideWithValue(_user())],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
    ),
  );
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  // Two very different card widths: the recommendation card is half the page
  // in the wide two-column layout, and full width once the layout stacks.
  for (final width in const [1440.0, 1100.0]) {
    testWidgets(
      'recommendation header packs its controls at ${width.toInt()}px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1000);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_host());
        await tester.pump(const Duration(milliseconds: 400));

        final title = find.text('Recommended for You');
        expect(title, findsOneWidget);
        final card = find
            .ancestor(of: title, matching: find.byType(CScholarCard))
            .first;
        final info = find.descendant(
          of: card,
          matching: find.byTooltip('How the AI works'),
        );
        final viewAll = find.descendant(
          of: card,
          matching: find.widgetWithText(NeumorphButton, 'View All'),
        );
        expect(info, findsOneWidget);
        expect(viewAll, findsOneWidget);

        final row = tester.getRect(
          find.ancestor(of: title, matching: find.byType(Row)).first,
        );
        final infoRect = tester.getRect(info);
        final ctaRect = tester.getRect(viewAll);

        expect(
          ctaRect.left - infoRect.right,
          8,
          reason:
              'the info button and "View All" keep their 8px gap; the row must '
              'not spread unused flex space between them',
        );
        expect(
          ctaRect.right,
          moreOrLessEquals(row.right, epsilon: 1),
          reason: 'the action ends on the header trailing edge',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('recent-studies header keeps its action on the trailing edge', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 400));

    final title = find.text('Recent Studies');
    expect(title, findsOneWidget);
    final card = find
        .ancestor(of: title, matching: find.byType(CScholarCard))
        .first;
    final row = tester.getRect(
      find.ancestor(of: title, matching: find.byType(Row)).first,
    );
    final cta = find.descendant(
      of: card,
      matching: find.widgetWithText(NeumorphButton, 'View All'),
    );

    expect(
      tester.getRect(cta).right,
      moreOrLessEquals(row.right, epsilon: 1),
      reason: 'both student cards end their action on the header trailing edge',
    );
    expect(tester.takeException(), isNull);
  });
}
