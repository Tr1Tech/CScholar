import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';

import 'support/fake_account_api.dart';

/// Auth stub that lets a test switch accounts without hitting the API.
class _SwitchableAuth extends AuthNotifier {
  @override
  AsyncValue<User?> build() => const AsyncValue.data(null);

  void signIn(int id) => state = AsyncValue.data(_user(id));

  void signOut() => state = const AsyncValue.data(null);
}

/// Test entry point for the real one-time import helper (it needs a [Ref]).
class _Importer extends Notifier<int> {
  @override
  int build() => 0;

  Future<void> run(int userId, FakeAccountApi api) =>
      runLegacyAccountStateImport(ref, userId, api);
}

final _importerProvider = NotifierProvider<_Importer, int>(_Importer.new);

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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('bookmarks, history and searches do not cross accounts', () async {
    final api = FakeAccountApi();
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(_SwitchableAuth.new),
        apiServiceProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    final auth = container.read(authProvider.notifier) as _SwitchableAuth;

    // Signing in flips the account scope; the API is the account's store.
    Future<void> settle() async {
      container.read(savedThesisIdsProvider);
      container.read(recommendationAnchorProvider);
      container.read(readingHistoryProvider);
      container.read(recentSearchesProvider);
      container.read(viewedThesisIdsProvider);
      await pumpEventQueue();
    }

    Future<void> signIn(int id) async {
      api.currentUser = id;
      auth.signIn(id);
      await settle();
    }

    // Account A acts on the account state.
    await signIn(1);
    container.read(savedThesisIdsProvider.notifier).toggle(46);
    container.read(readingHistoryProvider.notifier).record(59);
    // The search endpoints log the query; this test seeds that row directly.
    api.searches[1] = ['machine learning'];
    container.read(recentSearchesProvider.notifier).record('machine learning');
    await pumpEventQueue();

    // Logging out must not leave A's state in memory.
    api.currentUser = null;
    auth.signOut();
    await settle();
    expect(container.read(savedThesisIdsProvider), isEmpty);
    expect(container.read(recommendationAnchorProvider), isNull);
    expect(container.read(recentSearchesProvider), isEmpty);
    expect(container.read(readingHistoryProvider), isEmpty);
    expect(container.read(viewedThesisIdsProvider), isEmpty);

    // A brand-new account starts clean instead of inheriting A's activity.
    await signIn(2);
    expect(container.read(savedThesisIdsProvider), isEmpty);
    expect(container.read(recommendationAnchorProvider), isNull);
    expect(container.read(recentSearchesProvider), isEmpty);
    expect(container.read(readingHistoryProvider), isEmpty);
    expect(container.read(viewedThesisIdsProvider), isEmpty);

    // A's data is still A's when A signs back in — from the account, even
    // though the device cache could have been emptied.
    container.read(savedThesisIdsProvider);
    await signIn(1);
    expect(container.read(savedThesisIdsProvider), {46});
    expect(container.read(readingHistoryProvider).map((e) => e.id), [59]);
    expect(container.read(recentSearchesProvider), ['machine learning']);
    expect(container.read(viewedThesisIdsProvider), [59]);
  });

  test('each account caches under its own prefs key', () async {
    final api = FakeAccountApi(currentUser: 7);
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(_SwitchableAuth.new),
        apiServiceProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    final auth = container.read(authProvider.notifier) as _SwitchableAuth;

    auth.signIn(7);
    container.read(savedThesisIdsProvider.notifier).toggle(12);
    container.read(recentSearchesProvider.notifier).record('iot');
    await pumpEventQueue();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('saved_thesis_ids:u7'), ['12']);
    expect(prefs.getStringList('recent_search_queries:u7'), ['iot']);
    expect(prefs.getStringList('saved_thesis_ids'), isNull);
    expect(prefs.getStringList('recent_search_queries'), isNull);
  });

  test('history counts distinct studies, newest first', () async {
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
    history.record(11);
    history.record(22);
    // Re-opening a study already counted must not add a second row.
    history.record(11);
    await pumpEventQueue();

    expect(container.read(viewedThesisIdsProvider), [11, 22]);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('reading_history:u3')?.length, 2);
    expect(prefs.getStringList('reading_history'), isNull);
  });

  test('the legacy device lists are imported once, idempotently', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saved_thesis_ids:u5': ['12'],
      'reading_history:u5': ['{"id":7,"at":"2026-01-02T10:00:00.000"}'],
    });
    final api = FakeAccountApi(currentUser: 5);
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(_SwitchableAuth.new),
        apiServiceProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    await container.read(_importerProvider.notifier).run(5, api);

    expect(api.saved[5], {12});
    expect(api.history[5]?.single['thesis_id'], 7);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('account_state_imported:u5'), isNotNull);

    // A second run must not re-post: the flag makes it once per account.
    final callsBefore = api.calls.length;
    await container.read(_importerProvider.notifier).run(5, api);
    expect(api.calls.length, callsBefore);

    // With the cache gone, signing in still restores the bookmarks — from the
    // account, which is what "no longer device-only" means.
    await prefs.remove('saved_thesis_ids:u5');
    final auth = container.read(authProvider.notifier) as _SwitchableAuth;
    auth.signIn(5);
    container.read(savedThesisIdsProvider);
    await pumpEventQueue();
    expect(container.read(savedThesisIdsProvider), {12});
  });

  test('signed-out state still restores the device-scope keys', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'saved_thesis_ids': ['3'],
      'recent_search_queries': ['graph theory'],
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(savedThesisIdsProvider);
    container.read(recentSearchesProvider);
    await pumpEventQueue();

    expect(container.read(savedThesisIdsProvider), {3});
    expect(container.read(recentSearchesProvider), ['graph theory']);
  });
}
