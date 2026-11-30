import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/common/thesis_form_kit.dart';
import 'package:frontend/presentation/widgets/material/clay_objects.dart';
import 'package:frontend/presentation/widgets/material/glass_panel.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';

/// One centered dialog for every long list on the thesis form: authors,
/// advisers, and categories.
///
/// This is the Phase 6 reference dialog (`docs/prototypes/phase6_thesis_form_final.html`):
/// a title and one-line subtitle, a search row, an optional program filter, a
/// list of avatar rows with a check or radio, a footer count, Cancel, and one
/// primary action. The directory never renders as an inline wall of chips;
/// the form shows only what is selected, and this dialog is where you change
/// it.
class SelectionOption {
  const SelectionOption({
    required this.id,
    required this.label,
    this.subtitle,
    this.groups = const [],
  });

  final int id;
  final String label;

  /// Second line under the name, already assembled by the caller
  /// (for example "BSIT · 3 studies").
  final String? subtitle;

  /// Filter buckets this option belongs to (an author's program codes). An
  /// option may belong to more than one; the filter row appears only when at
  /// least one option carries a bucket.
  final List<String> groups;
}

/// Opens the picker. Returns the new selection, or null when cancelled.
Future<Set<int>?> showSelectionDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  String? searchHint,
  required List<SelectionOption> options,
  Set<int>? selected,
  bool multiSelect = true,
  double maxWidth = 520,
  double height = 560,
  String? applyNoun,
  String? emptyTitle,
}) {
  return showClayDialog<Set<int>>(
    context: context,
    builder: (ctx) => _SelectionDialog(
      title: title,
      subtitle: subtitle,
      searchHint: searchHint,
      options: options,
      selected: selected ?? const <int>{},
      multiSelect: multiSelect,
      maxWidth: maxWidth,
      height: height,
      applyNoun: applyNoun,
      emptyTitle: emptyTitle,
    ),
  );
}

class _SelectionDialog extends StatefulWidget {
  const _SelectionDialog({
    required this.title,
    required this.subtitle,
    required this.searchHint,
    required this.options,
    required this.selected,
    required this.multiSelect,
    required this.maxWidth,
    required this.height,
    this.applyNoun,
    this.emptyTitle,
  });

  final String title;
  final String? subtitle;
  final String? searchHint;
  final List<SelectionOption> options;
  final Set<int> selected;
  final bool multiSelect;
  final double maxWidth;
  final double height;
  final String? applyNoun;
  final String? emptyTitle;

  @override
  State<_SelectionDialog> createState() => _SelectionDialogState();
}

class _SelectionDialogState extends State<_SelectionDialog> {
  late Set<int> _draft = {...widget.selected};
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _group;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> get _groups {
    final groups = <String>{
      for (final option in widget.options) ...option.groups,
    }.toList()..sort();
    return groups;
  }

  List<SelectionOption> get _visible {
    final query = _query.trim().toLowerCase();
    return widget.options.where((option) {
      final matchesQuery =
          query.isEmpty || option.label.toLowerCase().contains(query);
      final matchesGroup = _group == null || option.groups.contains(_group);
      return matchesQuery && matchesGroup;
    }).toList();
  }

  void _toggle(int id) {
    setState(() {
      if (widget.multiSelect) {
        if (!_draft.remove(id)) _draft.add(id);
      } else {
        _draft = {id};
      }
    });
  }

