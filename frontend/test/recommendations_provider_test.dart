import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/services/api_service.dart';

/// Records the recommendation requests and answers with an empty feed.
class _FakeApi extends ApiService {
  _FakeApi() : super(baseUrl: 'http://test.local');

  final List<Map<String, dynamic>> posts = [];

  @override
  Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    if (endpoint == '/api/recommendations') {
      posts.add(Map<String, dynamic>.from(body));
      return <String, dynamic>{
        'personalized': false,
        'basis': 'test',
        'items': <dynamic>[],
      };
    }
    return <String, dynamic>{};
  }
}

ProviderContainer _container(_FakeApi api) {
  final container = ProviderContainer(
    overrides: [apiServiceProvider.overrideWithValue(api)],
  );
  addTearDown(container.dispose);
  final sub = container.listen(recommendationsProvider, (_, _) {});
  addTearDown(sub.close);
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the feed asks the server without sending history', () async {
    final api = _FakeApi();
    final container = _container(api);

    await container.read(recommendationsProvider.future);
    expect(api.posts.length, 1);
    // The account owns the anchor now: the client sends no ids at all.
    expect(api.posts.first.containsKey('saved_ids'), isFalse);
    expect(api.posts.first.containsKey('viewed_ids'), isFalse);
    expect(api.posts.first['limit'], 4);
  });

  test('viewing a thesis rebuilds the feed', () async {
    final api = _FakeApi();
    final container = _container(api);

    await container.read(recommendationsProvider.future);
    expect(api.posts.length, 1);

    container.read(readingHistoryProvider.notifier).record(59);
    container
        .read(recommendationAnchorProvider.notifier)
        .setAnchor(59, 'viewed');
    await container.read(recommendationsProvider.future);

    expect(
      api.posts.length,
      2,
      reason: 'anchoring must trigger a new recommendation request',
    );
  });

  test('saving a thesis re-anchors the feed on it', () async {
    final api = _FakeApi();
    final container = _container(api);

    await container.read(recommendationsProvider.future);
    expect(api.posts.length, 1);

    // Signed out in this container: the bookmark stays device-local, but the
    // feed still re-anchors on the save the reader just made.
    container.read(savedThesisIdsProvider.notifier).toggle(46);
    await container.read(recommendationsProvider.future);

    expect(api.posts.length, 2);
    expect(container.read(recommendationAnchorProvider)?.kind, 'saved');
    expect(container.read(recommendationAnchorProvider)?.id, 46);
  });

  test('unsaving keeps the anchor', () async {
    final api = _FakeApi();
    final container = _container(api);

    final anchor = container.read(recommendationAnchorProvider.notifier);
    anchor.setAnchor(59, 'viewed');
    container.read(savedThesisIdsProvider.notifier).toggle(46);
    container.read(savedThesisIdsProvider.notifier).toggle(46); // unsave

    expect(container.read(recommendationAnchorProvider)?.kind, 'saved');
    expect(container.read(recommendationAnchorProvider)?.id, 46);
    await container.read(recommendationsProvider.future);
  });

  test('a restored anchor rebuilds the feed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reco_anchor_id': '59',
      'reco_anchor_kind': 'viewed',
    });
    final api = _FakeApi();
    final container = _container(api);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    await container.read(recommendationsProvider.future);

    expect(
      api.posts.length,
      greaterThanOrEqualTo(2),
      reason: 'the restored anchor must not reuse the empty-scope feed',
    );
  });

  test('a local action wins over a slow prefs restore', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reco_anchor_id': '43',
      'reco_anchor_kind': 'viewed',
    });
    final api = _FakeApi();
    final container = _container(api);
    final sub = container.listen(recommendationAnchorProvider, (_, _) {});
    addTearDown(sub.close);

    // Act before the restore callback can land.
    container
        .read(recommendationAnchorProvider.notifier)
        .setAnchor(59, 'viewed');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(
      container.read(recommendationAnchorProvider)?.id,
      59,
      reason: 'the disk copy must not overwrite a newer local action',
    );
  });
}
