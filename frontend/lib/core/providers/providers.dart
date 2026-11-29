// Riverpod 3.x state management (modern Notifier API — no code generation)

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// All data shown in the UI comes from the backend API — there is no local
// sample/seed data anywhere in the app.

// ─── API Service provider (production HTTP client) ───────────────────────────
final apiServiceProvider = Provider<ApiService>((ref) {
  final api = ApiService();
  // A 401 from any authenticated call ends the session centrally: the token is
  // dropped and the router redirects to sign-in. Screens then show a normal
  // "session expired" message instead of ApiException(401) (TRU-4).
  api.onUnauthorized = () {
    ref.read(authProvider.notifier).sessionExpired();
  };
  return api;
});

// ─── Auth API provider ────────────────────────────────────────────────────────
final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.read(apiServiceProvider)),
);

// Auth state using Notifier (Riverpod 3.x — simple and clean)
final authProvider = NotifierProvider<AuthNotifier, AsyncValue<User?>>(
  () => AuthNotifier(),
);

class AuthNotifier extends Notifier<AsyncValue<User?>> {
  AuthApi get _authApi => ref.read(authApiProvider);

  @override
  AsyncValue<User?> build() => const AsyncValue.data(null);

  User? get user => state.value;
  bool get isAuthenticated => state.value != null;
  bool get isStudent => state.value?.role == 'student';
  bool get isFaculty => state.value?.role == 'faculty';
  bool get isAdmin => state.value?.role == 'admin';

  Future<bool> login(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      // Call real API
      final token = await _authApi.login(email, password);
      // Store token
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      ref.read(apiServiceProvider).setToken(token);
      // Get user profile
      final userData = await _authApi.me();
      final user = User(
        id: userData['id'] as int,
        username: userData['username'] as String,
        email: userData['email'] as String,
        passwordHash: '',
        role: userData['role'] as String,
        isActive: userData['is_active'] as bool? ?? true,
        createdAt:
            DateTime.tryParse(userData['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.now(),
      );
      // Merge this device's pre-account bookmarks/history before the account
      // scope flips, so the first server read already sees them.
      await runLegacyAccountStateImport(
        ref,
        user.id,
        ref.read(apiServiceProvider),
      );
      state = AsyncValue.data(user);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Changes this account's password and adopts the replacement token.
  ///
  /// The password change rotates the server-side fingerprint, so every token
  /// issued before it stops working. Swapping in the new token here is what
  /// keeps this device signed in while other sessions drop out.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await _authApi.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    ref.read(apiServiceProvider).setToken(token);
    // [state] is deliberately untouched: the user did not change, and
    // notifying the router would only bounce them off the current page.
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    ref.read(apiServiceProvider).clearToken();
    state = const AsyncValue.data(null);
  }

  /// The server rejected this session's token (expired, revoked by a password
  /// change, or account deactivated). Keep the app honest: drop the local
  /// session so the router lands on sign-in, without a raw 401 on screen.
  Future<void> sessionExpired() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
    } catch (_) {
      // Best-effort: the in-memory session is still cleared below.
    }
    ref.read(apiServiceProvider).clearToken();
    state = const AsyncValue.data(null);
  }

  /// Creates the account and reports whether it landed.
  ///
  /// Registration is NOT a session event, so this deliberately leaves [state]
  /// alone. Touching it fires the router's refresh, and this call cannot sign
  /// the user in anyway (the register route never stores the token it returns).
  ///
  /// Failures are rethrown: the screen needs to tell a duplicate account
  /// (409) apart from a network failure. Swallowing the error here made every
  /// failure read as "email may already be in use" (CNT-4).
  Future<void> register(User user) async {
    await _authApi.register({
      'username': user.username,
      'email': user.email,
      'password': user.passwordHash,
    });
  }

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token != null) {
      ref.read(apiServiceProvider).setToken(token);
      try {
        final userData = await _authApi.me();
        final user = User(
          id: userData['id'] as int,
          username: userData['username'] as String,
          email: userData['email'] as String,
          passwordHash: '',
          role: userData['role'] as String,
          isActive: userData['is_active'] as bool? ?? true,
          createdAt:
              DateTime.tryParse(userData['created_at'] as String? ?? '') ??
              DateTime.now(),
          updatedAt: DateTime.now(),
        );
        // Restoring a session is the other moment the account scope flips, so
        // the legacy device lists get their one-time merge here too.
        await runLegacyAccountStateImport(
          ref,
          user.id,
          ref.read(apiServiceProvider),
        );
        state = AsyncValue.data(user);
      } catch (_) {
        await prefs.remove('auth_token');
        ref.read(apiServiceProvider).clearToken();
        state = const AsyncValue.data(null);
      }
    }
  }
}

// Convenience providers
final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authProvider).value;
});

final currentUserRoleProvider = Provider<String?>((ref) {
  return ref.watch(authProvider).value?.role;
});

/// Device-local state that belongs to a person — bookmarks, the
/// recommendation anchor, recent searches — is namespaced per account.
///
/// These lists used to live under one flat key, so signing out and registering
/// a new account inherited the previous account's bookmarks and history. The
/// signed-out scope keeps the bare key: nothing is written there while a user
/// is signed in, and it keeps pre-login browsing / existing device data
/// working.
String localStateKey(String base, int? userId) =>
    userId == null ? base : '$base:u$userId';

/// The signed-in account's id, or null while signed out/restoring.
///
/// Per-account notifiers watch this, so switching accounts (log out and sign
/// in again, or register a new account) rebuilds them from that account's own
/// slice of local storage instead of carrying the previous list in memory.
final localStateScopeProvider = Provider<int?>((ref) {
  return ref.watch(authProvider.select((state) => state.value?.id));
});

/// Marks the device's pre-account lists as merged into the account.
///
/// The one-time import runs before the account scope flips (see
/// [runLegacyAccountStateImport]), so the first server read already sees the
/// imported rows. The flag makes it a once-per-account event; a failed import
/// leaves it unset and retries on the next sign-in.
const String _accountStateImportedKey = 'account_state_imported';

