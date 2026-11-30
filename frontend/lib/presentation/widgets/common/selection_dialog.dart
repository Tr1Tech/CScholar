import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/clay_objects.dart';
import 'package:frontend/presentation/widgets/material/glass_panel.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/presentation/widgets/material/neumorph_field.dart';

/// One centered dialog for every long list on the thesis form: authors,
/// advisers, and categories.
///
/// The pattern is deliberately small: a title, a search box, an optional
/// program filter, a checkbox (multi) or radio (single) list, a live count, and
/// one apply action. The directory never renders as an inline wall of chips;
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
  required String searchHint,
  required List<SelectionOption> options,
  Set<int>? selected,
  bool multiSelect = true,
  double maxWidth = 520,
  String? applyNoun,
  String? emptyTitle,
}) {
  return showClayDialog<Set<int>>(
    context: context,
    builder: (ctx) => _SelectionDialog(
      title: title,
      searchHint: searchHint,
      options: options,
      selected: selected ?? const <int>{},
      multiSelect: multiSelect,
      maxWidth: maxWidth,
      applyNoun: applyNoun,
      emptyTitle: emptyTitle,
    ),
  );
}

class _SelectionDialog extends StatefulWidget {
  const _SelectionDialog({
    required this.title,
    required this.searchHint,
    required this.options,
    required this.selected,
    required this.multiSelect,
    required this.maxWidth,
    this.applyNoun,
    this.emptyTitle,
  });

  final String title;
  final String searchHint;
  final List<SelectionOption> options;
  final Set<int> selected;
  final bool multiSelect;
  final double maxWidth;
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
    if (!widget.multiSelect) return 'Use this ${noun ?? 'selection'}';
    final n = _draft.length;
    if (noun == null) return n == 0 ? 'Apply' : 'Apply ($n)';
    return 'Add $n $noun${n == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    // The list takes a share of the window instead of a fixed height, so the
    // dialog still fits a short browser window and a 200% text scale.
    final listHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(
      160.0,
      340.0,
    );
    final visible = _visible;
    final canApply = widget.multiSelect || _draft.isNotEmpty;

    return GlassDialog(
      maxWidth: widget.maxWidth,
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              style: CScholarTextStyles.heading(
                16,
                FontWeight.w700,
                CScholarColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${_draft.length} selected',
            style: CScholarTextStyles.body(
              11.5,
              FontWeight.w600,
              CScholarColors.textMuted,
            ),
          ),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NeumorphField(
            controller: _searchCtrl,
            hintText: widget.searchHint,
            prefixIcon: Icons.search,
            onChanged: (value) => setState(() => _query = value),
          ),
          if (groups.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ClayChip(
                  label: 'All (${widget.options.length})',
                  selected: _group == null,
                  onTap: () => setState(() => _group = null),
                ),
                for (final group in groups)
                  ClayChip(
                    label:
                        '$group (${widget.options.where((o) => o.groups.contains(group)).length})',
                    selected: _group == group,
                    onTap: () =>
                        setState(() => _group = _group == group ? null : group),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: listHeight,
            // Every row is a ListTile under the hood and paints its ink on the
            // nearest Material ancestor. The dialog shell is a DecoratedBox,
            // which would swallow that ink (and assert in debug), so the
            // scroll area seats its own transparent ink surface.
            child: Material(
              type: MaterialType.transparency,
              child: visible.isEmpty
                  ? SingleChildScrollView(
                      child: EmptyState(
                        compact: true,
                        icon: Icons.search_off,
                        title: widget.emptyTitle ?? 'Nothing matches',
                        message: 'Try another spelling, or clear the filter.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final option = visible[index];
                        return _optionRow(option);
                      },
                    ),
            ),
          ),
        ],
      ),
      actions: [
        NeumorphButton(
          onPressed: () => Navigator.pop(context),
          label: 'Cancel',
          gel: false,
        ),
        NeumorphButton(
          onPressed: canApply ? () => Navigator.pop(context, _draft) : null,
          label: _applyLabel(),
        ),
      ],
    );
  }

  Widget _optionRow(SelectionOption option) {
    final on = _draft.contains(option.id);
    final subtitle = option.subtitle;

    if (!widget.multiSelect) {
      return RadioListTile<int>(
        value: option.id,
        // ignore: deprecated_member_use
        groupValue: _draft.isEmpty ? null : _draft.first,
        // ignore: deprecated_member_use
        onChanged: (_) => _toggle(option.id),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          option.label,
          style: CScholarTextStyles.body(
            13,
            FontWeight.w600,
            CScholarColors.textPrimary,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: CScholarTextStyles.body(
                  11.5,
                  FontWeight.w400,
                  CScholarColors.textMuted,
                ),
              ),
      );
    }

    return CheckboxListTile(
      value: on,
      onChanged: (_) => _toggle(option.id),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        option.label,
        style: CScholarTextStyles.body(
          13,
          FontWeight.w600,
          CScholarColors.textPrimary,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: CScholarTextStyles.body(
                11.5,
                FontWeight.w400,
                CScholarColors.textMuted,
              ),
            ),
    );
  }
}

/// The form-side surface for a dialog-backed list.
///
/// Empty: a single trigger row that opens the dialog. Filled: the first few
/// names as removable chips, a "+N more" chip, and an edit affordance. The
/// full directory only ever exists inside [showSelectionDialog].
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
      return Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(CScholarRadius.md),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: CScholarMaterial.clayDeep,
              borderRadius: BorderRadius.circular(CScholarRadius.md),
              border: Border.all(color: CScholarMaterial.rim),
            ),
            child: Row(
              children: [
                Icon(icon, size: 17, color: CScholarColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    emptyLabel,
                    style: CScholarTextStyles.body(
                      12.5,
                      FontWeight.w500,
                      CScholarColors.textMuted,
                    ),
                  ),
                ),
                if (subtitle != null) ...[
                  Text(
                    subtitle!,
                    style: CScholarTextStyles.body(
                      11.5,
                      FontWeight.w400,
                      CScholarColors.textHint,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: CScholarColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final shown = values.take(maxChips).toList();
    final rest = values.length - shown.length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final value in shown)
          ClayChip(
            label: value,
            onRemove: onRemove == null ? null : () => onRemove!(value),
          ),
        if (rest > 0)
          ClayChip(label: '+$rest more', icon: Icons.unfold_more, onTap: onTap),
        ClayChip(label: 'Edit', icon: Icons.edit_outlined, onTap: onTap),
      ],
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

  String get _initials {
    final parts = (name ?? '')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    String first(String value) => value.substring(0, 1).toUpperCase();
    if (parts.length == 1) return first(parts.first);
    return first(parts.first) + first(parts.last);
  }

  @override
  Widget build(BuildContext context) {
    final body = Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: CScholarColors.primaryGreenVeryLight,
          child: Text(
            _initials,
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.primaryGreen,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name ?? 'Select adviser',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CScholarTextStyles.body(
                  13,
                  FontWeight.w600,
                  CScholarColors.textPrimary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CScholarTextStyles.body(
                  11.5,
                  FontWeight.w400,
                  CScholarColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        Icon(
          locked ? Icons.lock_outline : Icons.chevron_right,
          size: locked ? 16 : 18,
          color: CScholarColors.textMuted,
        ),
      ],
    );

    final container = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: locked
            ? CScholarColors.primaryGreenVeryLight
            : CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        border: Border.all(
          color: locked
              ? CScholarColors.primaryGreen.withValues(alpha: 0.25)
              : CScholarMaterial.rim,
        ),
      ),
      child: body,
    );

    if (locked || onTap == null) return container;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        child: container,
      ),
    );
  }
}
