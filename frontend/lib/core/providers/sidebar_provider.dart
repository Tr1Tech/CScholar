import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the desktop sidebar is folded down to its icon rail.
///
/// This is a layout preference of the SCREEN, not of an account: like the
/// light/dark mode it is remembered per device, so signing in as an adviser
/// after collapsing the admin rail does not spring the sidebar back open.
///
/// The phone shells never read it — they have no rail to collapse.
final sidebarCollapsedProvider =
    NotifierProvider<SidebarCollapsedNotifier, bool>(
      SidebarCollapsedNotifier.new,
    );

class SidebarCollapsedNotifier extends Notifier<bool> {
  /// Same dashed style as `cscholar-theme-dark`, so the keys sort together.
  static const String prefsKey = 'cscholar-sidebar-collapsed';

  @override
  bool build() {
    _restore();
    // Expanded is the first-paint default: the rail carries the labels until
    // the saved choice lands. A device that has never chosen stays expanded.
    return false;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(prefsKey);
      if (!ref.mounted || saved == null) return;
      if (state != saved) state = saved;
    } catch (_) {
      // No prefs on this platform (or a test host): stay expanded.
    }
  }

  void toggle() => setCollapsed(!state);

  void setCollapsed(bool value) {
    if (value == state) return;
    state = value;
    _persist(value);
  }

  Future<void> _persist(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, value);
    } catch (_) {
      // Best-effort: the rail still folds for this session.
    }
  }
}