/// Whether this device's pre-account lists have already been merged into the
/// account. Until they have, a server response that is empty must not wipe the
/// local cache: the import simply has not reached the server yet.
Future<bool> legacyAccountStateImported(int userId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(localStateKey(_accountStateImportedKey, userId)) !=
        null;
  } catch (_) {
    return false;
  }
}

/// Merge the device's pre-account lists into the signed-in account, once.
///
/// Owner-approved 2026-11-29: state moved from `SharedPreferences` to
/// `saved_theses` / `thesis_views`. Existing readers must not lose what they
/// saved, so the legacy keys are posted to `/api/me/state/import` (idempotent
/// and visibility-filtered server-side) before the app treats the server as
/// authoritative.
Future<void> runLegacyAccountStateImport(
  Ref ref,
  int userId,
  ApiService api,
) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final flagKey = localStateKey(_accountStateImportedKey, userId);
    if (prefs.getString(flagKey) != null) return;

    final savedIds =
        (prefs.getStringList(localStateKey('saved_thesis_ids', userId)) ??
                const <String>[])
            .map(int.tryParse)
            .whereType<int>()
            .where((id) => id > 0)
            .toList();

    final rawHistory = prefs.getStringList(
      localStateKey('reading_history', userId),
    );
    final history = <Map<String, dynamic>>[];
    if (rawHistory != null) {
      for (final line in rawHistory) {
        try {
          final row = jsonDecode(line);
          if (row is! Map) continue;
          final id = (row['id'] as num?)?.toInt();
          if (id == null || id <= 0) continue;
          history.add({
            'thesis_id': id,
            if (row['at'] is String) 'opened_at': row['at'] as String,
          });
        } on FormatException {
          // A corrupt cache line is not worth failing the whole import.
        }
      }
    } else {
      // Pre-history installs only kept the id tally, newest first.
      for (final id
          in (prefs.getStringList(localStateKey('viewed_thesis_ids', userId)) ??
                  const <String>[])
              .map(int.tryParse)
              .whereType<int>()) {
        history.add({'thesis_id': id});
      }
    }

    if (savedIds.isEmpty && history.isEmpty) {
      await prefs.setString(flagKey, DateTime.now().toIso8601String());
      return;
    }
    await api.post('/api/me/state/import', {
      'saved_ids': savedIds,
      'history': history,
    });
    await prefs.setString(flagKey, DateTime.now().toIso8601String());
  } catch (_) {
    // Offline or an older server: leave the flag unset so the next sign-in
    // retries instead of silently dropping the reader's saved studies.
  }
}

// Thesis list params
class ThesisListParams {
  final String? query;
  final int? programId;
  final int? academicYearId;
  final int? categoryId;
  final String? keyword;
  final String? sortBy;
  final String? researchType;
  final String? status;
  final bool showAll;
  final int? page;
  final int? pageSize;

