import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/screens/student/saved_theses_screen.dart';
import 'package:frontend/presentation/widgets/mobile/mobile_widgets.dart';

import 'support/fake_account_api.dart';

class _SwitchableAuth extends AuthNotifier {
  @override
  AsyncValue<User?> build() => const AsyncValue.data(null);

  void signIn(int id) => state = AsyncValue.data(_user(id));
}

/// In-memory history store for widget tests: the production notifier restores
/// from SharedPreferences asynchronously, but the view needs a reactive list so
/// a swipe or clear can drop the row immediately.
class _FakeHistory extends ReadingHistoryNotifier {
  _FakeHistory(this.items);

  final List<HistoryItem> items;

  @override
  List<ReadingHistoryEntry> build() => [
    for (final item in items)
      ReadingHistoryEntry(id: item.thesis.id, openedAt: item.openedAt),
  ];

  @override
  void remove(int id) {
    state = [...state]..removeWhere((entry) => entry.id == id);
  }

  @override
  void clear() => state = const [];
}

User _user(int id) => User(
  id: id,
  username: 'user$id',
  email: 'user$id@example.com',
  passwordHash: '',
  role: 'student',
  isActive: true,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Thesis _thesis(int id, String title) => Thesis(
  id: id,
  title: title,
  abstract: 'Abstract.',
  researchType: 'Thesis',
  status: 'published',
  programId: 1,
  academicYearId: 1,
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
      firstName: 'Edgin May',
      lastName: 'Calalo',
      createdAt: DateTime(2024),
    ),
  ],
);

