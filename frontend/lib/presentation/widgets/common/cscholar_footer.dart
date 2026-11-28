import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';

/// The one CEIT identity footer.
///
/// One line, one mark, every surface: the auth card and the bottom of every
/// student page render this exact widget, so the affiliation can never say two
/// different things at the two ends of the same flow.
///
/// The campus is CSUCC — Caraga State University Cabadbaran Campus — not the
/// main CSU campus. The acronym is used here because the full campus name does
/// not fit on one line next to the mark at phone widths.
///
/// The lockup is deliberately the compact one that sits under the login card —
/// a 14px brand-green mortarboard and the campus line. An earlier full variant
/// repeated the university name above a second, longer sentence and drew a top
/// hairline; on a scrolling page that read as a second header rather than a
/// closing mark, so the compact form is now the only form.
class CScholarFooter extends StatelessWidget {
  /// Spacing above the line. Content pages keep the default 32px tail; the
  /// auth shells pass [EdgeInsets.zero] because their card already spaces it.
  final EdgeInsetsGeometry? margin;

  const CScholarFooter({super.key, this.margin});

  static const String _affiliation = 'CSUCC · CEIT Campus Portal';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? const EdgeInsets.only(top: 32),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // The sentence already names the university, so the glyph is
          // decoration and must not become a second stop for a screen reader.
          ExcludeSemantics(
            child: Icon(
              Icons.school,
              size: 14,
              color: CScholarColors.primaryGreen,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              _affiliation,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: CScholarTextStyles.body(
                11.5,
                FontWeight.w500,
                CScholarColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