  const ThesisListParams({
    this.query,
    this.programId,
    this.academicYearId,
    this.categoryId,
    this.keyword,
    this.sortBy,
    this.researchType,
    this.status,
    this.showAll = false,
    this.page,
    this.pageSize,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThesisListParams &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          programId == other.programId &&
          academicYearId == other.academicYearId &&
          categoryId == other.categoryId &&
          keyword == other.keyword &&
          sortBy == other.sortBy &&
          researchType == other.researchType &&
          status == other.status &&
          showAll == other.showAll &&
          page == other.page &&
          pageSize == other.pageSize;

  @override
  int get hashCode =>
      query.hashCode ^
      programId.hashCode ^
      academicYearId.hashCode ^
      categoryId.hashCode ^
      keyword.hashCode ^
      sortBy.hashCode ^
      researchType.hashCode ^
      status.hashCode ^
      showAll.hashCode ^
      page.hashCode ^
      pageSize.hashCode;
}

// ─── Upload API provider ────────────────────────────────────────────────────
final uploadApiProvider = Provider<UploadApi>(
  (ref) => UploadApi(ref.read(apiServiceProvider)),
);

// ─── Thesis API provider ─────────────────────────────────────────────────────
final thesisApiProvider = Provider<ThesisApi>(
  (ref) => ThesisApi(ref.read(apiServiceProvider)),
);

// ─── Bulk import API provider ───────────────────────────────────────────────
final importApiProvider = Provider<ImportApi>(
  (ref) => ImportApi(ref.read(apiServiceProvider)),
);

Map<String, String> _thesisQueryParams(ThesisListParams params) {
  final queryParams = <String, String>{};
  if (params.query != null && params.query!.isNotEmpty) {
    queryParams['q'] = params.query!;
  }
  if (params.programId != null) {
    queryParams['program_id'] = params.programId.toString();
  }
  if (params.academicYearId != null) {
    queryParams['year_id'] = params.academicYearId.toString();
  }
  if (params.categoryId != null) {
    queryParams['category_id'] = params.categoryId.toString();
  }
  if (params.keyword != null && params.keyword!.isNotEmpty) {
    queryParams['keyword'] = params.keyword!;
  }
  if (params.sortBy != null && params.sortBy!.isNotEmpty) {
    queryParams['sort_by'] = params.sortBy!;
  }
  if (params.researchType != null) {
    queryParams['research_type'] = params.researchType!;
  }
  if (params.status != null) {
    queryParams['status'] = params.status!;
  }
  if (params.showAll) {
    queryParams['show_all'] = 'true';
    // The admin screen paginates client-side over this one response. The API
    // caps per_page at 100; asking for the cap keeps the visible list (and
    // bulk selection) from silently stopping at the first 20 records.
    queryParams['per_page'] = '100';
  }
  return queryParams;
}

String _encodeQuery(Map<String, String> params) => params.entries
    .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
    .join('&');

final thesisListProvider = FutureProvider.autoDispose
    .family<List<Thesis>?, ThesisListParams>((ref, params) async {
      final api = ref.read(apiServiceProvider);
      final qs = _encodeQuery(_thesisQueryParams(params));
      final endpoint = qs.isEmpty ? '/api/theses' : '/api/theses?$qs';
      final data = await api.get(endpoint);
      final List<dynamic> raw = data['theses'] as List<dynamic>;
      return raw
          .map((e) => Thesis.fromJson(e as Map<String, dynamic>))
          .toList();
    });

/// One server-paged slice of the repository, with the envelope the API already
/// returns (`total`, `page`, `per_page`, `pages`). Used by the student
/// repository so its pager counts the whole result set, not just the page.
class ThesisPage {
  const ThesisPage({
    required this.theses,
    required this.total,
    required this.page,
    required this.pages,
    required this.pageSize,
  });

  final List<Thesis> theses;
  final int total;
  final int page;
  final int pages;
  final int pageSize;

  bool get isEmpty => theses.isEmpty;
}

final thesisPageProvider = FutureProvider.autoDispose
    .family<ThesisPage, ThesisListParams>((ref, params) async {
      final api = ref.read(apiServiceProvider);
      final page = (params.page ?? 1).clamp(1, 1 << 30);
      final pageSize = (params.pageSize ?? 10).clamp(1, 100);
      final queryParams = _thesisQueryParams(params)
        ..['page'] = page.toString()
        ..['per_page'] = pageSize.toString();
      final qs = _encodeQuery(queryParams);
      final data = await api.get('/api/theses?$qs');
      final List<dynamic> raw = data['theses'] as List<dynamic>;
      return ThesisPage(
        theses: raw
            .map((e) => Thesis.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: (data['total'] as num?)?.toInt() ?? raw.length,
        page: (data['page'] as num?)?.toInt() ?? page,
        pages: (data['pages'] as num?)?.toInt() ?? 1,
        pageSize: (data['per_page'] as num?)?.toInt() ?? pageSize,
      );
    });

/// Phase 9: semantic search result with similarity score.
class SemanticResult {
  final Thesis thesis;
  final double similarity;
  const SemanticResult({required this.thesis, required this.similarity});
}

final semanticSearchProvider = FutureProvider.autoDispose
    .family<List<SemanticResult>, String>((ref, query) async {
      if (query.trim().isEmpty) return const [];
      final thesisApi = ref.read(thesisApiProvider);
      try {
        final raw = await thesisApi
            .semanticSearch(query.trim(), limit: 10)
            .timeout(const Duration(seconds: 20));
        // Hydrate in parallel — sequential awaits made 10 hits take up to 100s.
        final futures = raw.map((e) async {
          final m = e as Map<String, dynamic>;
          try {
            // Semantic endpoint returns a slim payload — hydrate via detail endpoint.
            final detail = await ref
                .read(apiServiceProvider)
                .get('/api/theses/${m['id']}')
                .timeout(const Duration(seconds: 10));
            return SemanticResult(
              thesis: Thesis.fromJson(detail as Map<String, dynamic>),
              similarity: (m['similarity'] as num?)?.toDouble() ?? 0.0,
            );
          } catch (_) {
            // Skip unhydratable rows instead of failing the whole search.
            return null;
          }
        }).toList();
        final hydrated = await Future.wait(futures);
        return hydrated.whereType<SemanticResult>().toList();
      } catch (error, stackTrace) {
        Error.throwWithStackTrace(error, stackTrace);
      }
    });

final thesisProvider = FutureProvider.autoDispose.family<Thesis?, int>((
  ref,
  id,
) async {
  final api = ref.read(apiServiceProvider);
  final data = await api.get('/api/theses/$id');
  return Thesis.fromJson(data as Map<String, dynamic>);
});

// Alias for detail screen readability
final thesisDetailProvider = thesisProvider;

// Saved thesis IDs as a simple Set<int> — easy to check membership.
//
// The account is the source of truth since the owner-approved account-state
// change (2026-11-29): the set is hydrated from `/api/me/saved-theses` and
// every toggle writes through to the server. SharedPreferences keeps only a
// read-through cache, so the bookmark shows instantly on load and still works
// offline. Namespaced by account (see [localStateKey]) so a new account never
// inherits the previous reader's bookmarks.
final savedThesisIdsProvider =
    NotifierProvider<SavedThesisIdsNotifier, Set<int>>(
      () => SavedThesisIdsNotifier(),
    );

class SavedThesisIdsNotifier extends Notifier<Set<int>> {
  static const _prefsKey = 'saved_thesis_ids';

  /// Bumped on every account change. A cache or server read started for the
  /// previous account must not land on the new one.
  int _generation = 0;

  /// Set as soon as the reader changes a bookmark. A slow read must not
  /// overwrite a newer local action.
  bool _touched = false;

  @override
  Set<int> build() {
    final userId = ref.watch(localStateScopeProvider);
    _generation++;
    _touched = false;
    _sync(userId, _generation);
    return {};
  }

  Future<Set<int>> _readCache(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(localStateKey(_prefsKey, userId)) ??
              const <String>[])
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
    } catch (_) {
      // No prefs available (tests, first run): start empty.
      return {};
    }
  }

  Future<void> _sync(int? userId, int generation) async {
    final cached = await _readCache(userId);
    if (!ref.mounted || generation != _generation) return;
    if (!_touched && cached.isNotEmpty) state = cached;
    // Signed out (pre-login browsing): the cache is all there is.
    if (userId == null) return;
    try {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/me/saved-theses');
      final ids = ((data as Map)['ids'] as List<dynamic>? ?? const <dynamic>[])
          .map((id) => (id as num).toInt())
          .toSet();
      if (!ref.mounted || generation != _generation || _touched) return;
      if (ids.isEmpty && cached.isNotEmpty) {
        // The account has no rows yet and this device still holds pre-account
        // bookmarks: the one-time import has not reached the server. Keep the
        // cached list instead of erasing what the reader saved.
        if (!await legacyAccountStateImported(userId)) return;
        if (!ref.mounted || generation != _generation || _touched) return;
      }
      state = ids;
      await _persist(ids, userId);
      ref.invalidate(recommendationsProvider);
    } catch (_) {
      // Offline or signed out: the cached bookmarks stay usable.
    }
  }

  Future<void> _persist(Set<int> ids, int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        localStateKey(_prefsKey, userId),
        ids.map((id) => id.toString()).toList(),
      );
    } catch (_) {
      // Losing a cache write is not worth surfacing to the reader.
    }
  }

  void toggle(int id) {
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final wasSaved = state.contains(id);
    final previous = state;
    final next = wasSaved ? ({...state}..remove(id)) : {...state, id};
    state = next;
    _persist(next, userId);
    _write(userId, id, wasSaved: wasSaved, previous: previous);
  }

  Future<void> _write(
    int? userId,
    int id, {
    required bool wasSaved,
    required Set<int> previous,
  }) async {
    // Signed out: nothing to write to, but the local feed still re-anchors on
    // a save the reader just made on this device.
    if (userId == null) {
      if (wasSaved) {
        ref.invalidate(recommendationsProvider);
      } else {
        ref.read(recommendationAnchorProvider.notifier).setAnchor(id, 'saved');
      }
      return;
    }
    try {
      final api = ref.read(apiServiceProvider);
      if (wasSaved) {
        await api.delete('/api/me/saved-theses/$id');
      } else {
        await api.post('/api/me/saved-theses/$id', const <String, dynamic>{});
      }
      if (!ref.mounted) return;
      if (wasSaved) {
        ref.invalidate(recommendationsProvider);
      } else {
        // Saving is an action: the feed re-anchors on this study, after the
        // server has the row, so the request cannot race the write.
        ref.read(recommendationAnchorProvider.notifier).setAnchor(id, 'saved');
      }
    } catch (_) {
      // The server refused the change: put the bookmark back instead of
      // showing a saved state that would vanish on the next sync.
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }

  void clear() {
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final previous = state;
    state = {};
    _persist({}, userId);
    _clearRemote(userId, previous);
  }

  Future<void> _clearRemote(int? userId, Set<int> previous) async {
    if (userId == null) return;
    try {
      await ref.read(apiServiceProvider).delete('/api/me/saved-theses');
      if (ref.mounted) ref.invalidate(recommendationsProvider);
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }
}

// Studies this account has opened, newest first — the distinct tally.
//
// Derived from [readingHistoryProvider]: the server stores one row per
// (account, study), so the history list already IS a distinct tally. A second
// device-local list would only create a way for the two to disagree.
final viewedThesisIdsProvider = Provider<List<int>>((ref) {
  return [for (final entry in ref.watch(readingHistoryProvider)) entry.id];
});

/// One row of this account's reading history.
///
/// [openedAt] is the server's `last_viewed_at`; it is null only for entries
/// migrated from the old id-only device list, which had no timestamps. Those
/// render under "Earlier" instead of pretending they were opened today.
class ReadingHistoryEntry {
  const ReadingHistoryEntry({required this.id, this.openedAt});

  final int id;
  final DateTime? openedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    if (openedAt != null) 'at': openedAt!.toIso8601String(),
  };

  /// One row of `GET /api/me/history`.
  static ReadingHistoryEntry? fromApi(Object? raw) {
    if (raw is! Map) return null;
    final id = (raw['thesis_id'] as num?)?.toInt();
    if (id == null || id <= 0) return null;
    final at = raw['last_viewed_at'];
    return ReadingHistoryEntry(
      id: id,
      openedAt: at is String ? DateTime.tryParse(at) : null,
    );
  }

  static ReadingHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] as num?)?.toInt();
    if (id == null || id <= 0) return null;
    final at = raw['at'] is String
        ? DateTime.tryParse(raw['at'] as String)
        : null;
    return ReadingHistoryEntry(id: id, openedAt: at);
  }
}

