// Phase 6 thesis form: one centered dialog for authors, advisers, and
// categories.
//
// These lock the contract the design agreed on: the directory lives only in
// the dialog, the form shows a few removable chips, the adviser is required
// and single-select for admin, and a faculty record shows the signed-in
// faculty member read-only.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/admin/admin_add_edit_thesis_screen.dart';
import 'package:frontend/presentation/screens/faculty/faculty_thesis_form_screen.dart';
import 'package:frontend/presentation/widgets/common/selection_dialog.dart';

const _authors = [
  SelectionOption(
    id: 1,
    label: 'Ana Cruz',
    subtitle: 'BSIT · 2 studies',
    groups: ['BSIT'],
  ),
  SelectionOption(
    id: 2,
    label: 'Ben Reyes',
    subtitle: 'BSIT · 1 study',
    groups: ['BSIT'],
  ),
  SelectionOption(
    id: 3,
    label: 'Maria Santos',
    subtitle: 'BSCS · 3 studies',
    groups: ['BSCS'],
  ),
];

Widget _openButton(void Function(BuildContext) onPressed) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => onPressed(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  testWidgets('multi-select filters by program and search, then applies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Set<int>? result;
    await tester.pumpWidget(
      _openButton((context) async {
        result = await showSelectionDialog(
          context,
          title: 'Select authors',
          searchHint: 'Search authors',
          options: _authors,
          selected: {1},
          applyNoun: 'author',
          emptyTitle: 'No author matches',
        );
      }),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Select authors'), findsOneWidget);
    expect(find.text('1 selected'), findsWidgets);
    expect(find.text('Add 1 author'), findsOneWidget);
    // The program filter row only exists when options carry groups.
    expect(find.text('BSIT (2)'), findsOneWidget);

    await tester.tap(find.text('BSCS (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('Ana Cruz'), findsNothing);

    await tester.tap(find.text('All (3)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'maria');
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('Ana Cruz'), findsNothing);

    await tester.tap(find.text('Maria Santos'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsWidgets);
    expect(find.text('Add 2 authors'), findsOneWidget);

    await tester.tap(find.text('Add 2 authors'));
    await tester.pumpAndSettle();
    expect(result, {1, 3});
  });

  testWidgets('an empty search shows the shared empty state', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _openButton((context) {
        showSelectionDialog(
          context,
          title: 'Select authors',
          searchHint: 'Search authors',
          options: _authors,
          applyNoun: 'author',
          emptyTitle: 'No author matches',
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No author matches'), findsOneWidget);
  });

  testWidgets('single select stays empty until a row is chosen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Set<int>? result;
    await tester.pumpWidget(
      _openButton((context) async {
        result = await showSelectionDialog(
          context,
          title: 'Select adviser',
          searchHint: 'Search advisers',
          options: const [
            SelectionOption(id: 7, label: 'Joseph Vistal'),
            SelectionOption(id: 8, label: 'Rhea Lim'),
          ],
          multiSelect: false,
          applyNoun: 'adviser',
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Apply is disabled with nothing chosen: the tap must not close the
    // dialog or return an empty selection.
    await tester.tap(find.text('Use adviser'));
    await tester.pumpAndSettle();
    expect(find.text('Select adviser'), findsOneWidget);
    expect(result, isNull);

    await tester.tap(find.text('Rhea Lim'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsWidgets);
    await tester.tap(find.text('Use adviser'));
    await tester.pumpAndSettle();
    expect(result, {8});
  });

  testWidgets('the form field caps chips and offers +N more', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SelectionField(
            values: const [
              'Ana Cruz',
              'Ben Reyes',
              'Cy Tan',
              'Di Lim',
              'Eve Uy',
            ],
            emptyLabel: 'Search or select authors',
            icon: Icons.people_outline,
            onTap: () {},
            onRemove: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Ana Cruz'), findsOneWidget);
    expect(find.text('Cy Tan'), findsOneWidget);
    expect(find.text('Di Lim'), findsNothing);
    expect(find.text('+2 more'), findsOneWidget);
  });

  group('admin form', () {
    Widget host(Widget screen) {
      final router = GoRouter(
        initialLocation: '/screen',
        routes: [
          GoRoute(path: '/screen', builder: (_, _) => screen),
          GoRoute(path: '/:rest(.*)', builder: (_, _) => screen),
        ],
      );
      return MaterialApp.router(routerConfig: router);
    }

    Widget scoped(Widget screen) => ProviderScope(
      overrides: [
        programsProvider.overrideWith(
          (ref) async => [
            Program(
              id: 1,
              code: 'BSIT',
              name: 'Information Technology',
              createdAt: DateTime(2024),
            ),
          ],
        ),
        academicYearsProvider.overrideWith(
          (ref) async => [
            AcademicYear(
              id: 1,
              label: '2024-2025',
              startYear: 2024,
              endYear: 2025,
              isActive: true,
              createdAt: DateTime(2024),
            ),
          ],
        ),
        researchTypesProvider.overrideWith(
          (ref) async => ['Thesis', 'Capstone'],
        ),
        authorsProvider.overrideWith(
          (ref) async => [
            Author(
              id: 1,
              firstName: 'Ana',
              lastName: 'Cruz',
              createdAt: DateTime(2024),
              programs: const ['BSIT'],
              thesisCount: 2,
            ),
          ],
        ),
        categoriesProvider.overrideWith(
          (ref) async => [
            Category(
              id: 1,
              name: 'Information Systems',
              createdAt: DateTime(2024),
              thesisCount: 4,
            ),
          ],
        ),
        advisersProvider.overrideWith(
          (ref) async => [
            Adviser(
              id: 5,
              firstName: 'Maria',
              lastName: 'Santos',
              thesisCount: 6,
              createdAt: DateTime(2024),
            ),
            Adviser(
              id: 6,
              firstName: 'Rhea',
              lastName: 'Lim',
              thesisCount: 1,
              createdAt: DateTime(2024),
            ),
          ],
        ),
      ],
      child: host(screen),
    );

    testWidgets('adviser is required and chosen from the shared dialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(scoped(const AdminAddEditThesisScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('ADVISER'), findsOneWidget);
      expect(find.text('Select adviser'), findsOneWidget);

      await tester.ensureVisible(find.byType(AdviserField));
      await tester.tap(find.byType(AdviserField));
      await tester.pumpAndSettle();

      // One centered dialog: search, rows, count, one apply action.
      expect(find.text('Search advisers'), findsOneWidget);
      expect(find.text('Use adviser'), findsOneWidget);

      await tester.tap(find.text('Maria Santos'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsWidgets);
      await tester.tap(find.text('Use adviser'));
      await tester.pumpAndSettle();

      expect(find.text('Select adviser'), findsNothing);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Advises 6 studies'), findsOneWidget);
    });

    testWidgets('an edit record prefills program, year, and research type', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final program = Program(
        id: 1,
        code: 'BSIT',
        name: 'Information Technology',
        createdAt: DateTime(2024),
      );
      final year = AcademicYear(
        id: 1,
        label: '2024-2025',
        startYear: 2024,
        endYear: 2025,
        isActive: true,
        createdAt: DateTime(2024),
      );
      final thesis = Thesis(
        id: 1,
        title: 'A Loaded Study',
        abstract: 'Abstract.',
        researchType: 'Thesis',
        status: 'draft',
        programId: 1,
        academicYearId: 1,
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        program: program,
        academicYear: year,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            thesisDetailProvider.overrideWith((ref, id) async => thesis),
            programsProvider.overrideWith((ref) async => [program]),
            academicYearsProvider.overrideWith((ref) async => [year]),
            researchTypesProvider.overrideWith(
              (ref) async => ['Thesis', 'Capstone'],
            ),
            authorsProvider.overrideWith((ref) async => const <Author>[]),
            categoriesProvider.overrideWith((ref) async => const <Category>[]),
            advisersProvider.overrideWith((ref) async => const <Adviser>[]),
          ],
          child: host(const AdminAddEditThesisScreen(thesisId: 1)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // The selects are created before the record arrives; they must adopt
      // the loaded values instead of keeping the placeholder.
      expect(find.text('Information Technology (BSIT)'), findsWidgets);
      expect(find.text('2024-2025'), findsWidgets);
      expect(find.text('Thesis'), findsWidgets);
      expect(find.text('Select program'), findsNothing);
      expect(find.text('Select academic year'), findsNothing);
      expect(find.text('Select research type'), findsNothing);
    });
  });

  group('faculty form', () {
    Widget host(Widget screen) {
      final router = GoRouter(
        initialLocation: '/screen',
        routes: [
          GoRoute(path: '/screen', builder: (_, _) => screen),
          GoRoute(path: '/:rest(.*)', builder: (_, _) => screen),
        ],
      );
      return MaterialApp.router(routerConfig: router);
    }

    testWidgets('the adviser is the signed-in faculty member, read-only', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(
              User(
                id: 9,
                username: 'jvistal',
                email: 'jvistal@csucc.edu.ph',
                passwordHash: '',
                role: 'faculty',
                isActive: true,
                createdAt: DateTime(2024),
                updatedAt: DateTime(2024),
                adviserId: 3,
                adviserName: 'Joseph Vistal',
              ),
            ),
            authorsProvider.overrideWith((ref) async => const <Author>[]),
            categoriesProvider.overrideWith((ref) async => const <Category>[]),
          ],
          child: host(const FacultyThesisFormScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('ADVISER'), findsOneWidget);
      expect(find.text('Joseph Vistal'), findsOneWidget);
      expect(find.text('You are the adviser on this record'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      // No chevron and no dialog: the field cannot be changed here.
      await tester.ensureVisible(find.text('Joseph Vistal'));
      await tester.tap(find.text('Joseph Vistal'));
      await tester.pumpAndSettle();
      expect(find.text('Search advisers'), findsNothing);
      expect(find.text('Use adviser'), findsNothing);
    });
  });
}
