import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/cscholar_palette.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/thesis/thesis_detail_screen.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/common/theme_toggle.dart';
import 'package:frontend/presentation/widgets/common/topbar.dart';

Thesis _thesis() => Thesis(
  id: 1,
  title: 'Library Monitoring and Borrowing Information System',
  abstract: 'A study of the library circulation workflow.',
  researchType: 'Thesis',
  status: 'published',
  programId: 1,
  academicYearId: 1,
  creatorId: 8,
  creatorName: 'sam',
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  program: Program(
    id: 1,
    code: 'BSIT',
    name: 'Bachelor of Science in Information Technology',
    createdAt: DateTime(2024),
  ),
  academicYear: AcademicYear(
    id: 1,
    label: '2022-2023',
    startYear: 2022,
    endYear: 2023,
    isActive: false,
    createdAt: DateTime(2024),
  ),
  authors: [
    Author(
      id: 1,
      firstName: 'Juan',
      lastName: 'Dela Cruz',
      createdAt: DateTime(2024),
    ),
  ],
  advisers: [
    Adviser(
      id: 1,
      firstName: 'Maria',
      lastName: 'Santos',
      createdAt: DateTime(2024),
    ),
  ],
  categories: [
    Category(id: 1, name: 'Information Systems', createdAt: DateTime(2024)),
  ],
  keywords: [
    Keyword(id: 1, term: 'library', createdAt: DateTime(2024)),
    Keyword(id: 2, term: 'automation', createdAt: DateTime(2024)),
  ],
);

Widget _host({User? user}) {
  final router = GoRouter(
    initialLocation: '/thesis/1',
    routes: [
      GoRoute(
        path: '/thesis/:id',
        builder: (_, _) => const ThesisDetailScreen(thesisId: 1),
      ),
      GoRoute(path: '/:rest(.*)', builder: (_, _) => const SizedBox()),
    ],
  );
  return ProviderScope(
    overrides: [
      thesisProvider.overrideWith((ref, id) async => _thesis()),
      recommendedThesesProvider.overrideWith(
        (ref, id) async => const <SemanticResult>[],
      ),
      if (user != null) currentUserProvider.overrideWithValue(user),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

User _staff(String role) => User(
  id: role == 'admin' ? 2 : 3,
  username: role == 'admin' ? 'admin1' : 'faculty1',
  email: '$role@csucc.edu.ph',
  passwordHash: '',
  role: role,
  isActive: true,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CScholarMotion.ambientEnabled = false;
  });
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  testWidgets(
    'mobile header uses the program code, details keep the full name',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // The eyebrow is scannable: code + year, not the full degree name.
      expect(find.text('BSIT · 2022-2023'), findsOneWidget);
      expect(
        find.text('Bachelor of Science in Information Technology · 2022-2023'),
        findsNothing,
      );
      expect(find.text('THESIS'), findsOneWidget);

      await tester.tap(find.text('Research details'));
      await tester.pump(const Duration(milliseconds: 400));

      // The full record still lives one tap away, matching the web metadata.
      expect(find.text('Program'), findsOneWidget);
      expect(
        find.text('Bachelor of Science in Information Technology'),
        findsOneWidget,
      );
      expect(find.text('Academic year'), findsOneWidget);
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Thesis'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      expect(find.text('Information Systems'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Adviser'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Keywords'), findsOneWidget);
      expect(find.text('library, automation'), findsOneWidget);
    },
  );

  testWidgets('the top cover is one solid brand green, not a gradient', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final hero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == thesisBannerTag(1),
    );
    expect(hero, findsOneWidget);

    final cover = tester.widget<Container>(
      find.descendant(of: hero, matching: find.byType(Container)).first,
    );
    final decoration = cover.decoration! as BoxDecoration;
    expect(
      decoration.gradient,
      isNull,
      reason: 'the detail cover is one colour, not per-record cover art',
    );
    expect(decoration.color, CScholarColors.primaryFill);
  });

  testWidgets('the cover stays a solid fill in dark mode, never the mint ink', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    CScholarPalette.activate(true);
    addTearDown(() => CScholarPalette.activate(false));

    await tester.pumpWidget(_host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final hero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == thesisBannerTag(1),
    );
    final cover = tester.widget<Container>(
      find.descendant(of: hero, matching: find.byType(Container)).first,
    );
    final decoration = cover.decoration! as BoxDecoration;
    expect(decoration.gradient, isNull);
    expect(
      decoration.color,
      CScholarColors.primaryFill,
      reason:
          'the cover carries white copy, so it must use the solid-fill role',
    );
    expect(
      decoration.color,
      isNot(CScholarColors.primaryGreen),
      reason:
          'dark primaryGreen is a text-safe mint; using it as a fill is the '
          'washed-out slab this test locks out',
    );
  });

  testWidgets('dark mode frosts the cover type tag instead of flashing white', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    CScholarPalette.activate(true);
    addTearDown(() => CScholarPalette.activate(false));

    await tester.pumpWidget(_host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The cover tag is the type label inside the hero banner.
    final hero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == thesisBannerTag(1),
    );
    final tagLabel = find.descendant(of: hero, matching: find.text('THESIS'));
    final tagText = tester.widget<Text>(tagLabel);
    final tag = tester.widget<Container>(
      find.ancestor(of: tagLabel, matching: find.byType(Container)).first,
    );
    final decoration = tag.decoration! as BoxDecoration;

    expect(
      decoration.color!.a,
      lessThan(1.0),
      reason: 'a solid white tag is a glare block on the dark cover',
    );
    expect(decoration.border, isNotNull);
    expect(tagText.style!.color, CScholarMaterial.shadowLight);
  });

  for (final role in ['admin', 'faculty']) {
    testWidgets('$role thesis detail keeps the staff top block', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_host(user: _staff(role)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // This route builds its own Scaffold instead of CScholarShell, so the
      // theme switch and identity pill have to be seated here explicitly.
      expect(find.byType(Topbar), findsOneWidget);
      expect(find.byType(ThemeModeButton), findsOneWidget);
      expect(
        find.text(role == 'admin' ? 'Administrator' : 'Faculty'),
        findsOneWidget,
      );
    });
  }

  testWidgets('only an admin sees who submitted the record', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(user: _staff('admin')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('SUBMITTED BY'), findsOneWidget);
    expect(find.text('sam'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the public record never shows the submitting account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('SUBMITTED BY'), findsNothing);
    expect(find.text('sam'), findsNothing);
  });
}