/// Studies this account opened, newest first, with timestamps.
///
/// The account is the source of truth (owner-approved account-state change,
/// 2026-11-29): hydrated from `/api/me/history`, with SharedPreferences kept
/// only as a read-through cache. One row per study — reopening moves it to the
/// front and the server keeps the authoritative timestamp and view count.
final readingHistoryProvider =
    NotifierProvider<ReadingHistoryNotifier, List<ReadingHistoryEntry>>(
      () => ReadingHistoryNotifier(),
    );

class ReadingHistoryNotifier extends Notifier<List<ReadingHistoryEntry>> {
  static const _prefsKey = 'reading_history';

  /// Ceiling shared with the server, so the two lists cannot drift in length.
  static const int _cap = 200;

  int _generation = 0;
  bool _touched = false;

  @override
  List<ReadingHistoryEntry> build() {
    final userId = ref.watch(localStateScopeProvider);
    _generation++;
    _touched = false;
    _sync(userId, _generation);
    return const [];
  }

  Future<void> _sync(int? userId, int generation) async {
    final cached = await _readCache(userId);
    if (!ref.mounted || generation != _generation) return;
    if (!_touched) state = cached;
    if (userId == null) return;
    try {
      final data = await ref.read(apiServiceProvider).get('/api/me/history');
      final items = (data as Map)['items'] as List<dynamic>? ?? const [];
      final entries = items
          .map(ReadingHistoryEntry.fromApi)
          .whereType<ReadingHistoryEntry>()
          .toList();
      if (!ref.mounted || generation != _generation || _touched) return;
      if (entries.isEmpty && cached.isNotEmpty) {
        // Same guard as bookmarks: an empty account before the one-time import
        // must not erase the history this device already had.
        if (!await legacyAccountStateImported(userId)) return;
        if (!ref.mounted || generation != _generation || _touched) return;
      }
      state = entries;
      await _persist(entries, userId);
    } catch (_) {
      // Offline: the cached history stays usable.
    }
  }

