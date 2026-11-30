import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';

/// One visual identity for an activity event, shared by the admin dashboard,
/// the Activity & Logs feed, and the faculty dashboard.
///
/// The rule is deliberately small:
/// - edited or resubmitted  → edit note on lilac
/// - deleted or purged      → trash on red
/// - archived               → inventory glyph on neutral
/// - review/release          → verified on mint
/// - import                  → upload on lilac
/// - new submission          → add circle on mint
/// - search                  → search on the info tint
///
/// Icons are the ones the app already uses elsewhere (`edit_note_outlined`,
/// `delete_outline`, `verified_outlined`); no new glyphs are introduced.
class ActivityStyle {
  final IconData icon;
  final Color background;
  final Color tint;

  const ActivityStyle({
    required this.icon,
    required this.background,
    required this.tint,
  });
}

/// Translate a security audit action name into the shared event kind. The
/// Activity tab calls the API's `kind`; the Security tab only has the action
/// string, so it goes through the same vocabulary here.
String auditActivityKind(String action) {
  final a = action.toLowerCase();
  if (a.contains('failed')) return 'security_failed';
  if (a.contains('deleted') || a.contains('purged')) return 'removal';
  if (a.contains('resubmitted')) return 'resubmission';
  if (a.contains('updated')) return 'update';
  if (a.contains('status_changed') || a.contains('bulk_status')) {
    return 'review';
  }
  if (a.contains('import')) return 'import';
  if (a.startsWith('user_')) return 'user';
  if (a.contains('login') || a.contains('password')) return 'security';
  if (a.contains('created')) return 'submission';
  return 'security';
}

ActivityStyle activityStyleFor({String? kind, String? type}) {  final k = (kind ?? '').toLowerCase().trim();
  final t = (type ?? '').toLowerCase().trim();

  // A failed sign-in is a security warning, not a deletion.
  if (k == 'security_failed' || t.contains('failed')) {
    return ActivityStyle(
      icon: Icons.gpp_bad_outlined,
      background: CScholarColors.errorLight,
      tint: CScholarColors.error,
    );
  }

  // Removals first: "deleted" is unambiguous and must never inherit the
  // green document icon of an ordinary submission.
  if (k == 'removal' ||
      t.contains('delete') ||
      t.contains('purge') ||
      t.contains('remove')) {
    return ActivityStyle(
      icon: Icons.delete_outline,
      background: CScholarColors.errorLight,
      tint: CScholarColors.error,
    );
  }

  // Archive retires a record without destroying it, so it keeps the neutral
  // inventory glyph instead of the red trash.
  if (t.contains('archive')) {
    return ActivityStyle(
      icon: Icons.inventory_2_outlined,
      background: CScholarMaterial.chipNeutral,
      tint: CScholarColors.textMuted,
    );
  }

  // Edited, revised, or resubmitted: lilac, not the submit green.
  if (k == 'resubmission' ||
      k == 'update' ||
      t.contains('resubmit') ||
      t.contains('update') ||
      t.contains('edit')) {
    return ActivityStyle(
      icon: Icons.edit_note_outlined,
      background: CScholarColors.violetTint,
      tint: CScholarColors.violetInk,
    );
  }

  if (k == 'review' ||
      t.contains('review') ||
      t.contains('approve') ||
      t.contains('publish')) {
    return ActivityStyle(
      icon: Icons.verified_outlined,
      background: CScholarColors.thesisChipBg,
      tint: CScholarColors.primaryGreen,
    );
  }

  if (k == 'import' || t.contains('import')) {
    return ActivityStyle(
      icon: Icons.upload_file_outlined,
      background: CScholarColors.violetTint,
      tint: CScholarColors.violetInk,
    );
  }

  // Account and sign-in events keep their own glyphs; they are not thesis
  // edits, so they must not inherit the lilac edit note.
  if (k == 'user' || t.startsWith('user_') || t.contains('account')) {
    return ActivityStyle(
      icon: Icons.person_outline,
      background: CScholarColors.violetTint,
      tint: CScholarColors.violetInk,
    );
  }

  if (k == 'security' || t.contains('login') || t.contains('password')) {
    return ActivityStyle(
      icon: Icons.lock_outline,
      background: CScholarColors.infoLight,
      tint: CScholarColors.info,
    );
  }

  if (t.contains('search')) {
    return ActivityStyle(
      icon: Icons.search,
      background: CScholarColors.infoLight,
      tint: CScholarColors.info,
    );
  }

  return ActivityStyle(
    icon: Icons.add_circle_outline,
    background: CScholarColors.thesisChipBg,
    tint: CScholarColors.primaryGreen,
  );
}