Widget _host(List<HistoryItem> history) {
  final router = GoRouter(
    initialLocation: '/saved',
    routes: [
      GoRoute(path: '/saved', builder: (_, _) => const SavedThesesScreen()),
      GoRoute(path: '/:rest(.*)', builder: (_, _) => const SavedThesesScreen()),
    ],
  );
  return ProviderScope(
    overrides: [
      savedThesesProvider.overrideWith((ref) async => const <Thesis>[]),
      readingHistoryProvider.overrideWith(() => _FakeHistory(history)),
      historyThesesProvider.overrideWith((ref) async {
        // Mirror production: the resolved list follows the stored ids, so a
        // removal drops the row instead of leaving a dead card.
        final ids = {
          for (final entry in ref.watch(readingHistoryProvider)) entry.id,
        };
        return [
          for (final item in history)
            if (ids.contains(item.thesis.id)) item,
        ];
      }),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  setUpAll(() => CScholarMotion.ambientEnabled = false);
  tearDownAll(() => CScholarMotion.ambientEnabled = true);

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('reading history store', () {
    test(
      'reopening moves a study to the front and refreshes its time',
      () async {
        final api = FakeAccountApi(currentUser: 3);
        final container = ProviderContainer(
          overrides: [
            authProvider.overrideWith(_SwitchableAuth.new),
            apiServiceProvider.overrideWithValue(api),
          ],
        );
        addTearDown(container.dispose);
        final auth = container.read(authProvider.notifier) as _SwitchableAuth;
        auth.signIn(3);

        final history = container.read(readingHistoryProvider.notifier);
        history.record(11, at: DateTime(2026, 1, 1, 8));
        history.record(22, at: DateTime(2026, 1, 2, 9));
        history.record(11, at: DateTime(2026, 1, 3, 10));
        await pumpEventQueue();

        final entries = container.read(readingHistoryProvider);
        expect(entries.map((entry) => entry.id), [11, 22]);
        expect(entries.first.openedAt, DateTime(2026, 1, 3, 10));

        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getStringList('reading_history:u3')!;
        expect(raw.length, 2);
        expect(jsonDecode(raw.first)['id'], 11);
        expect(prefs.getStringList('reading_history'), isNull);
        // The account got the writes, not just the cache.
        expect(api.history[3]?.map((row) => row['thesis_id']), [11, 22]);
      },
    );

    test('legacy id-only views become undated history', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'viewed_thesis_ids:u9': ['41', '42'],
      });
      final api = FakeAccountApi(currentUser: 9);
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(_SwitchableAuth.new),
          apiServiceProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      final auth = container.read(authProvider.notifier) as _SwitchableAuth;
      auth.signIn(9);

      container.read(readingHistoryProvider);
      await pumpEventQueue();

      // The import flag is unset, so an empty account must not erase what this
      // device already had (the one-time import runs from the auth flow).
      final entries = container.read(readingHistoryProvider);
      expect(entries.map((entry) => entry.id), [41, 42]);
      expect(entries.every((entry) => entry.openedAt == null), isTrue);
    });

    test('clearing writes an authoritative empty list', () async {
      final api = FakeAccountApi(currentUser: 4);
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(_SwitchableAuth.new),
          apiServiceProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      final auth = container.read(authProvider.notifier) as _SwitchableAuth;
      auth.signIn(4);

      final history = container.read(readingHistoryProvider.notifier);
      history.record(7, at: DateTime(2026, 1, 1));
      await pumpEventQueue();
      expect(api.history[4], isNotEmpty);

      history.clear();
      await pumpEventQueue();

      expect(container.read(readingHistoryProvider), isEmpty);
      expect(api.history[4], isEmpty, reason: 'clear must reach the account');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('reading_history:u4'), isEmpty);

      // A later restore must not resurrect the legacy tally.
      container.invalidate(readingHistoryProvider);
      container.read(readingHistoryProvider);
      await pumpEventQueue();
      expect(container.read(readingHistoryProvider), isEmpty);
    });
  });

  testWidgets('Library switches between Saved and History', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host([
        HistoryItem(
          thesis: _thesis(54, 'Vehicle detection using YOLO v5'),
          openedAt: DateTime.now(),
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Library'), findsWidgets);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Vehicle detection using YOLO v5'), findsNothing);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle detection using YOLO v5'), findsOneWidget);
    expect(find.text('Clear history'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('Library keeps one filter bar instead of two stacked tracks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(const []));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final source = tester.getRect(find.byKey(const ValueKey('library-source')));
    final type = tester.getRect(find.byKey(const ValueKey('library-type')));

    // Peers in one bar, exactly like User/ Thesis Management: the source
    // track takes the row, the study type is the compact control on its right.
    expect(type.center.dy, moreOrLessEquals(source.center.dy, epsilon: 1));
    expect(type.left, greaterThan(source.right));
    expect(type.width, moreOrLessEquals(214, epsilon: 0.5));
    // Same bar means the same height, not a control floating in a taller row.
    expect(type.height, moreOrLessEquals(source.height, epsilon: 1));

    // A closed face only shows the choice, so "All" has to name the filter.
    expect(find.text('All types'), findsOneWidget);
    expect(find.text('Thesis'), findsNothing);
  });

  testWidgets('the study-type filter narrows History as well', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host([
        HistoryItem(
          thesis: _thesis(54, 'Vehicle detection using YOLO v5'),
          openedAt: DateTime.now(),
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle detection using YOLO v5'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capstone').last);
    await tester.pumpAndSettle();

    // The one header filter applies to the history rows too, and the empty
    // panel offers the way back instead of claiming there is no history.
    expect(find.text('Vehicle detection using YOLO v5'), findsNothing);
    expect(find.text('No capstones in your history'), findsOneWidget);

    await tester.tap(find.text('Show all types'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle detection using YOLO v5'), findsOneWidget);
  });

  testWidgets('mobile history is a phone timeline, not the web card list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host([
        HistoryItem(
          thesis: _thesis(54, 'Vehicle detection using YOLO v5'),
          openedAt: DateTime.now(),
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    // The phone skin reuses the SAME thesis card as Saved/Research; only the
    // timeline grouping and the swipe affordance are history-specific.
    expect(find.byType(MobileThesisCard), findsOneWidget);
    expect(
      tester.widget<MobileThesisCard>(find.byType(MobileThesisCard)).minimal,
      isTrue,
    );
    expect(find.text('Recently opened.'), findsOneWidget);
    expect(find.text('1 study read', findRichText: true), findsOneWidget);
    expect(find.text('Swipe a study left to remove it'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Vehicle detection using YOLO v5'), findsOneWidget);
    // Minimal form: program code, not the full degree.
    expect(find.text('BSIT'), findsOneWidget);
    expect(find.text('Edgin May Calalo · 2022-2023'), findsOneWidget);
  });

  testWidgets('mobile history removes a row with a left swipe', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host([
        HistoryItem(
          thesis: _thesis(54, 'Vehicle detection using YOLO v5'),
          openedAt: DateTime.now(),
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    await tester.drag(
      find.text('Vehicle detection using YOLO v5'),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vehicle detection using YOLO v5'), findsNothing);
    expect(find.text('Removed from reading history'), findsOneWidget);
  });

  testWidgets('mobile clear history confirms in a bottom sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host([
        HistoryItem(
          thesis: _thesis(54, 'Vehicle detection using YOLO v5'),
          openedAt: DateTime.now(),
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('Start with a clean shelf?'), findsOneWidget);
    expect(find.text('Clear history'), findsOneWidget);
    expect(find.text('Keep my history'), findsOneWidget);

    await tester.tap(find.text('Keep my history'));
    await tester.pumpAndSettle();

    expect(find.text('Start with a clean shelf?'), findsNothing);
    expect(find.text('Vehicle detection using YOLO v5'), findsOneWidget);
  });
}