  Future<List<ReadingHistoryEntry>> _readCache(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(localStateKey(_prefsKey, userId));
      if (raw != null) {
        // A present key — even an empty one — is authoritative. An empty list
        // means the reader cleared history; it must not be re-seeded.
        return raw
            .map((line) {
              try {
                return ReadingHistoryEntry.fromJson(jsonDecode(line));
              } on FormatException {
                return null;
              }
            })
            .whereType<ReadingHistoryEntry>()
            .toList();
      }
      // First run after the upgrade: the old id-only list becomes history
      // without timestamps, newest-first as it was stored. The server import
      // fills the real timestamps in.
      return (prefs.getStringList(localStateKey('viewed_thesis_ids', userId)) ??
              const <String>[])
          .map(int.tryParse)
          .whereType<int>()
          .where((id) => id > 0)
          .map((id) => ReadingHistoryEntry(id: id))
          .toList();
    } catch (_) {
      // No prefs (tests, first run): start empty.
      return const [];
    }
  }

  Future<void> _persist(List<ReadingHistoryEntry> entries, int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        localStateKey(_prefsKey, userId),
        entries.map((entry) => jsonEncode(entry.toJson())).toList(),
      );
    } catch (_) {
      // Losing one cache row is not worth interrupting the reader.
    }
  }

  /// Records one open. Re-opening moves the study to the front and refreshes
  /// its timestamp; it never creates a duplicate row.
  void record(int id, {DateTime? at}) {
    if (id <= 0) return;
    final userId = ref.read(localStateScopeProvider);
    final entry = ReadingHistoryEntry(id: id, openedAt: at ?? DateTime.now());
    _touched = true;
    final previous = state;
    final next = <ReadingHistoryEntry>[
      entry,
      ...state.where((existing) => existing.id != id),
    ];
    state = next.length > _cap ? next.sublist(0, _cap) : next;
    _persist(state, userId);
    _recordRemote(userId, id, previous);
  }

  Future<void> _recordRemote(
    int? userId,
    int id,
    List<ReadingHistoryEntry> previous,
  ) async {
    if (userId == null) {
      // Signed out: keep the local anchor so browsing still personalizes the
      // local feed.
      ref.read(recommendationAnchorProvider.notifier).setAnchor(id, 'viewed');
      return;
    }
    try {
      await ref
          .read(apiServiceProvider)
          .post('/api/me/history/$id', const <String, dynamic>{});
      if (!ref.mounted) return;
      // Opening is an action: the feed re-anchors on this study, after the
      // server has the row, so the request cannot race the write.
      ref.read(recommendationAnchorProvider.notifier).setAnchor(id, 'viewed');
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }

  void remove(int id) {
    if (!state.any((entry) => entry.id == id)) return;
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final previous = state;
    final next = state.where((entry) => entry.id != id).toList();
    state = next;
    _persist(next, userId);
    _removeRemote(userId, id, previous);
  }

  Future<void> _removeRemote(
    int? userId,
    int id,
    List<ReadingHistoryEntry> previous,
  ) async {
    if (userId == null) return;
    try {
      await ref.read(apiServiceProvider).delete('/api/me/history/$id');
      if (ref.mounted) ref.invalidate(recommendationsProvider);
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }

  void clear() {
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final previous = state;
    state = const [];
    _persist(const [], userId);
    _clearRemote(userId, previous);
  }

  Future<void> _clearRemote(
    int? userId,
    List<ReadingHistoryEntry> previous,
  ) async {
    if (userId == null) return;
    try {
      await ref.read(apiServiceProvider).delete('/api/me/history');
      if (ref.mounted) ref.invalidate(recommendationsProvider);
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }
}

/// A resolved history row: the current database record plus when it was read.
///
/// The record is re-read from the API rather than cached locally, so a title
/// correction or a study that left the catalogue is reflected immediately
/// (missing records are skipped, exactly like saved studies).
class HistoryItem {
  const HistoryItem({required this.thesis, required this.openedAt});

  final Thesis thesis;
  final DateTime? openedAt;
}

/// Resolves the timestamped history against the published catalogue.
///
/// One paged list request per 100 studies instead of one request per history
/// row: the old saved provider's per-id loop is fine for a handful of
/// bookmarks, but history can hold 200 entries, and 200 sequential GETs on a
/// page open is not. Pages stop as soon as every wanted id is found or the
/// catalogue is exhausted.
final historyThesesProvider = FutureProvider.autoDispose<List<HistoryItem>>((
  ref,
) async {
  final entries = ref.watch(readingHistoryProvider);
  if (entries.isEmpty) return const <HistoryItem>[];

  final api = ref.read(apiServiceProvider);
  final wanted = {for (final entry in entries) entry.id};
  final found = <int, Thesis>{};
  var page = 1;
  var pages = 1;

  do {
    final data = await api.get('/api/theses?per_page=100&page=$page');
    final raw = data['theses'] as List<dynamic>? ?? const <dynamic>[];
    for (final item in raw) {
      final thesis = Thesis.fromJson(item as Map<String, dynamic>);
      found[thesis.id] = thesis;
    }
    pages = (data['pages'] as num?)?.toInt() ?? 1;
    page++;
  } while (page <= pages && found.length < wanted.length);

  return [
    for (final entry in entries)
      if (found[entry.id] != null)
        HistoryItem(thesis: found[entry.id]!, openedAt: entry.openedAt),
  ];
});

/// The study the dashboard feed was last anchored on, as a local hint.
///
/// Kept as a read-through cache of the last action so the caption can be
/// rebuilt without a round trip, and so an action (view/save) invalidates the
/// feed. The server reads the authoritative row from `saved_theses` /
/// `thesis_views`; this is never the source of truth any more.
///
/// Namespaced per account: a newly registered account must not start with
/// "because you viewed X" from the previous reader.
class ThesisAnchor {
  const ThesisAnchor({required this.id, required this.kind});

  final int id;

  /// `viewed` or `saved`.
  final String kind;
}

final recommendationAnchorProvider =
    NotifierProvider<RecommendationAnchorNotifier, ThesisAnchor?>(
      () => RecommendationAnchorNotifier(),
    );

class RecommendationAnchorNotifier extends Notifier<ThesisAnchor?> {
  static const _idKey = 'reco_anchor_id';
  static const _kindKey = 'reco_anchor_kind';

  /// Bumped on every account change so a stale prefs read cannot apply the
  /// previous account's anchor to this one.
  int _generation = 0;

  /// A slow prefs read must not overwrite a newer action.
  bool _touched = false;

  @override
  ThesisAnchor? build() {
    final userId = ref.watch(localStateScopeProvider);
    _generation++;
    _touched = false;
    _restore(userId, _generation);
    return null;
  }

  Future<void> _restore(int? userId, int generation) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = int.tryParse(
        prefs.getString(localStateKey(_idKey, userId)) ?? '',
      );
      final kind = prefs.getString(localStateKey(_kindKey, userId));
      if (!ref.mounted || generation != _generation || _touched) return;
      if (id == null || id <= 0) return;
      if (kind != 'viewed' && kind != 'saved') return;
      state = ThesisAnchor(id: id, kind: kind!);
    } catch (_) {
      // Start with no anchor.
    }
  }

  Future<void> _write(int id, String kind, int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(localStateKey(_idKey, userId), id.toString());
      await prefs.setString(localStateKey(_kindKey, userId), kind);
    } catch (_) {
      // Best-effort: the feed still works for this session.
    }
  }

  /// Re-anchor on [id]. Called on detail open (`viewed`) and on save.
  void setAnchor(int id, String kind) {
    if (id <= 0) return;
    if (kind != 'viewed' && kind != 'saved') return;
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    if (state?.id == id && state?.kind == kind) return;
    state = ThesisAnchor(id: id, kind: kind);
    _write(id, kind, userId);
  }

  void clear() {
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    state = null;
    _write(0, '', userId);
  }
}

