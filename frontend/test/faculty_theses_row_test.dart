// The faculty list must flag a returned draft on the row itself: the submitter
// should not have to open every card to discover it came back. The note stays
// on the detail page.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/faculty/faculty_theses_screen.dart';

Widget _host(Widget screen, {double textScale = 1}) {
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (_, _) => screen),
      GoRoute(path: '/:rest(.*)', builder: (_, _) => screen),
    ],
  );
  return MaterialApp.router(
    routerConfig: router,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
  );
}

Thesis _returnedDraft() => Thesis(
  id: 20,
  title: 'TEST2',
  abstract: 'Abstract.',
  researchType: 'Capstone',
  status: 'draft',
  programId: 1,
  academicYearId: 1,
  creatorId: 1,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  reviewNotes: 'idk',
  lastReturnedAt: DateTime(2026, 11, 20, 9),
  lastDecision: 'draft',
  lastDecisionAt: DateTime(2026, 11, 20, 9),
);

Thesis _resubmittedDraft() => Thesis(
  id: 21,
  title: 'TEST3',
  abstract: 'Abstract.',
  researchType: 'Capstone',
  status: 'draft',
  programId: 1,
  academicYearId: 1,
  creatorId: 1,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  reviewNotes: 'idk',
  lastReturnedAt: DateTime(2026, 11, 20, 9),
  resubmittedAt: DateTime(2026, 11, 20, 10),
  lastDecision: 'draft',
  lastDecisionAt: DateTime(2026, 11, 20, 9),
);

Future<void> _pumpRow(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
  Thesis? thesis,
  List<RemovedSubmission> removed = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        facultyThesesProvider.overrideWith(
          (ref) async => [thesis ?? _returnedDraft()],
        ),
        removedSubmissionsProvider.overrideWith((ref) async => removed),
      ],
      child: _host(const FacultyThesesScreen(), textScale: textScale),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  testWidgets('marker sits beside DRAFT on a wide row, note hidden', (
    tester,
  ) async {
    await _pumpRow(tester, size: const Size(1440, 900));

    final marker = find.text('RETURNED FOR REVISION');
    final status = find.text('DRAFT');
    expect(marker, findsOneWidget);
    expect(status, findsOneWidget);
    expect(find.textContaining('idk'), findsNothing);

    expect(
      tester.getRect(marker).right,
      lessThanOrEqualTo(tester.getRect(status).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('marker stacks above DRAFT on a phone without overflow', (
    tester,
  ) async {
    await _pumpRow(tester, size: const Size(400, 900), textScale: 2);

    final marker = find.text('RETURNED FOR REVISION');
    final status = find.text('DRAFT');
    expect(marker, findsOneWidget);
    expect(status, findsOneWidget);
    expect(find.textContaining('idk'), findsNothing);

    expect(
      tester.getRect(marker).bottom,
      lessThanOrEqualTo(tester.getRect(status).top),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a resubmission replaces the return marker', (tester) async {
    await _pumpRow(
      tester,
      size: const Size(1440, 900),
      thesis: _resubmittedDraft(),
    );

    expect(find.text('RESUBMITTED'), findsOneWidget);
    expect(find.text('RETURNED FOR REVISION'), findsNothing);
    expect(find.text('DRAFT'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('many removals collapse to one summary and one dialog', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      size: const Size(1440, 900),
      removed: [
        RemovedSubmission(
          auditId: 1,
          title: 'First removed',
          action: 'thesis_purged',
          reason: 'Only a test.',
          actorName: 'admin1',
          removedAt: DateTime.now().subtract(const Duration(minutes: 7)),
        ),
        RemovedSubmission(
          auditId: 2,
          title: 'Second removed',
          action: 'thesis_deleted',
          actorName: 'admin1',
          removedAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      ],
    );

    expect(
      find.text('2 submissions were removed by an administrator.'),
      findsOneWidget,
    );
    // The rows stay out of the page until asked for.
    expect(find.text('First removed'), findsNothing);
    expect(find.text('Second removed'), findsNothing);

    await tester.tap(find.text('View all'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('First removed'), findsOneWidget);
    expect(find.text('Second removed'), findsOneWidget);
    expect(find.textContaining('Only a test.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a single removal stays readable inline', (tester) async {
    await _pumpRow(
      tester,
      size: const Size(1440, 900),
      removed: [
        RemovedSubmission(
          auditId: 1,
          title: 'Only removed',
          action: 'thesis_purged',
          reason: 'Duplicate record.',
          actorName: 'admin1',
          removedAt: DateTime.now().subtract(const Duration(minutes: 3)),
        ),
      ],
    );

    expect(find.text('Only removed'), findsOneWidget);
    expect(find.text('View all'), findsNothing);
    expect(find.textContaining('Duplicate record.'), findsOneWidget);
  });
}
