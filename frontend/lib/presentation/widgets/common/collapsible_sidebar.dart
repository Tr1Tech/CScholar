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
              // Brand block: one line, with the fold control beside the
              // wordmark while open; the mark alone with the control beneath
              // it when folded, so the rail still has a way back without
              // hiding the toggle behind hover.
              AnimatedPadding(
                duration: duration,
                curve: CScholarCurves.standard,
                padding: EdgeInsets.fromLTRB(
                  collapsed ? 8 : 20,
                  18,
                  collapsed ? 8 : 12,
                  4,
                ),
                child: collapsed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CScholarLogo(iconSize: 34, showText: false),
                          const SizedBox(height: 2),
                          _FoldButton(
                            key: const ValueKey('sidebar-collapse'),
                            expanded: false,
                            onTap: () => ref
                                .read(sidebarCollapsedProvider.notifier)
                                .toggle(),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const Expanded(
                            child: CScholarLogo(
                              iconSize: 34,
                              showSubtitle: false,
                            ),
                          ),
                          _FoldButton(
                            key: const ValueKey('sidebar-collapse'),
                            expanded: true,
                            onTap: () => ref
                                .read(sidebarCollapsedProvider.notifier)
                                .toggle(),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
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
              // Footer: the sign-out row on the same hairline the rail has
              // always used to separate its actions from its routes.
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
                child: _SidebarAction(
                  key: const ValueKey('sidebar-logout'),
                  icon: Icons.logout,
                  label: 'Log Out',
                  tooltip: 'Log Out',
                  collapsed: collapsed,
                  onTap: onLogout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon-only fold control that sits in the brand row (and under the mark when
/// folded). Bare glyph at rest, a soft wash on hover — no fill plate, no shift.
class _FoldButton extends StatefulWidget {
  const _FoldButton({super.key, required this.expanded, required this.onTap});

  /// True while the rail is open: flips the tooltip and the accessible name.
  final bool expanded;
  final VoidCallback onTap;

  @override
  State<_FoldButton> createState() => _FoldButtonState();
}

class _FoldButtonState extends State<_FoldButton> {
  final FocusNode _node = FocusNode();
  bool _hover = false;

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
    final tooltip = widget.expanded ? 'Collapse sidebar' : 'Expand sidebar';
    final color = _hover
        ? CScholarColors.primaryGreen
        : CScholarColors.textSecondary;

    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Focus(
        focusNode: _node,
        onKeyEvent: _onKey,
        child: Semantics(
          button: true,
          label: tooltip,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _node.requestFocus();
                widget.onTap();
              },
              child: AnimatedContainer(
                duration: motionDuration(context, CScholarDurations.fast),
                curve: CScholarCurves.standard,
                width: CScholarTapTarget.minimum,
                height: CScholarTapTarget.minimum,
                decoration: BoxDecoration(
                  // Hover answers with a colour wash only: the control must
                  // not move under the pointer (MOT-5).
                  color: _hover
                      ? CScholarColors.primaryGreenVeryLight
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(ClayNavList.radius),
                ),
                child: Center(
                  child: Icon(
                    // The agreed fold glyph: a double chevron pointing the
                    // way the rail will travel.
                    widget.expanded
                        ? Icons.keyboard_double_arrow_left
                        : Icons.keyboard_double_arrow_right,
                    size: 22,
                    color: color,
                  ),
                ),
              ),
            ),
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