/// One row of the personalized feed.
class Recommendation {
  const Recommendation({
    required this.thesis,
    required this.reason,
    this.score,
  });

  final Thesis thesis;

  /// Cosine similarity (0..1), null for the "new" fallback rows.
  final double? score;

  /// `similar` or `new`.
  final String reason;
}

/// The dashboard feed plus the honest caption describing why it is ranked.
class RecommendationFeed {
  const RecommendationFeed({
    required this.personalized,
    required this.basis,
    required this.items,
  });

  final bool personalized;
  final String basis;
  final List<Recommendation> items;

  bool get isEmpty => items.isEmpty;
}

/// Personalized recommendations for the signed-in student.
///
/// The server ranks against the account's own last action (`saved_theses` /
/// `thesis_views`, owner-approved 2026-11-29) and answers "Because you
/// viewed/saved X". No history is sent from this device any more.
final recommendationsProvider = FutureProvider.autoDispose<RecommendationFeed>((
  ref,
) async {
  // The anchor stays watched (not read) so an action rebuilds the feed across
  // account switches too; its VALUE is now only a local hint — the server
  // reads the authoritative row. Kept as a local cache of the last action for
  // the offline/first-paint caption.
  ref.watch(recommendationAnchorProvider);
  final data = await ref.read(apiServiceProvider).post('/api/recommendations', {
    'limit': 4,
  });
  final map = data as Map<String, dynamic>;
  final items = <Recommendation>[];
  for (final raw in (map['items'] as List<dynamic>? ?? const <dynamic>[])) {
    final row = raw as Map<String, dynamic>;
    items.add(
      Recommendation(
        thesis: Thesis.fromJson(row['thesis'] as Map<String, dynamic>),
        score: (row['score'] as num?)?.toDouble(),
        reason: (row['reason'] as String?) ?? 'similar',
      ),
    );
  }
  return RecommendationFeed(
    personalized: map['personalized'] as bool? ?? false,
    basis: map['basis'] as String? ?? '',
    items: items,
  );
});

final recentThesesProvider = FutureProvider.autoDispose<List<Thesis>>((
  ref,
) async {
  final api = ref.read(apiServiceProvider);
  final data = await api.get('/api/theses');
  final List<dynamic> raw = data['theses'] as List<dynamic>;
  return raw.map((e) => Thesis.fromJson(e as Map<String, dynamic>)).toList();
});

final recommendedThesesProvider = FutureProvider.autoDispose
    .family<List<SemanticResult>, int>((ref, thesisId) async {
      final api = ref.read(thesisApiProvider);
      try {
        final raw = await api.recommend(thesisId);
        final out = <SemanticResult>[];
        for (final e in raw) {
          final m = e as Map<String, dynamic>;
          try {
            final detail = await ref
                .read(apiServiceProvider)
                .get('/api/theses/${m['id']}');
            out.add(
              SemanticResult(
                thesis: Thesis.fromJson(detail as Map<String, dynamic>),
                similarity: (m['similarity'] as num?)?.toDouble() ?? 0.0,
              ),
            );
          } catch (_) {
            continue;
          }
        }
        return out;
      } catch (_) {
        return [];
      }
    });

final programsProvider = FutureProvider.autoDispose<List<Program>>((ref) async {
  final data = await ref.read(apiServiceProvider).get('/api/programs');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => Program.fromJson(e as Map<String, dynamic>)).toList();
});

final academicYearsProvider = FutureProvider.autoDispose<List<AcademicYear>>((
  ref,
) async {
  final data = await ref.read(apiServiceProvider).get('/api/academic-years');
  final List<dynamic> raw = data as List<dynamic>;
  return raw
      .map((e) => AcademicYear.fromJson(e as Map<String, dynamic>))
      .toList();
});

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((
  ref,
) async {
  final data = await ref.read(apiServiceProvider).get('/api/categories');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => Category.fromJson(e as Map<String, dynamic>)).toList();
});

final keywordsProvider = FutureProvider.autoDispose<List<Keyword>>((ref) async {
  final data = await ref.read(apiServiceProvider).get('/api/keywords');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => Keyword.fromJson(e as Map<String, dynamic>)).toList();
});

/// Authors registered in the database (used by the thesis submission form).
final authorsProvider = FutureProvider.autoDispose<List<Author>>((ref) async {
  final data = await ref.read(apiServiceProvider).get('/api/authors');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => Author.fromJson(e as Map<String, dynamic>)).toList();
});

/// Advisers registered in the database (used by the thesis submission form).
final advisersProvider = FutureProvider.autoDispose<List<Adviser>>((ref) async {
  final data = await ref.read(apiServiceProvider).get('/api/advisers');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => Adviser.fromJson(e as Map<String, dynamic>)).toList();
});

/// Research types supported by the backend (GET /api/research-types).
final researchTypesProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final data = await ref.read(apiServiceProvider).get('/api/research-types');
  final List<dynamic> raw = data as List<dynamic>;
  return raw.map((e) => e.toString()).toList();
});

final dashboardStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async {
    final data = await ref.read(apiServiceProvider).get('/api/dashboard/stats');
    return Map<String, dynamic>.from(data as Map);
  },
);

/// Public stats for non-admin dashboards — the admin /api/dashboard/stats
/// endpoint returns 403 for students, so the student dashboard uses this.
final publicStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final data = await ref.read(apiServiceProvider).get('/api/stats/summary');
  return Map<String, dynamic>.from(data as Map);
});

/// One page of the admin dashboard's live audit feed.
typedef RecentActivityPage = ({
  List<Map<String, dynamic>> items,
  int total,
  int page,
  int limit,
});

/// Page size for the live audit feed. Kept here so the screen can trust the
/// `limit` echoed back by the API when it computes the page count.
const int recentActivityPageSize = 5;

final recentActivityProvider = FutureProvider.autoDispose
    .family<RecentActivityPage, int>((ref, page) async {
      final data = await ref
          .read(apiServiceProvider)
          .get(
            '/api/dashboard/recent-activity'
            '?page=$page&limit=$recentActivityPageSize',
          );
      final List<dynamic> raw = data['activity'] as List<dynamic>;
      return (
        items: raw.cast<Map<String, dynamic>>(),
        total: (data['total'] as num?)?.toInt() ?? raw.length,
        page: (data['page'] as num?)?.toInt() ?? page,
        limit: (data['limit'] as num?)?.toInt() ?? recentActivityPageSize,
      );
    });

/// Wider activity feed for the dedicated logs page (the dashboard card keeps
/// its compact 5-row page).
const int activityLogPageSize = 20;

final activityLogProvider = FutureProvider.autoDispose
    .family<RecentActivityPage, int>((ref, page) async {
      final data = await ref
          .read(apiServiceProvider)
          .get(
            '/api/dashboard/recent-activity'
            '?page=$page&limit=$activityLogPageSize',
          );
      final List<dynamic> raw = data['activity'] as List<dynamic>;
      return (
        items: raw.cast<Map<String, dynamic>>(),
        total: (data['total'] as num?)?.toInt() ?? raw.length,
        page: (data['page'] as num?)?.toInt() ?? page,
        limit: (data['limit'] as num?)?.toInt() ?? activityLogPageSize,
      );
    });

/// One page of the admin security audit trail.
typedef AuditLogPage = ({
  List<Map<String, dynamic>> items,
  int total,
  int page,
  int limit,
});

const int auditLogPageSize = 25;

final auditLogsProvider = FutureProvider.autoDispose
    .family<AuditLogPage, ({int page, String? action})>((ref, args) async {
      final query = StringBuffer(
        '/api/admin/audit-logs?page=${args.page}&limit=$auditLogPageSize',
      );
      if (args.action != null && args.action!.isNotEmpty) {
        query.write('&action=${Uri.encodeQueryComponent(args.action!)}');
      }
      final data = await ref.read(apiServiceProvider).get(query.toString());
      final List<dynamic> raw = (data['items'] as List<dynamic>?) ?? const [];
      return (
        items: raw.cast<Map<String, dynamic>>(),
        total: (data['total'] as num?)?.toInt() ?? raw.length,
        page: (data['page'] as num?)?.toInt() ?? args.page,
        limit: (data['limit'] as num?)?.toInt() ?? auditLogPageSize,
      );
    });

/// Model/index status for the admin Semantic Index card.
final embeddingStatusProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/embeddings/bulk-status');
      return Map<String, dynamic>.from(data as Map);
    });

final facultyStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final data = await ref.read(apiServiceProvider).get('/api/faculty/dashboard');
  return Map<String, dynamic>.from(data as Map);
});

final facultyActivityProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/faculty/activity');
      final List<dynamic> raw = data['activity'] as List<dynamic>;
      return raw.cast<Map<String, dynamic>>();
    });

/// Full thesis records advised by the current faculty member.
final facultyThesesProvider = FutureProvider.autoDispose<List<Thesis>>((
  ref,
) async {
  final data = await ref
      .read(apiServiceProvider)
      .get('/api/faculty/theses?per_page=50');
  final List<dynamic> raw =
      (data as Map<String, dynamic>)['theses'] as List<dynamic>;
  return raw.map((e) => Thesis.fromJson(e as Map<String, dynamic>)).toList();
});

/// Authors linked to the faculty member's advised theses.
final facultyAdviseesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/faculty/advisees');
      final List<dynamic> raw =
          (data as Map<String, dynamic>)['advisees'] as List<dynamic>;
      return raw.cast<Map<String, dynamic>>();
    });

/// Status/program/year breakdown of the faculty member's advised theses.
final facultyAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/faculty/analytics');
      return Map<String, dynamic>.from(data as Map);
    });

final usersProvider = FutureProvider.autoDispose<List<User>>((ref) async {
  final data = await ref.read(apiServiceProvider).get('/api/users');
  final List<dynamic> raw = data['users'] as List<dynamic>;
  return raw.map((e) => User.fromJson(e as Map<String, dynamic>)).toList();
});

// Saved studies — the bookmarked ids come from the account
// (`/api/me/saved-theses`, cached on the device for instant paint), and every
// study shown is re-loaded from the database so no stale/offline copy is
// displayed.
final savedThesesProvider = FutureProvider.autoDispose<List<Thesis>>((
  ref,
) async {
  final ids = ref.watch(savedThesisIdsProvider);
  if (ids.isEmpty) return const <Thesis>[];
  final api = ref.read(apiServiceProvider);
  final saved = <Thesis>[];
  for (final id in ids) {
    try {
      final data = await api.get('/api/theses/$id');
      saved.add(Thesis.fromJson(data as Map<String, dynamic>));
    } on Exception {
      // A saved study can leave the public catalogue (returned to draft,
      // archived) or be deleted. Skipping it keeps the rest of the list
      // usable instead of failing the whole provider on one 404.
      continue;
    }
  }
  return saved;
});

/// Queries the student has run, newest first, kept on the account.
///
/// `search_logs` is the store: the search endpoints already write one row per
/// call, so the account's own rows are the history (no new table). The device
/// keeps a read-through cache so the profile card paints instantly; removing
/// or clearing a query deletes that account's rows and nothing else.
final recentSearchesProvider =
    NotifierProvider<RecentSearchesNotifier, List<String>>(
      () => RecentSearchesNotifier(),
    );

