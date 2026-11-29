// The AI Recommendations rail floats below the top bar while the results
// scroll on web. The results and the rail share ONE scroll view, so the rail
// keeps its layout slot and is translated down as the page scrolls past it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/cscholar_mobile_tokens.dart';
import 'package:frontend/core/material/cscholar_palette.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/providers/sidebar_provider.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/repository/repository_screen.dart';
import 'package:frontend/presentation/widgets/common/cscholar_footer.dart';
import 'package:frontend/presentation/widgets/rec_rail.dart';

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

Thesis _thesis(int id) => Thesis(
  id: id,
  title: 'A Semantic Search Model for the CEIT Thesis Repository $id',
  abstract: 'Abstract.',
  researchType: id.isEven ? 'Thesis' : 'Capstone',
  status: 'published',
  programId: 1,
  academicYearId: 1,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

/// A recommendation title that wraps to two lines in the rail, which is what
/// makes the card taller than a laptop viewport.
Thesis _longThesis(int id) => Thesis(
  id: 100 + id,
  title:
      'A Semantic Search Model for the CEIT Thesis Repository with a Descriptive '
      'Title That Wraps to Two Lines $id',
  abstract: 'Abstract.',
  researchType: id.isEven ? 'Thesis' : 'Capstone',
  status: 'published',
  programId: 1,
  academicYearId: 1,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

Widget _host({bool tallRail = false}) {
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(
        path: '/screen',
        builder: (_, _) => RepositoryScreen(
          initialQuery: tallRail ? 'machine learning' : null,
        ),
      ),
      GoRoute(
        path: '/:rest(.*)',
        builder: (_, _) => RepositoryScreen(
          initialQuery: tallRail ? 'machine learning' : null,
        ),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(_user()),
      // Thirty cards make the page tall enough to scroll past the rail.
      thesisPageProvider.overrideWith(
        (ref, params) async => ThesisPage(
          theses: [for (var i = 1; i <= 30; i++) _thesis(i)],
          total: 30,
          page: 1,
          pages: 1,
          pageSize: 30,
        ),
      ),
      if (tallRail)
        semanticSearchProvider.overrideWith(
          (ref, query) async => [
            for (var i = 1; i <= 4; i++)
              SemanticResult(
                thesis: _longThesis(i),
                similarity: 0.9 - i * 0.05,
              ),
          ],
        ),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
    ),
  );
}

/// Host that can flip the app palette exactly like the shipped theme switch:
/// the MaterialApp theme changes too, which is what replaces the scroll
/// position (the framework re-resolves scroll physics through `Theme.of`).
class _ThemeHost extends StatefulWidget {
  const _ThemeHost();

  @override
  State<_ThemeHost> createState() => ThemeHostState();
}

class ThemeHostState extends State<_ThemeHost> {
  bool _dark = false;

  late final GoRouter _router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(
        path: '/screen',
        builder: (_, _) => CScholarPaletteRebuild(
          builder: (context) => const RepositoryScreen(),
        ),
      ),
      GoRoute(
        path: '/:rest(.*)',
        builder: (_, _) => CScholarPaletteRebuild(
          builder: (context) => const RepositoryScreen(),
        ),
      ),
    ],
  );

  void toggle() => setState(() => _dark = !_dark);

  @override
  Widget build(BuildContext context) {
    CScholarPalette.activate(_dark);
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(_user()),
        thesisPageProvider.overrideWith(
          (ref, params) async => ThesisPage(
            theses: [for (var i = 1; i <= 30; i++) _thesis(i)],
            total: 30,
            page: 1,
            pages: 1,
            pageSize: 30,
          ),
        ),
      ],
      child: CScholarPaletteScope(
        isDark: _dark,
        onToggle: (_) => toggle(),
        child: CScholarMobileThemeScope(
          isDark: _dark,
          child: RepaintBoundary(
            child: MaterialApp.router(
              theme: cscholarThemeData(isDark: false),
              darkTheme: cscholarThemeData(isDark: true),
              themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
              themeAnimationDuration: Duration.zero,
              routerConfig: _router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Router host for the navigation cases: a home route and the repository, with
/// motion left ON. Every other test here pins while the page is settled; this
/// one has to enter the page, because that is when the reported bug appeared.
GoRouter _navRouter() => GoRouter(
  initialLocation: '/student/dashboard',
  routes: [
    GoRoute(
      path: '/student/dashboard',
      builder: (_, _) => const Scaffold(body: Center(child: Text('home'))),
    ),
    GoRoute(
      path: '/repository',
      builder: (_, _) => const RepositoryScreen(),
    ),
    GoRoute(
      path: '/:rest(.*)',
      builder: (_, _) => const Scaffold(body: Center(child: Text('home'))),
    ),
  ],
);

Widget _navHost(GoRouter router) => ProviderScope(
  overrides: [
    currentUserProvider.overrideWithValue(_user()),
    thesisPageProvider.overrideWith(
      (ref, params) async => ThesisPage(
        theses: [for (var i = 1; i <= 30; i++) _thesis(i)],
        total: 30,
        page: 1,
        pages: 1,
        pageSize: 30,
      ),
    ),
  ],
  child: MaterialApp.router(routerConfig: router),
);

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  // A previous test may have persisted a collapsed sidebar; every test in this
  // file states its own fold, so start from a clean device.
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  testWidgets('AI rail pins below the top bar while results scroll', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    // First load may reveal the skeleton; wait out its minimum display so the
    // measurements below describe the loaded page, not the placeholder.
    await tester.pump(const Duration(milliseconds: 800));

    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final railFinder = find.byType(RecRail);
    expect(railFinder, findsOneWidget);

    final restingTop = tester.getRect(railFinder).top;
    expect(
      restingTop,
      greaterThan(viewportTop + 16),
      reason: 'the rail starts below its pin at rest',
    );

    // Scroll well past the header and the rail's natural position.
    await tester.dragFrom(
      tester.getRect(screen).centerLeft + const Offset(200, 0),
      const Offset(0, -1000),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final pinnedTop = tester.getRect(railFinder).top;
    expect(
      pinnedTop,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'the rail must stay pinned below the top bar while scrolling',
    );
    expect(pinnedTop, lessThan(restingTop));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the rail still floats when its card is taller than the viewport',
    (tester) async {
      // A laptop window: the four two-line recommendation rows plus the AI note
      // are taller than the viewport, which used to opt the rail out of floating
      // entirely — the card simply scrolled away with the results.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 700);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(tallRail: true));
      await tester.pump(const Duration(milliseconds: 800));

      final screen = find.byType(SingleChildScrollView).first;
      final viewport = tester.getRect(screen);
      final railFinder = find.byType(RecRail);
      expect(railFinder, findsOneWidget);

      // The cap keeps the card inside its slot instead of letting it hang below
      // the fold, so every row stays reachable while it is pinned.
      expect(
        tester.getRect(railFinder).height,
        lessThanOrEqualTo(viewport.height - 32),
        reason: 'a pinned card must fit the slot it pins into',
      );

      await tester.dragFrom(
        viewport.centerLeft + const Offset(200, 0),
        const Offset(0, -1000),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        tester.getRect(railFinder).top,
        moreOrLessEquals(viewport.top + 16, epsilon: 1),
        reason: 'a tall recommendation card must pin, not scroll away',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the rail keeps floating after the sidebar folds', (tester) async {
    // Reported: with the admin-style rail collapsed the AI card stopped
    // floating, and expanding it made it float again. The fold changes the
    // rail's width (and so its height), which is exactly the layout change a
    // one-shot measurement misses.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 800));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecRail)),
    );
    container.read(sidebarCollapsedProvider.notifier).setCollapsed(true);
    await tester.pumpAndSettle();

    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final railFinder = find.byType(RecRail);

    await tester.dragFrom(
      tester.getRect(screen).centerLeft + const Offset(200, 0),
      const Offset(0, -800),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      tester.getRect(railFinder).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'a folded sidebar must not un-pin the AI card',
    );

    // Folding back mid-scroll keeps it pinned too.
    container.read(sidebarCollapsedProvider.notifier).setCollapsed(false);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(railFinder).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'expanding the sidebar again must keep the card pinned',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the recommendation card stays a compact companion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(tallRail: true));
    await tester.pump(const Duration(milliseconds: 800));

    // Four two-line rows used to make a 660px slab taller than a laptop's
    // results pane. Three compact rows read as a floating companion, still
    // tall enough to hold the header, rows and the AI note.
    final height = tester.getRect(find.byType(RecRail)).height;
    expect(height, lessThan(490), reason: 'the rail card must stay compact');
    expect(height, greaterThan(260), reason: 'not a squeezed stub');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the card growing after results land re-measures the stop line', (
    tester,
  ) async {
    // The card is built by the parent callback, so data arriving grows the
    // rail without rebuilding its measure host: a one-shot measurement would
    // keep the short-card stop line and let the taller card slide over the
    // footer at the bottom of the page.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(tallRail: true));
    await tester.pump(const Duration(milliseconds: 800));

    // No query yet: the rail is the short placeholder card.
    await tester.enterText(find.byType(TextField).first, 'machine learning');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 300));

    final card = tester.getRect(find.byType(RecRail));
    final footer = tester.getRect(find.byType(CScholarFooter));
    expect(
      card.bottom,
      lessThanOrEqualTo(footer.top + 1),
      reason: 'the card must stop at the results row, never ride over the footer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('folding at the bottom keeps the card off the footer', (
    tester,
  ) async {
    // The fold changes the rail's width, so an uncapped card changes height —
    // and the stop line with it. Folding while parked at the bottom is the
    // case where a measurement that only runs on build() leaves the card
    // riding over the footer.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 800));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 300));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecRail)),
    );
    container.read(sidebarCollapsedProvider.notifier).setCollapsed(true);
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byType(RecRail));
    final footer = tester.getRect(find.byType(CScholarFooter));
    expect(
      card.bottom,
      lessThanOrEqualTo(footer.top + 1),
      reason: 'the card must stop at the results row after a fold',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the pinned card stays tappable at its painted position', (
    tester,
  ) async {
    // Reported live: while the rail was pinned, neither a recommendation row
    // nor the info button responded — the card was painted at the pin but the
    // tap never reached it. A child translated outside its slot must still be
    // hit-testable where it is DRAWN.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 800));

    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final railFinder = find.byType(RecRail);

    await tester.dragFrom(
      tester.getRect(screen).centerLeft + const Offset(200, 0),
      const Offset(0, -900),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final railRect = tester.getRect(railFinder);
    // The hit area is the row-wide box around the card; the card itself must
    // still fill the rail column (the placeholder state is the one that
    // shrinks to its content when the width constraint is loosened).
    expect(railRect.width, greaterThan(380));
    expect(
      railRect.top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'setup: the rail must be pinned',
    );

    final info = find.descendant(
      of: railFinder,
      matching: find.byTooltip('How the AI works'),
    );
    await tester.tapAt(tester.getCenter(info));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('CScholar uses sentence embeddings, not a chatbot.'),
      findsOneWidget,
      reason: 'a tap where the pinned card is drawn must open the explainer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the rail still pins when the page is re-entered from home', (
    tester,
  ) async {
    // Reported live: research floated at first, but home -> collapse ->
    // expand -> research and an immediate scroll left the card un-pinned.
    // The rail measured its slot while the page was still entering, so the
    // pin line carried the entrance transform. A later re-measure can repair
    // that (a card whose size changes re-measures through the size listener);
    // a revisit with cached results changes nothing, so the wrong measurement
    // survived. Motion stays ON here on purpose: the reduced-motion hosts above
    // are exactly what hid this.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    final router = _navRouter();
    await tester.pumpWidget(_navHost(router));
    await tester.pump(const Duration(milliseconds: 800));

    router.go('/repository');
    await tester.pump(const Duration(milliseconds: 800));

    // Leave, fold the sidebar, unfold it, come back.
    router.go('/student/dashboard');
    await tester.pumpAndSettle();
    final navContainer = ProviderScope.containerOf(
      tester.element(find.text('home')),
    );
    navContainer.read(sidebarCollapsedProvider.notifier).setCollapsed(true);
    await tester.pumpAndSettle();
    navContainer.read(sidebarCollapsedProvider.notifier).setCollapsed(false);
    await tester.pumpAndSettle();

    router.go('/repository');
    // Scroll on the very next frame: the page is still entering.
    await tester.pump();
    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final rect = tester.getRect(screen);
    for (var i = 0; i < 2; i++) {
      await tester.dragFrom(
        rect.centerLeft + const Offset(200, 0),
        const Offset(0, -900),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      tester.getRect(find.byType(RecRail)).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'a revisit with cached results must still pin below the top bar',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the rail stays pinned across a page change and an immediate scroll', (
    tester,
  ) async {
    // Reported: after pressing "Next page", scrolling straight away left the
    // card unpinned. The page swap replaces every card, so the results column's
    // height changes between measurements; the rail now re-derives its pin and
    // stop line on every scroll tick, so the new geometry cannot be missed.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/repository',
      routes: [
        GoRoute(
          path: '/repository',
          builder: (_, _) => const RepositoryScreen(),
        ),
        GoRoute(
          path: '/:rest(.*)',
          builder: (_, _) => const Scaffold(body: Text('home')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(_user()),
          thesisPageProvider.overrideWith((ref, params) async {
            final page = params.page ?? 1;
            // Page two is drawn from taller titles, like the real records.
            return ThesisPage(
              theses: [
                for (var i = 1; i <= 9; i++)
                  page == 1
                      ? _thesis(page * 100 + i)
                      : _longThesis(page * 100 + i),
              ],
              total: 19,
              page: page,
              pages: 2,
              pageSize: 10,
            );
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final position = tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.byType(RecRail),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next page'));
    await tester.pump(); // the tap frame; the new page is still loading
    // Let the pager's own jump to the results header start, then scroll like a
    // user reaching for the wheel: that gesture cancels the animation.
    await tester.pump(const Duration(milliseconds: 60));
    position.jumpTo(position.pixels + 900);
    await tester.pump(const Duration(milliseconds: 120));
    position.jumpTo(position.pixels + 400);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(
      tester.getRect(find.byType(RecRail)).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'a page change must not un-pin the AI card',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the rail keeps floating after a theme flip', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1000);
    addTearDown(tester.view.reset);
    addTearDown(() => CScholarPalette.activate(false));

    await tester.pumpWidget(const _ThemeHost());
    // Same budget as the first test: the skeleton must have handed over before
    // the rail is measured.
    await tester.pump(const Duration(milliseconds: 800));

    final screen = find.byType(SingleChildScrollView).first;
    final viewportTop = tester.getRect(screen).top;
    final railFinder = find.byType(RecRail);

    await tester.dragFrom(
      tester.getRect(screen).centerLeft + const Offset(200, 0),
      const Offset(0, -800),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getRect(railFinder).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'setup: the rail must be pinned before the flip',
    );

    // A theme flip swaps ThemeData, which makes the framework replace the
    // ScrollPosition under the same ScrollableState. The rail must follow the
    // new position, not keep listening to the retired one.
    tester.state<ThemeHostState>(find.byType(_ThemeHost)).toggle();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.dragFrom(
      tester.getRect(screen).centerLeft + const Offset(200, 0),
      const Offset(0, -200),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      tester.getRect(railFinder).top,
      moreOrLessEquals(viewportTop + 16, epsilon: 1),
      reason: 'the rail froze after the theme flip',
    );
    expect(tester.takeException(), isNull);
  });
}
