import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';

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
/// The manuscript uploader. Empty, it is the full upload box (cloud glyph,
/// helper copy, one Choose PDF action); with a file, the same panel collapses
/// to a file row with its size and a remove control.
class ThesisFileField extends StatelessWidget {
  const ThesisFileField({
    super.key,
    this.fileName,
    this.fileMeta,
    this.uploading = false,
    this.onPick,
    this.onRemove,
  });

  final String? fileName;
  final String? fileMeta;
  final bool uploading;
  final VoidCallback? onPick;

  /// Null hides the remove control (a faculty edit cannot unlink a PDF).
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final hasFile = fileName != null && !uploading;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.lg),
      ),
      child: hasFile
          ? Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: CScholarColors.primaryGreenVeryLight,
                    borderRadius: BorderRadius.circular(CScholarRadius.md),
                  ),
                  child: Icon(
                    Icons.picture_as_pdf,
                    size: 24,
                    color: CScholarColors.primaryGreen,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CScholarTextStyles.body(
                          13,
                          FontWeight.w600,
                          CScholarColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        fileMeta ?? 'File attached',
                        style: CScholarTextStyles.body(
                          11.5,
                          FontWeight.w400,
                          CScholarColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRemove != null)
                  NeumorphIconButton(
                    onPressed: onRemove,
                    icon: Icons.close,
                    size: 36,
                    tooltip: 'Remove PDF',
                  ),
              ],
            )
          : Column(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  size: 36,
                  color: CScholarColors.textHint,
                ),
                const SizedBox(height: 8),
                Text(
                  'Upload PDF manuscript (optional)',
                  style: CScholarTextStyles.body(
                    13,
                    FontWeight.w500,
                    CScholarColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Max 50MB. PDF will be stored and linked to this thesis.',
                  textAlign: TextAlign.center,
                  style: CScholarTextStyles.body(
                    11.5,
                    FontWeight.w400,
                    CScholarColors.textHint,
                  ),
                ),
                const SizedBox(height: 12),
                if (uploading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  NeumorphButton(
                    onPressed: onPick,
                    icon: Icons.upload_file,
                    label: 'Choose PDF',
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