class RecentSearchesNotifier extends Notifier<List<String>> {
  static const _prefsKey = 'recent_search_queries';
  static const _maxEntries = 6;

  /// Bumped on every account change so a stale read cannot apply the previous
  /// account's history to this one.
  int _generation = 0;

  /// Set as soon as a query is recorded, so a slow read cannot replace the
  /// fresh local list with the older copy.
  bool _touched = false;

  @override
  List<String> build() {
    final userId = ref.watch(localStateScopeProvider);
    _generation++;
    _touched = false;
    _sync(userId, _generation);
    return const [];
  }

  Future<void> _sync(int? userId, int generation) async {
    final cached = await _readCache(userId);
    if (!ref.mounted || generation != _generation) return;
    if (!_touched && cached.isNotEmpty) state = cached;
    if (userId == null) return;
    try {
      final data = await ref
          .read(apiServiceProvider)
          .get('/api/me/recent-searches?limit=$_maxEntries');
      final queries =
          ((data as Map)['queries'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<String>()
              .toList();
      if (!ref.mounted || generation != _generation || _touched) return;
      state = queries;
      await _persist(queries, userId);
    } catch (_) {
      // Offline: the cached list stays usable.
    }
  }

  Future<List<String>> _readCache(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(localStateKey(_prefsKey, userId)) ??
          const <String>[];
    } catch (_) {
      // No prefs available (tests, first run): start empty.
      return const [];
    }
  }

  Future<void> _persist(List<String> queries, int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(localStateKey(_prefsKey, userId), queries);
    } catch (_) {
      // Best-effort: the card still updates for this session.
    }
  }

  /// Records [query] as the newest search.
  ///
  /// Live search produces a ladder of prefixes ("mach", "machine", "machine
  /// learning"), so a query that extends — or shortens — an existing entry
  /// replaces it instead of filling the card with near-duplicates.
  ///
  /// The server already logged the query when it ran, so this only updates the
  /// cache/list; there is no extra write to send.
  void record(String query) {
    final q = query.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (q.isEmpty) return;
    if (state.isNotEmpty && state.first == q) return;

    final lower = q.toLowerCase();
    final next = <String>[
      q,
      for (final old in state)
        if (old.toLowerCase() != lower &&
            !lower.startsWith(old.toLowerCase()) &&
            !old.toLowerCase().startsWith(lower))
          old,
    ];
    if (next.length > _maxEntries) {
      next.removeRange(_maxEntries, next.length);
    }
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    state = next;
    _persist(next, userId);
  }

  void remove(String query) {
    final next = state.where((q) => q != query).toList();
    if (next.length == state.length) return;
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final previous = state;
    state = next;
    _persist(next, userId);
    _forgetRemote(userId, Uri.encodeQueryComponent(query), previous);
  }

  void clear() {
    if (state.isEmpty) return;
    final userId = ref.read(localStateScopeProvider);
    _touched = true;
    final previous = state;
    state = const [];
    _persist(const [], userId);
    _clearRemote(userId, previous);
  }

  Future<void> _forgetRemote(
    int? userId,
    String encodedQuery,
    List<String> previous,
  ) async {
    if (userId == null) return;
    try {
      await ref
          .read(apiServiceProvider)
          .delete('/api/me/recent-searches?query=$encodedQuery');
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }

  Future<void> _clearRemote(int? userId, List<String> previous) async {
    if (userId == null) return;
    try {
      await ref.read(apiServiceProvider).delete('/api/me/recent-searches');
    } catch (_) {
      if (!ref.mounted) return;
      state = previous;
      await _persist(previous, userId);
    }
  }
}

// Simple state for search
final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  () => SearchQueryNotifier(),
);

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String q) => state = q;
}

/// The admin lists the topbar search can filter.
///
/// One query per section: the bar is shell chrome that sits OUTSIDE the page,
/// so the two can only meet through shared state. Keeping a query per section
/// means typing on Users never silently filters the thesis table.
enum AdminSearchSection { theses, users, programs }

/// Search text for one admin list, written by AdminTopbar and read by the page
/// that owns the list (kept separate from the student search box).
final adminSearchProvider =
    NotifierProvider.family<AdminSearchNotifier, String, AdminSearchSection>(
      AdminSearchNotifier.new,
    );

class AdminSearchNotifier extends Notifier<String> {
  AdminSearchNotifier(this.section);

  /// The list this instance holds the query for — the family argument.
  final AdminSearchSection section;

  @override
  String build() => '';

  void setQuery(String q) => state = q;
  void clear() => state = '';
}

class SearchFilters {
  final int? programId;
  final int? academicYearId;
  final String? researchType;
  final String? status;

  const SearchFilters({
    this.programId,
    this.academicYearId,
    this.researchType,
    this.status,
  });

  SearchFilters copyWith({
    int? programId,
    int? academicYearId,
    String? researchType,
    String? status,
  }) {
    return SearchFilters(
      programId: programId ?? this.programId,
      academicYearId: academicYearId ?? this.academicYearId,
      researchType: researchType ?? this.researchType,
      status: status ?? this.status,
    );
  }
}

final searchFiltersProvider =
    NotifierProvider<SearchFiltersNotifier, SearchFilters>(
      () => SearchFiltersNotifier(),
    );

class SearchFiltersNotifier extends Notifier<SearchFilters> {
  @override
  SearchFilters build() => const SearchFilters();

  void setProgram(int? id) => state = state.copyWith(programId: id);
  void setAcademicYear(int? id) => state = state.copyWith(academicYearId: id);
  void setResearchType(String? type) =>
      state = state.copyWith(researchType: type);
  void setStatus(String? status) => state = state.copyWith(status: status);
  void clear() => state = const SearchFilters();
}

final viewedThesisIdProvider = NotifierProvider<ViewedThesisIdNotifier, int?>(
  () => ViewedThesisIdNotifier(),
);

class ViewedThesisIdNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? id) => state = id;
}
