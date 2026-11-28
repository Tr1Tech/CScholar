// The desktop rails (admin, faculty, student) fold to an 84px icon strip and
// remember that choice per device. These lock in the behaviour the shells
// depend on: one width animation, labels leaving the tree, tooltips standing in
// for them, a persisted preference, and keyboard / reduced-motion parity.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/sidebar_provider.dart';
import 'package:frontend/presentation/widgets/common/clay_nav_list.dart';
import 'package:frontend/presentation/widgets/common/collapsible_sidebar.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/clay_surface.dart';

Widget _host({bool disableAnimations = false, VoidCallback? onLogout}) {
  return ProviderScope(
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(1200, 800),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CollapsibleSidebar(
                rail: 'test-rail',
                selectedIndex: 0,
                onLogout: onLogout ?? () {},
                links: [
                  ClayNavLink(
                    label: 'Dashboard',
                    icon: Icons.dashboard_outlined,
                    selectedIcon: Icons.dashboard,
                    onTap: () {},
                  ),
                  ClayNavLink(
                    label: 'Analytics',
                    icon: Icons.analytics_outlined,
                    selectedIcon: Icons.analytics,
                    onTap: () {},
                  ),
                ],
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The clay card is the rail: its width is the 248/84 surface, without the
/// 16px gutter the sidebar keeps around it.
double _railWidth(WidgetTester tester) =>
    tester.getSize(find.byType(ClaySurface)).width;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the rail folds to icon-only and back', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(_railWidth(tester), CollapsibleSidebar.expandedWidth);
    expect(find.text('Dashboard'), findsOneWidget);
    // One-line brand: no caption under the wordmark, so the header stays thin.
    expect(find.text('SEARCH • DISCOVER • BUILD'), findsNothing);
    expect(find.byIcon(Icons.keyboard_double_arrow_left), findsOneWidget);
    // A labelled row needs no tooltip; it would only repeat the text.
    expect(find.byTooltip('Dashboard'), findsNothing);
    expect(find.byTooltip('Collapse sidebar'), findsOneWidget);

    // The control lives in the brand row, above the nav — not in the footer.
    expect(
      tester.getCenter(find.byKey(const ValueKey('sidebar-collapse'))).dy,
      lessThan(tester.getCenter(find.byType(ClayNavList)).dy),
      reason: 'the fold control must sit beside the brand name',
    );

    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();

    expect(_railWidth(tester), CollapsibleSidebar.collapsedWidth);
    expect(find.text('Dashboard'), findsNothing);
    // Icon-only rows name themselves on hover.
    expect(find.byTooltip('Dashboard'), findsOneWidget);
    expect(find.byTooltip('Analytics'), findsOneWidget);
    expect(find.byTooltip('Expand sidebar'), findsOneWidget);
    expect(find.byTooltip('Log Out'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_double_arrow_right), findsOneWidget);

    await tester.tap(find.byTooltip('Expand sidebar'));
    await tester.pumpAndSettle();

    expect(_railWidth(tester), CollapsibleSidebar.expandedWidth);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
  });

  testWidgets('the fold choice is remembered on the device', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getBool(SidebarCollapsedNotifier.prefsKey),
      isTrue,
      reason: 'collapsing must survive the next page mount',
    );

    // Every route owns its own shell, so the rail is disposed and rebuilt on
    // navigation. A fresh tree must come back folded.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(_railWidth(tester), CollapsibleSidebar.collapsedWidth);
    expect(find.text('Dashboard'), findsNothing);
  });

  testWidgets('reduced motion snaps the rail instead of gliding', (
    tester,
  ) async {
    await tester.pumpWidget(_host(disableAnimations: true));
    await tester.pump();
    expect(_railWidth(tester), CollapsibleSidebar.expandedWidth);

    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pump();

    // No 250ms frame budget: the first frame after the tap is already 84px.
    expect(_railWidth(tester), CollapsibleSidebar.collapsedWidth);
    expect(
      motionDuration(
        tester.element(find.byType(CollapsibleSidebar)),
        CScholarDurations.normal,
      ),
      Duration.zero,
    );
  });

  testWidgets('Enter on the focused fold control collapses the rail', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    final focus = tester.widget<Focus>(
      find
          .descendant(
            of: find.byKey(const ValueKey('sidebar-collapse')),
            matching: find.byType(Focus),
          )
          .first,
    );
    focus.focusNode!.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(_railWidth(tester), CollapsibleSidebar.collapsedWidth);
  });

  testWidgets('the fold control signs out through the shell callback', (
    tester,
  ) async {
    var loggedOut = false;
    await tester.pumpWidget(_host(onLogout: () => loggedOut = true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log Out'));
    await tester.pump();

    expect(loggedOut, isTrue);
  });

  testWidgets('a folded rail still exposes each destination to semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();

    // The visible label is gone from the tree, so the pressable surface's
    // semantic label is the only accessible name left — it must be there.
    expect(find.bySemanticsLabel('Dashboard'), findsOneWidget);
    expect(find.bySemanticsLabel('Analytics'), findsOneWidget);

    semantics.dispose();
  });
}
