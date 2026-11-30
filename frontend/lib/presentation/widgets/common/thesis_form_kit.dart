import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';

/// The thesis form's shared skeleton, used by the admin and faculty screens.
///
/// It follows the Phase 6 reference (`docs/prototypes/phase6_thesis_form_final.html`):
/// a sectioned sheet, uppercase field labels with the required asterisk in the
/// coral ink, small right-aligned notes, and one action row at the bottom.
/// Everything here is one implementation shared by both roles; a role may only
/// change the copy and the primary action.

/// One section of the sheet: a rule above (except the first), a compact head
/// with an optional right-aligned count, then the fields.
class ThesisFormSection extends StatelessWidget {
  const ThesisFormSection({
    super.key,
    required this.title,
    required this.children,
    this.meta,
    this.first = false,
    this.spacing = 15,
  });

  final String title;
  final String? meta;
  final bool first;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: first ? 0 : 18),
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: CScholarMaterial.rim)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: CScholarTextStyles.body(
                    11.5,
                    FontWeight.w800,
                    CScholarColors.textPrimary,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              if (meta != null) ...[
                const SizedBox(width: 12),
                Text(
                  meta!,
                  style: CScholarTextStyles.body(
                    10.5,
                    FontWeight.w400,
                    CScholarColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 13),
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) SizedBox(height: spacing),
          ],
        ],
      ),
    );
  }
}

/// Uppercase field label: required asterisk in coral, an optional note pinned
/// to the trailing edge ("choose all that apply", "up to 50 MB").
class ThesisFormLabel extends StatelessWidget {
  const ThesisFormLabel({
    super.key,
    required this.text,
    this.required = false,
    this.note,
  });

  final String text;
  final bool required;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text.toUpperCase(),
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.textSecondary,
              letterSpacing: 0.9,
            ),
          ),
        ),
        if (required)
          Text(
            ' *',
            style: CScholarTextStyles.body(
              13,
              FontWeight.w700,
              CScholarColors.error,
            ),
          ),
      ],
    );

    if (note == null) return label;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        label,
        Text(
          note!,
          style: CScholarTextStyles.body(
            10.5,
            FontWeight.w500,
            CScholarColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Small helper line under a field.
class ThesisFormHint extends StatelessWidget {
  const ThesisFormHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: CScholarTextStyles.body(
          11,
          FontWeight.w400,
          CScholarColors.textSecondary,
          height: 1.5,
        ),
      ),
    );
  }
}

/// The manuscript row: a coral file tile, the name and size, and one ghost
/// action. Empty, it reads as a single "Choose PDF" row instead of a large
/// drop zone.
class ThesisFileField extends StatelessWidget {
  const ThesisFileField({
    super.key,
    this.fileName,
    this.fileMeta,
    this.uploading = false,
    this.onPick,
    this.emptyLabel = 'Choose PDF',
    this.actionLabel = 'Replace',
  });

  final String? fileName;
  final String? fileMeta;
  final bool uploading;
  final VoidCallback? onPick;
  final String emptyLabel;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final hasFile = fileName != null && !uploading;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 38,
            decoration: BoxDecoration(
              color: CScholarColors.errorLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.description_outlined,
              size: 17,
              color: CScholarColors.error,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  uploading
                      ? 'Uploading PDF…'
                      : (hasFile ? fileName! : 'No manuscript attached'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CScholarTextStyles.body(
                    12,
                    FontWeight.w700,
                    CScholarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  uploading
                      ? 'Please wait'
                      : (hasFile
                            ? (fileMeta ?? 'File attached')
                            : 'PDF up to 50 MB'),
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
          const SizedBox(width: 10),
          if (uploading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Flexible(
              child: _GhostButton(
                label: hasFile ? actionLabel : emptyLabel,
                onPressed: onPick,
              ),
            ),
        ],
      ),
    );
  }
}

/// Label, field, and an optional helper line: the prototype's `.field`.
class ThesisFormField extends StatelessWidget {
  const ThesisFormField({
    super.key,
    required this.label,
    required this.child,
    this.hint,
  });

  final Widget label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label,
        const SizedBox(height: 6),
        child,
        if (hint != null) ThesisFormHint(hint!),
      ],
    );
  }
}

/// Two fields side by side on a desktop form, stacked when the window is too
/// narrow for two comfortable columns.
class ThesisFormTwoUp extends StatelessWidget {
  const ThesisFormTwoUp(this.first, this.second, {super.key});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 15), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

/// "* required" note pinned to the trailing edge of a page head.
class ThesisRequiredNote extends StatelessWidget {
  const ThesisRequiredNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '*',
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.error,
            ),
          ),
          TextSpan(
            text: ' required',
            style: CScholarTextStyles.body(
              11,
              FontWeight.w400,
              CScholarColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom action row of the sheet: the draft note on the left, the actions on
/// the right, separated from the fields by the same rule as a section.
class ThesisFormActions extends StatelessWidget {
  const ThesisFormActions({
    super.key,
    required this.note,
    required this.children,
  });

  final String note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.only(top: 18),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: CScholarMaterial.rim)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Text(
            note,
            style: CScholarTextStyles.body(
              11,
              FontWeight.w400,
              CScholarColors.textSecondary,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: children,
          ),
        ],
      ),
    );
  }
}

/// Quiet text action (Cancel): no border, no fill, muted until hovered.
class ThesisQuietButton extends StatelessWidget {
  const ThesisQuietButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: CScholarColors.textSecondary,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const StadiumBorder(),
        textStyle: CScholarTextStyles.body(
          12,
          FontWeight.w700,
          CScholarColors.textSecondary,
        ),
      ),
      child: Text(label),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: CScholarColors.surface,
        foregroundColor: CScholarColors.textPrimary,
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        side: BorderSide(color: CScholarMaterial.rim),
        shape: const StadiumBorder(),
        textStyle: CScholarTextStyles.body(
          10.5,
          FontWeight.w700,
          CScholarColors.textPrimary,
        ),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
