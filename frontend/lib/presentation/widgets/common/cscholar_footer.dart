import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/presentation/widgets/common/csu_mark.dart';

/// The one CEIT identity footer.
///
/// Two surfaces, one sentence: content pages get the full lockup with a top
/// hairline, the auth screens get the compact form floating under the card.
/// Before this, login said "Caraga State University · CEIT Campus Portal"
/// while every student page said "College of Engineering and Information
/// Technology • Caraga State University" — two different product names at the
/// two ends of the same flow. The copy and the lockup now live here so they
/// cannot drift again.
class CScholarFooter extends StatelessWidget {
  /// Single-line lockup with no rule, for a floating auth card.
  final bool compact;

  /// Optional spacing override. Content pages keep [compact] false and take the
  /// standard 32px gap above the rule.
  final EdgeInsetsGeometry? margin;

  const CScholarFooter({super.key, this.compact = false, this.margin});

  static const String _affiliation =
      'College of Engineering and Information Technology · '
      'Caraga State University';

  @override
  Widget build(BuildContext context) {
    final copy = Text(
      _affiliation,
      maxLines: compact ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: CScholarTextStyles.body(
        compact ? 11 : 11.5,
        FontWeight.w400,
        CScholarColors.textMuted,
      ),
    );

    if (compact) {
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const CSUMark(size: 18),
            const SizedBox(width: 8),
            Flexible(child: copy),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: margin ?? const EdgeInsets.only(top: 32),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: CScholarMaterial.rim)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [const CSUIdentity(), copy],
          ),
        ),
      ),
    );
  }
}
