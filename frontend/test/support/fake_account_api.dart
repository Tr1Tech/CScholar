// In-memory stand-in for the account endpoints, so provider tests exercise the
// real notifier flow (cache first, then server, then write-through) without a
// network. It mirrors the server contract in `backend/app/routes/me.py`.
import 'package:frontend/services/api_service.dart';

class FakeAccountApi extends ApiService {
  FakeAccountApi({this.currentUser}) : super(baseUrl: 'http://test.local');

  /// The account the fake answers for. Tests set this next to signing in.
  int? currentUser;

  final Map<int, Set<int>> saved = {};
  final Map<int, List<Map<String, dynamic>>> history = {};
  final Map<int, List<String>> searches = {};

  /// Every request, in order — handy for asserting write-through.
  final List<String> calls = [];

  int get _user => currentUser ?? 0;

  @override
  Future<dynamic> get(String endpoint) async {
    calls.add('GET $endpoint');
    final uri = Uri.parse(endpoint);
    final path = uri.path;
    if (path == '/api/me/saved-theses') {
      return _savedPayload();
    }
    if (path == '/api/me/history') {
      return _historyPayload();
    }
    if (path == '/api/me/recent-searches') {
      return _searchPayload();
    }
    if (path == '/api/recommendations' || path.startsWith('/api/theses')) {
      return <String, dynamic>{};
    }
    return <String, dynamic>{};
  }

  @override
  Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    calls.add('POST $endpoint');
    final uri = Uri.parse(endpoint);
    final path = uri.path;
    final segments = uri.pathSegments;

    if (path == '/api/recommendations') {
      return <String, dynamic>{
        'personalized':
            (saved[_user]?.isNotEmpty ?? false) ||
            (history[_user]?.isNotEmpty ?? false),
        'basis': 'test',
        'items': <dynamic>[],
      };
    }
    if (path == '/api/me/state/import') {
      final ids = (body['saved_ids'] as List<dynamic>? ?? const []).map(
        (e) => (e as num).toInt(),
      );
      saved.putIfAbsent(_user, () => <int>{}).addAll(ids);
      for (final raw in body['history'] as List<dynamic>? ?? const []) {
        if (raw is! Map) continue;
        final id = (raw['thesis_id'] as num?)?.toInt();
        if (id == null || id <= 0) continue;
        _recordView(id, at: raw['opened_at'] as String?);
      }
      return <String, dynamic>{
        'saved_ids': saved[_user]?.toList() ?? <int>[],
        'history': history[_user] ?? <Map<String, dynamic>>[],
      };
    }
    if (segments.length == 4 &&
        segments[1] == 'me' &&
        segments[2] == 'saved-theses') {
      // Newest first, like the server's ORDER BY saved_at DESC.
      final id = int.parse(segments[3]);
      final rest = {...?saved[_user]}..remove(id);
      saved[_user] = {id, ...rest};
      return _savedPayload();
    }
    if (segments.length == 4 &&
        segments[1] == 'me' &&
        segments[2] == 'history') {
      _recordView(int.parse(segments[3]));
      return <String, dynamic>{
        'item': history[_user]!.first,
        'count': history[_user]!.length,
      };
    }
    return <String, dynamic>{};
  }

  @override
  Future<void> delete(String endpoint) async {
    calls.add('DELETE $endpoint');
    final uri = Uri.parse(endpoint);
    final path = uri.path;
    final segments = uri.pathSegments;

    if (path == '/api/me/saved-theses') {
      saved[_user]?.clear();
      return;
    }
    if (segments.length == 4 &&
        segments[1] == 'me' &&
        segments[2] == 'saved-theses') {
      saved[_user]?.remove(int.parse(segments[3]));
      return;
    }
    if (path == '/api/me/history') {
      history[_user]?.clear();
      return;
    }
    if (segments.length == 4 &&
        segments[1] == 'me' &&
        segments[2] == 'history') {
      history[_user]?.removeWhere(
        (row) => row['thesis_id'] == int.parse(segments[3]),
      );
      return;
    }
    if (path == '/api/me/recent-searches') {
      final query = uri.queryParameters['query'];
      if (query == null) {
        searches[_user]?.clear();
      } else {
        searches[_user]?.removeWhere(
          (q) => q.toLowerCase() == query.toLowerCase(),
        );
      }
      return;
    }
  }

  Map<String, dynamic> _savedPayload() => {
    'ids': saved[_user]?.toList() ?? <int>[],
    'count': saved[_user]?.length ?? 0,
  };

  Map<String, dynamic> _historyPayload() => {
    'items': history[_user] ?? <Map<String, dynamic>>[],
    'count': history[_user]?.length ?? 0,
  };

  Map<String, dynamic> _searchPayload() => {
    'queries': searches[_user] ?? <String>[],
    'count': searches[_user]?.length ?? 0,
  };

  void _recordView(int id, {String? at}) {
    final rows = history.putIfAbsent(_user, () => []);
    rows.removeWhere((row) => row['thesis_id'] == id);
    rows.insert(0, {
      'thesis_id': id,
      'view_count': 1,
      'first_viewed_at': at ?? DateTime.now().toUtc().toIso8601String(),
      'last_viewed_at': at ?? DateTime.now().toUtc().toIso8601String(),
    });
  }
}
