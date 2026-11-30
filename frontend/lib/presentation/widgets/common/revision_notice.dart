import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';

/// The review note a submitter must act on, shown wherever the record is
/// opened. Detail pages and the edit form used to disagree about whether the
/// note existed; this is the one surface both render.
///
/// After the submitter saves, [resubmitted] flips the panel from "returned" to
/// "waiting for review" while keeping the reason visible, so the note never
/// silently disappears.
class RevisionNotice extends StatelessWidget {
  final String notes;
  final bool resubmitted;
  final String? reviewerName;
  final DateTime? returnedAt;

  const RevisionNotice({
    super.key,
    required this.notes,
    this.resubmitted = false,
    this.reviewerName,
    this.returnedAt,
  });

  @override
  Widget build(BuildContext context) {
    final accent = resubmitted
        ? CScholarColors.info
        : CScholarColors.warningFg;
    final background = resubmitted
        ? CScholarColors.infoLight
        : CScholarColors.errorLight;
    final meta = [
      if (reviewerName != null && reviewerName!.trim().isNotEmpty)
        reviewerName!.trim(),
      if (returnedAt != null) _formatDate(returnedAt!),
    ].join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            resubmitted ? Icons.outbox_outlined : Icons.rate_review_outlined,
            size: 18,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resubmitted
                      ? 'RESUBMITTED · WAITING FOR REVIEW'
                      : 'RETURNED FOR REVISION',
                  style: CScholarTextStyles.body(
                    11,
                    FontWeight.w700,
                    accent,
                    letterSpacing: 0.5,
                  ),
                ),
                if (resubmitted) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Your revision is in the admin queue.',
                    style: CScholarTextStyles.body(
                      12,
                      FontWeight.w500,
                      CScholarColors.textSecondary,
                    ),
                  ),
                ],
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: CScholarTextStyles.body(
                      11.5,
                      FontWeight.w400,
                      CScholarColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  notes.trim(),
                  style: CScholarTextStyles.body(
                    13,
                    FontWeight.w500,
                    CScholarColors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}