  String _applyLabel() {
    final noun = widget.applyNoun;
    if (!widget.multiSelect) {
      return noun == null ? 'Use selection' : 'Use $noun';
    }
    final n = _draft.length;
    if (noun == null) return n == 0 ? 'Apply' : 'Apply ($n)';
    return 'Add $n $noun${n == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final visible = _visible;
    final canApply = widget.multiSelect || _draft.isNotEmpty;
    // The reference dialog is 640/580/480 tall. A short window shrinks it
    // rather than clipping the footer.
    final height = math.min(
      widget.height,
      math.max(320.0, MediaQuery.sizeOf(context).height - 120),
    );

    return GlassDialog(
      maxWidth: widget.maxWidth,
      padding: EdgeInsets.zero,
      content: SizedBox(
        width: widget.maxWidth,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: CScholarTextStyles.heading(
                            19,
                            FontWeight.w800,
                            CScholarColors.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle ?? '${_draft.length} selected',
                          style: CScholarTextStyles.body(
                            11.5,
                            FontWeight.w400,
                            CScholarColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  _CloseButton(onTap: () => Navigator.pop(context)),
                ],
              ),
            ),
            if (widget.searchHint != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: _SearchBox(
                  controller: _searchCtrl,
                  hint: widget.searchHint!,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            if (groups.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ClayChip(
                        flat: true,
                        label: 'All (${widget.options.length})',
                        selected: _group == null,
                        onTap: () => setState(() => _group = null),
                      ),
                      for (final group in groups) ...[
                        const SizedBox(width: 6),
                        ClayChip(
                          flat: true,
                          label:
                              '$group (${widget.options.where((o) => o.groups.contains(group)).length})',
                          selected: _group == group,
                          onTap: () => setState(
                            () => _group = _group == group ? null : group,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: CScholarMaterial.rim)),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: visible.isEmpty
                      ? SingleChildScrollView(
                          child: _EmptyList(
                            title: widget.emptyTitle ?? 'Nothing matches',
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                          itemCount: visible.length,
                          itemBuilder: (context, index) =>
                              _optionRow(visible[index]),
                        ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: CScholarMaterial.rim)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text.rich(
                    TextSpan(
                      style: CScholarTextStyles.body(
                        11.5,
                        FontWeight.w400,
                        CScholarColors.textSecondary,
                      ),
                      children: [
                        TextSpan(
                          text: '${_draft.length}',
                          style: CScholarTextStyles.body(
                            11.5,
                            FontWeight.w700,
                            CScholarColors.textPrimary,
                          ),
                        ),
                        const TextSpan(text: ' selected'),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ThesisQuietButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 6),
                      NeumorphButton(
                        compact: true,
                        flat: true,
                        label: _applyLabel(),
                        onPressed: canApply
                            ? () => Navigator.pop(context, _draft)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionRow(SelectionOption option) {
    final on = _draft.contains(option.id);
    final subtitle = option.subtitle;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => _toggle(option.id),
            borderRadius: BorderRadius.circular(12),
            hoverColor: CScholarMaterial.clayDeep,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: on
                    ? CScholarColors.primaryGreenLight
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  widget.multiSelect ? _CheckMark(on: on) : _RadioMark(on: on),
                  const SizedBox(width: 11),
                  _RowAvatar(label: option.label, on: on),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CScholarTextStyles.body(
                            12.5,
                            FontWeight.w600,
                            CScholarColors.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CScholarTextStyles.body(
                              10.5,
                              FontWeight.w400,
                              CScholarColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Close dialog',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          hoverColor: CScholarMaterial.clayDeep,
          // tile-exempt: the dialog close affordance, a round 32px hit target
          // rather than a moulded icon tile.
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: CScholarMaterial.rim),
            ),
            child: Icon(
              Icons.close_rounded,
              size: 15,
              color: CScholarColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatefulWidget {
  const _SearchBox({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (mounted) setState(() => _focused = _focus.hasFocus);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: CScholarMotion.micro,
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _focused ? CScholarColors.surface : CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _focused
              ? CScholarColors.primaryGreenHover
              : Colors.transparent,
        ),
        boxShadow: _focused
            ? [
                BoxShadow(
                  color: CScholarColors.primaryGreen.withValues(alpha: 0.16),
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 15, color: CScholarColors.textSecondary),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              onChanged: widget.onChanged,
              style: CScholarTextStyles.body(
                13,
                FontWeight.w400,
                CScholarColors.textPrimary,
              ),
              cursorColor: CScholarColors.primaryGreen,
              decoration: InputDecoration.collapsed(
                hintText: widget.hint,
                hintStyle: CScholarTextStyles.body(
                  13,
                  FontWeight.w400,
                  CScholarColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckMark extends StatelessWidget {
  const _CheckMark({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: on ? CScholarColors.primaryGreen : CScholarColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: on ? CScholarColors.primaryGreen : CScholarMaterial.rim,
          width: 1.5,
        ),
      ),
      child: on
          ? const Icon(Icons.check_rounded, size: 11, color: Colors.white)
          : null,
    );
  }
}

class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: CScholarColors.surface,
        border: Border.all(
          color: on ? CScholarColors.primaryGreen : CScholarMaterial.rim,
          width: 1.5,
        ),
      ),
      child: Center(
        child: AnimatedContainer(
          duration: CScholarMotion.micro,
          width: on ? 8 : 0,
          height: on ? 8 : 0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: CScholarColors.primaryGreen,
          ),
        ),
      ),
    );
  }
}

class _RowAvatar extends StatelessWidget {
  const _RowAvatar({required this.label, required this.on});

  final String label;
  final bool on;

  @override
  Widget build(BuildContext context) {
    // tile-exempt: a person avatar disc, not an icon tile.
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: CScholarColors.surface,
        border: Border.all(
          color: on ? Colors.transparent : CScholarMaterial.rim,
        ),
      ),
      child: Text(
        _initials(label),
        style: CScholarTextStyles.body(
          10,
          FontWeight.w800,
          on ? CScholarColors.primaryGreen : CScholarColors.textSecondary,
        ),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 44),
      child: Column(
        children: [
          // tile-exempt: the empty-state glyph tile inside a dialog body.
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: CScholarMaterial.clayDeep,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.search_off,
              size: 20,
              color: CScholarColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: CScholarTextStyles.heading(
              14,
              FontWeight.w700,
              CScholarColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Try another spelling, or clear the filter.',
            textAlign: TextAlign.center,
            style: CScholarTextStyles.body(
              11.5,
              FontWeight.w400,
              CScholarColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

String _initials(String value) {
  final base = value.split(',').first.trim();
  final parts = base
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  String first(String text) => text.substring(0, 1).toUpperCase();
  if (parts.length == 1) return first(parts.first);
  return first(parts.first) + first(parts.last);
}

/// The form-side surface for a dialog-backed list.
///
/// Empty: one trigger row that opens the dialog. Filled: a few name chips
/// with an avatar and a remove glyph, a dashed "+N more" chip, and the edit
/// affordance on the trailing edge. The full directory only ever exists inside
/// [showSelectionDialog].
class SelectionField extends StatelessWidget {
  const SelectionField({
    super.key,
    required this.values,
    required this.emptyLabel,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.onRemove,
    this.maxChips = 3,
  });

  final List<String> values;
  final String emptyLabel;
  final IconData icon;
  final VoidCallback onTap;
  final String? subtitle;
  final void Function(String value)? onRemove;
  final int maxChips;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: CScholarMaterial.clayDeep,
          borderRadius: BorderRadius.circular(CScholarRadius.lg),
          border: Border.all(color: CScholarMaterial.rim),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(CScholarRadius.lg),
            hoverColor: CScholarColors.surface,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(icon, size: 15, color: CScholarColors.textSecondary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      emptyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CScholarTextStyles.body(
                        12.5,
                        FontWeight.w400,
                        CScholarColors.textSecondary,
                      ),
                    ),
                  ),
                  if (subtitle != null) ...[
                    Text(
                      subtitle!,
                      style: CScholarTextStyles.body(
                        10.5,
                        FontWeight.w400,
                        CScholarColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(
                    Icons.chevron_right,
                    size: 14,
                    color: CScholarColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final shown = values.take(maxChips).toList();
    final rest = values.length - shown.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(
        color: CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.lg),
        border: Border.all(color: CScholarMaterial.rim),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final value in shown)
                  _PersonChip(
                    label: value,
                    onRemove: onRemove == null ? null : () => onRemove!(value),
                  ),
                if (rest > 0) _MoreChip(label: '+$rest more', onTap: onTap),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _EditChip(onTap: onTap),
        ],
      ),
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({required this.label, this.onRemove});

  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.only(left: 4, right: 4),
      decoration: BoxDecoration(
        color: CScholarColors.surface,
        borderRadius: BorderRadius.circular(CScholarRadius.full),
        border: Border.all(color: CScholarMaterial.rim),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CScholarMaterial.clayDeep,
            ),
            child: Text(
              _initials(label),
              style: CScholarTextStyles.body(
                9,
                FontWeight.w800,
                CScholarColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CScholarTextStyles.body(
                11.5,
                FontWeight.w600,
                CScholarColors.textPrimary,
              ),
            ),
          ),
          if (onRemove != null)
            Semantics(
              button: true,
              label: 'Remove $label',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onRemove,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: Icon(
                      Icons.close_rounded,
                      size: 10,
                      color: CScholarColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPillPainter(color: CScholarMaterial.rim),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            // widthFactor 1: the chip hugs its label. Without it the Center
            // expands to the Wrap's full line, which wraps the chip onto a
            // line of its own and stretches it edge to edge.
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: CScholarTextStyles.body(
                  11,
                  FontWeight.w700,
                  CScholarColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedPillPainter extends CustomPainter {
  const _DashedPillPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect);
    const dash = 4.0;
    const gap = 3.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPillPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _EditChip extends StatelessWidget {
  const _EditChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Edit selection',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          hoverColor: CScholarMaterial.clayDeep,
          // tile-exempt: the 32px edit affordance beside the chips.
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              Icons.edit_outlined,
              size: 15,
              color: CScholarColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// The adviser field. Admin gets a searchable single-select dialog; a faculty
/// record is always advised by the signed-in account, so the same surface is
/// locked and explains itself instead of pretending to be editable.
class AdviserField extends StatelessWidget {
  const AdviserField({
    super.key,
    required this.name,
    required this.subtitle,
    this.locked = false,
    this.onTap,
  });

  final String? name;
  final String subtitle;
  final bool locked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.lg),
        border: Border.all(color: CScholarMaterial.rim),
      ),
      child: Row(
        children: [
          // tile-exempt: the adviser avatar disc, not an icon tile.
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CScholarColors.surface,
              border: Border.all(color: CScholarMaterial.rim),
            ),
            child: Text(
              name == null ? '?' : _initials(name!),
              style: CScholarTextStyles.body(
                9.5,
                FontWeight.w800,
                CScholarColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name ?? 'Select adviser',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CScholarTextStyles.body(
                    12.5,
                    FontWeight.w600,
                    CScholarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CScholarTextStyles.body(
                    10.5,
                    FontWeight.w400,
                    CScholarColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            locked ? Icons.lock_outline : Icons.chevron_right,
            size: locked ? 15 : 14,
            color: CScholarColors.textSecondary,
          ),
        ],
      ),
    );

    if (locked || onTap == null) return body;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CScholarRadius.lg),
        hoverColor: CScholarColors.surface,
        child: body,
      ),
    );
  }
}
