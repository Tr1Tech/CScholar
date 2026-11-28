import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/core/providers/sidebar_provider.dart';
import 'package:frontend/presentation/widgets/common/clay_nav_list.dart';
import 'package:frontend/presentation/widgets/common/cscholar_logo.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/clay_surface.dart';

/// The one desktop sidebar for admin, faculty and student.
///
/// Open it is a 248px labelled rail; folded it is an 84px icon rail. The
/// choice is remembered per device ([sidebarCollapsedProvider]) and only the
/// DESKTOP shells render it — the phone shells keep their own navigation.
///
/// Rules this widget is responsible for:
///
///   * the rail resizes on ONE implicit animation, and rows re-layout inside
///     it, so no route has to know the sidebar can move;
///   * labels cross-fade out and the glyph centres. Row height never changes,
///     so the sliding pill stays on the right row in both states;
///   * folded rows and footer actions carry tooltips, since an icon alone is
///     not a nameable destination;
///   * every row and action stays focusable and responds to Enter/Space;
///   * under reduced motion both the width and the label swap snap — no rail
///     gliding while the rest of the interface is still.
class CollapsibleSidebar extends ConsumerWidget {
  const CollapsibleSidebar({
    super.key,
    required this.rail,
    required this.selectedIndex,
    required this.links,
    required this.onLogout,
    this.subtitle = 'Search • Discover • Build',
  });

  /// Open width, in px.
  static const double expandedWidth = 248;

  /// Folded width, in px.
  static const double collapsedWidth = 84;

  /// Identifies the rail for the sliding pill (see [ClayNavList.rail]).
  final String rail;

  /// Active row, or -1 when the route is not a nav destination.
  final int selectedIndex;

  final List<ClayNavLink> links;
  final VoidCallback onLogout;
  final String subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final width = collapsed ? collapsedWidth : expandedWidth;
    final duration = motionDuration(context, CScholarDurations.normal);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AnimatedContainer(
        duration: duration,
        curve: CScholarCurves.standard,
        width: width,
        child: ClaySurface(
          radius: CScholarRadius.xxl,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              // Brand block: the full lock-up while open, the mark alone when
              // folded. FittedBox inside CScholarLogo keeps the wordmark from
              // overflowing while the card narrows.
              AnimatedPadding(
                duration: duration,
                curve: CScholarCurves.standard,
                padding: EdgeInsets.fromLTRB(
                  collapsed ? 14 : 20,
                  22,
                  collapsed ? 14 : 20,
                  6,
                ),
                child: AnimatedSwitcher(
                  duration: motionDuration(context, CScholarDurations.fast),
                  switchInCurve: CScholarCurves.standard,
                  switchOutCurve: CScholarCurves.exit,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.center,
                    children: [...previous, ?current],
                  ),
                  child: collapsed
                      ? const Center(
                          key: ValueKey('mark'),
                          child: CScholarLogo(iconSize: 34, showText: false),
                        )
                      : CScholarLogo(
                          key: const ValueKey('lockup'),
                          iconSize: 34,
                          subtitle: subtitle,
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: collapsed ? 8 : 12),
                  children: [
                    ClayNavList(
                      rail: rail,
                      selectedIndex: selectedIndex,
                      links: links,
                      collapsed: collapsed,
                    ),
                  ],
                ),
              ),
              // Footer: fold control then sign-out, on the same hairline the
              // rail has always used to separate its actions from its routes.
              Container(
                padding: EdgeInsets.fromLTRB(
                  collapsed ? 8 : 12,
                  10,
                  collapsed ? 8 : 12,
                  12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: CScholarMaterial.rim, width: 1),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SidebarAction(
                      key: const ValueKey('sidebar-collapse'),
                      icon: collapsed
                          ? Icons.keyboard_double_arrow_right
                          : Icons.keyboard_double_arrow_left,
                      label: collapsed ? 'Expand' : 'Collapse',
                      tooltip: collapsed
                          ? 'Expand sidebar'
                          : 'Collapse sidebar',
                      collapsed: collapsed,
                      onTap: () =>
                          ref.read(sidebarCollapsedProvider.notifier).toggle(),
                    ),
                    const SizedBox(height: 2),
                    _SidebarAction(
                      key: const ValueKey('sidebar-logout'),
                      icon: Icons.logout,
                      label: 'Log Out',
                      tooltip: 'Log Out',
                      collapsed: collapsed,
                      onTap: onLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One footer action, rendered like a nav row: glyph + label while open, a
/// centred glyph with a tooltip when folded. Focusable, Enter/Space activates.
class _SidebarAction extends StatefulWidget {
  const _SidebarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.collapsed,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  State<_SidebarAction> createState() => _SidebarActionState();
}

class _SidebarActionState extends State<_SidebarAction> {
  final FocusNode _node = FocusNode();

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      widget.onTap();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final foreground = CScholarColors.textSecondary;
    final glyph = Icon(widget.icon, size: 20, color: foreground);

    final body = SizedBox(
      height: ClayNavList.rowHeight,
      child: AnimatedSwitcher(
        duration: motionDuration(context, CScholarDurations.fast),
        switchInCurve: CScholarCurves.standard,
        switchOutCurve: CScholarCurves.exit,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          children: [...previous, ?current],
        ),
        child: widget.collapsed
            ? Center(key: const ValueKey('collapsed'), child: glyph)
            : Padding(
                key: const ValueKey('expanded'),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    glyph,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CScholarTextStyles.body(
                          13,
                          FontWeight.w500,
                          foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );

    Widget row = PressableSurface(
      semanticLabel: widget.tooltip,
      radius: ClayNavList.radius,
      sink: 1.5,
      scale: 0.99,
      onTap: () {
        _node.requestFocus();
        widget.onTap();
      },
      child: body,
    );

    if (widget.collapsed) {
      row = Tooltip(
        message: widget.tooltip,
        excludeFromSemantics: true,
        child: row,
      );
    }

    return Focus(focusNode: _node, onKeyEvent: _onKey, child: row);
  }
}
