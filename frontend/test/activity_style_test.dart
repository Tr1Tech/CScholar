import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/presentation/widgets/common/activity_style.dart';

/// The admin dashboard, Activity & Logs, and faculty dashboard all read this
/// one mapping. These assertions lock the two rules the owner called out:
/// edits are lilac with the edit note, removals are red with the trash.
void main() {
  test('edits and resubmissions use the lilac edit note', () {
    for (final style in [
      activityStyleFor(kind: 'update', type: 'Thesis updated'),
      activityStyleFor(kind: 'resubmission', type: 'Thesis resubmitted'),
      activityStyleFor(type: 'Thesis edited'),
    ]) {
      expect(style.icon, Icons.edit_note_outlined);
      expect(style.background, CScholarColors.violetTint);
      expect(style.tint, CScholarColors.violetInk);
    }
  });

  test('deletions and purges use the red trash', () {
    for (final style in [
      activityStyleFor(kind: 'removal', type: 'Thesis purged'),
      activityStyleFor(type: 'Thesis deleted'),
      activityStyleFor(type: 'Submission purged'),
    ]) {
      expect(style.icon, Icons.delete_outline);
      expect(style.background, CScholarColors.errorLight);
      expect(style.tint, CScholarColors.error);
    }
  });

  test('archiving is neutral, not a deletion', () {
    final style = activityStyleFor(type: 'Review: archived');
    expect(style.icon, Icons.inventory_2_outlined);
    expect(style.tint, CScholarColors.textMuted);
  });

  test('reviews, imports, and new submissions keep their existing icons', () {
    final review = activityStyleFor(kind: 'review', type: 'Review: approved');
    expect(review.icon, Icons.verified_outlined);
    expect(review.tint, CScholarColors.primaryGreen);

    final import = activityStyleFor(kind: 'import', type: 'Import completed');
    expect(import.icon, Icons.upload_file_outlined);
    expect(import.tint, CScholarColors.violetInk);

    final submission = activityStyleFor(
      kind: 'submission',
      type: 'New thesis added',
    );
    expect(submission.icon, Icons.add_circle_outline);
    expect(submission.tint, CScholarColors.primaryGreen);
  });

  test('security actions translate into the same event kinds', () {
    expect(auditActivityKind('thesis_updated'), 'update');
    expect(auditActivityKind('user_updated'), 'update');
    expect(auditActivityKind('thesis_purged'), 'removal');
    expect(auditActivityKind('program_deleted'), 'removal');
    expect(auditActivityKind('thesis_status_changed'), 'review');
    expect(auditActivityKind('thesis_bulk_status'), 'review');
    expect(auditActivityKind('thesis_resubmitted'), 'resubmission');
    expect(auditActivityKind('login_failed'), 'security_failed');
    expect(auditActivityKind('login_success'), 'security');
    expect(auditActivityKind('user_created'), 'user');
    expect(auditActivityKind('thesis_created'), 'submission');
    expect(auditActivityKind('import_started'), 'import');
  });

  test('the security tab shares the edit and delete visuals', () {
    final removed = activityStyleFor(
      kind: auditActivityKind('thesis_purged'),
      type: 'thesis_purged',
    );
    expect(removed.icon, Icons.delete_outline);
    expect(removed.tint, CScholarColors.error);

    final edited = activityStyleFor(
      kind: auditActivityKind('thesis_updated'),
      type: 'thesis_updated',
    );
    expect(edited.icon, Icons.edit_note_outlined);
    expect(edited.tint, CScholarColors.violetInk);

    final failed = activityStyleFor(
      kind: auditActivityKind('login_failed'),
      type: 'login_failed',
    );
    expect(failed.icon, Icons.gpp_bad_outlined);
    expect(failed.tint, CScholarColors.error);
  });
}
