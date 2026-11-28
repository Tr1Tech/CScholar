import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/cscholar_mobile_tokens.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/relative_time.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/loading_skeleton.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/glass_panel.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/presentation/widgets/mobile/mobile_student_scaffold.dart';
import 'package:frontend/presentation/widgets/thesis_cover.dart';

/// The student's device-local reading history, rendered inside the Library.
///
/// The list is resolved current-first (see [historyThesesProvider]), so a
/// study that was returned to draft or deleted simply drops out rather than
/// showing a dead row. Grouping is by recency — Today / This week / Earlier —
/// because a flat list of 200 ids is not history, it is a dump.
///
/// Desktop and phone are deliberately two layouts, not one shrunk layout:
///
///   * **desktop** is a clay card list with a labelled "Clear history" button;
///   * **mobile** is a compact activity timeline — a destructive "Clear" pill,
///     dotted day headers, relative-time pills, and swipe-to-remove rows. A
///     swipe is the one thing a phone can do that the web cannot, and it keeps
///     a 44px delete target off every row.
class ReadingHistoryView extends ConsumerWidget {
  const ReadingHistoryView({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyThesesProvider);
    final entries = ref.watch(readingHistoryProvider);

    return asyncSlot<List<HistoryItem>>(
      history,
      skeleton: SkeletonList(count: 3, cardHeight: mobile ? 78 : 92),
      data: (items) => mobile
          ? _mobileContent(context, ref, items, entries.length)
          : _desktopContent(context, ref, items, entries.length),
      error: (err, _) => EmptyState(
        mobile: mobile,
        icon: Icons.error_outline,
        title: "Couldn't load your history",
        message: userFacingError(
          err,
          fallback: 'Your reading history could not be loaded.',
        ),
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(historyThesesProvider),
      ),
    );
  }

  // ------------------------------------------------------------------ shared

  static Map<String, List<HistoryItem>> _group(List<HistoryItem> items) {
    final buckets = <String, List<HistoryItem>>{};
    for (final item in items) {
      buckets.putIfAbsent(_bucket(item.openedAt), () => []).add(item);
    }
    return buckets;
  }

  static String _bucket(DateTime? openedAt) {
    if (openedAt == null) return 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final local = openedAt.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return 'Today';
    if (days < 7) return 'This week';
    return 'Earlier';
  }

  /// Removing a row moves BOTH stores: the visible history and the "studies
  /// read" tally on the dashboard must never disagree.
  static void _removeEntry(WidgetRef ref, int id) {
    ref.read(readingHistoryProvider.notifier).remove(id);
    ref.read(viewedThesisIdsProvider.notifier).remove(id);
  }

  /// Week copy for a study with no timestamp (migrated from the old id-only
  /// tally).
  static String _when(HistoryItem item) => item.openedAt == null
      ? 'Before timestamps'
      : relativeFrom(item.openedAt!);

  // ----------------------------------------------------------------- desktop

  Widget _desktopContent(
    BuildContext context,
    WidgetRef ref,
    List<HistoryItem> items,
    int storedCount,
  ) {
    if (items.isEmpty) {
      return EmptyState(
        mobile: false,
        icon: Icons.history,
        title: 'No reading history',
        message:
            'Studies you open are listed here on this device. '
            'Nothing is sent to the server to build it.',
        actionLabel: 'Browse Repository',
        onAction: () => context.go('/repository'),
      );
    }

    final buckets = _group(items);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                storedCount == 1
                    ? '1 study opened on this device'
                    : '$storedCount studies opened on this device',
                style: CScholarTextStyles.body(
                  12,
                  FontWeight.w500,
                  CScholarColors.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            NeumorphButton(
              onPressed: () => _confirmClear(context, ref),
              icon: Icons.delete_outline,
              label: 'Clear history',
              gel: false,
              danger: true,
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final bucket in const ['Today', 'This week', 'Earlier'])
          if (buckets[bucket] != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Text(
                bucket.toUpperCase(),
                style: CScholarTextStyles.body(
                  10.5,
                  FontWeight.w800,
                  CScholarColors.textMuted,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            for (final item in buckets[bucket]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _HistoryRow(
                  item: item,
                  onRemove: () => _removeEntry(ref, item.thesis.id),
                ),
              ),
          ],
      ],
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showClayDialog<bool>(
      context: context,
      builder: (ctx) => GlassDialog(
        title: const Text('Clear history'),
        content: const Text(
          'Remove every study from this device\'s reading history? '
          'Saved studies are not affected.',
        ),
        actions: [
          NeumorphButton(
            onPressed: () => Navigator.pop(ctx, false),
            label: 'Cancel',
            gel: false,
          ),
          NeumorphButton(
            onPressed: () => Navigator.pop(ctx, true),
            label: 'Clear history',
            danger: true,
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    ref.read(readingHistoryProvider.notifier).clear();
    ref.read(viewedThesisIdsProvider.notifier).clear();
  }

  // ------------------------------------------------------------------ mobile

  Widget _mobileContent(
    BuildContext context,
    WidgetRef ref,
    List<HistoryItem> items,
    int storedCount,
  ) {
    if (items.isEmpty) {
      return EmptyState(
        mobile: true,
        icon: Icons.history,
        title: 'No reading history',
        message:
            'Studies you open are listed here on this device. '
            'Nothing is sent to the server to build it.',
        actionLabel: 'Browse Repository',
        onAction: () => context.go('/repository'),
      );
    }

    final t = CScholarMobileTheme.of(context);
    final buckets = _group(items);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$storedCount ',
                      style: t.dmSans(14, FontWeight.w800, t.ink),
                    ),
                    TextSpan(
                      text: storedCount == 1
                          ? 'study read on this phone'
                          : 'studies read on this phone',
                      style: t.dmSans(11, FontWeight.w400, t.muted),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            _clearAction(t, () => _confirmClearMobile(context, ref)),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Icon(Icons.swipe_left_alt, size: 14, color: t.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text('Swipe a study left to remove it', style: t.caption),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final bucket in const ['Today', 'This week', 'Earlier'])
          if (buckets[bucket] != null) ...[
            _bucketHeader(t, bucket, buckets[bucket]!.length),
            const SizedBox(height: 9),
            for (final item in buckets[bucket]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Dismissible(
                  key: ValueKey('history-${item.thesis.id}'),
                  direction: DismissDirection.endToStart,
                  background: _removeBackground(t),
                  onDismissed: (_) {
                    selectionHaptic();
                    _removeEntry(ref, item.thesis.id);
                    if (context.mounted) {
                      MobileToast.show(context, 'Removed from reading history');
                    }
                  },
                  child: _MobileHistoryRow(
                    item: item,
                    onOpen: () => context.go('/thesis/${item.thesis.id}'),
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
      ],
    );
  }

  /// Compact destructive action: the phone equivalent of the desktop's
  /// labelled clay button, not a shrunken copy of it.
  Widget _clearAction(CScholarMobileTheme t, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: 'Clear reading history',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: CScholarTapTarget.minimum,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: t.coralSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.delete_outline, size: 15, color: t.dangerInk),
                const SizedBox(width: 5),
                Text(
                  'Clear',
                  style: t.dmSans(10, FontWeight.w800, t.dangerInk),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Dotted day header: a green marker, the bucket name, its count, then a
  /// hairline that runs to the edge.
  Widget _bucketHeader(CScholarMobileTheme t, String label, int count) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: t.green, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: t.dmSans(
            9.5,
            FontWeight.w800,
            t.muted,
            height: 1.2,
            letterSpacing: 1.05,
          ),
        ),
        const SizedBox(width: 6),
        Text('$count', style: t.dmSans(9.5, FontWeight.w800, t.green)),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, color: t.line)),
      ],
    );
  }

  Widget _removeBackground(CScholarMobileTheme t) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 18),
      decoration: BoxDecoration(
        color: t.coralSoft,
        borderRadius: BorderRadius.circular(CScholarMobileRadius.card),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.delete_outline, size: 20, color: t.dangerInk),
          const SizedBox(height: 2),
          Text('Remove', style: t.dmSans(8, FontWeight.w800, t.dangerInk)),
        ],
      ),
    );
  }

  /// Clear confirmation as a native bottom sheet, not the desktop glass dialog.
  Future<void> _confirmClearMobile(BuildContext context, WidgetRef ref) async {
    final confirmed = await MobileFilterSheet.show<bool>(
      context,
      Builder(
        builder: (sheetContext) {
          final t = CScholarMobileTheme.of(sheetContext);
          final fill = t.isDark
              ? CScholarMobileColors.coralInkDark
              : CScholarMobileColors.coralInk;
          final ink = t.isDark
              ? CScholarMobileColors.ink
              : CScholarColors.white;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CLEAR HISTORY', style: t.eyebrow),
              const SizedBox(height: 5),
              Text(
                'Start with a clean shelf?',
                style: t.manrope(21, FontWeight.w700, t.ink),
              ),
              const SizedBox(height: 8),
              Text(
                'Remove every study from this device\'s reading history? '
                'Saved studies are not affected.',
                style: t.bodyMuted,
              ),
              const SizedBox(height: 20),
              Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () => Navigator.of(sheetContext).pop(true),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(
                        CScholarMobileRadius.cta,
                      ),
                    ),
                    child: Text(
                      'Clear history',
                      style: t.dmSans(12, FontWeight.w800, ink),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () => Navigator.of(sheetContext).pop(false),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    child: Text(
                      'Keep my history',
                      style: t.dmSans(11, FontWeight.w700, t.muted),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !context.mounted) return;
    ref.read(readingHistoryProvider.notifier).clear();
    ref.read(viewedThesisIdsProvider.notifier).clear();
    if (context.mounted) {
      MobileToast.show(context, 'Reading history cleared');
    }
  }
}

// ----------------------------------------------------------------- desktop row

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item, required this.onRemove});

  final HistoryItem item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final thesis = item.thesis;
    final when = ReadingHistoryView._when(item);
    final meta = [
      thesis.program?.code ?? '',
      thesis.academicYear?.label ?? '',
      thesis.researchType,
    ].where((part) => part.isNotEmpty).join(' · ');

    return CScholarCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(CScholarRadius.softCard),
        onTap: () => context.go('/thesis/${thesis.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // tile-exempt: ThesisCover paints its own illustration.
              ThesisCover(
                seed: thesis.id,
                width: 52,
                height: 52,
                borderRadius: 14,
                iconSize: 24,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      thesis.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CScholarTextStyles.heading(
                        14,
                        FontWeight.w700,
                        CScholarColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta.isEmpty ? when : '$meta · $when',
                      maxLines: 1,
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
              const SizedBox(width: 8),
              NeumorphIconButton(
                icon: Icons.close,
                size: 36,
                tooltip: 'Remove from history',
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ mobile row

/// Compact phone activity row: cover, title, program/year, and a relative-time
/// pill. No trailing delete button — the row is removed with a left swipe, and
/// the hint above the timeline teaches that gesture.
class _MobileHistoryRow extends StatelessWidget {
  const _MobileHistoryRow({required this.item, required this.onOpen});

  final HistoryItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = CScholarMobileTheme.of(context);
    final thesis = item.thesis;
    final meta = [
      thesis.program?.code ?? '',
      thesis.academicYear?.label ?? '',
    ].where((part) => part.isNotEmpty).join(' · ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(CScholarMobileRadius.card),
          border: Border.all(color: t.line),
          boxShadow: CScholarMobileShadows.card,
        ),
        child: Row(
          children: [
            // tile-exempt: ThesisCover paints its own illustration.
            ThesisCover(
              seed: thesis.id,
              width: 46,
              height: 46,
              borderRadius: 13,
              iconSize: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    thesis.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.manrope(13, FontWeight.w700, t.ink, height: 1.3),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          meta.isEmpty ? thesis.researchType : meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.dmSans(9.5, FontWeight.w500, t.muted),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: t.mint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          ReadingHistoryView._when(item),
                          style: t.dmSans(8.5, FontWeight.w800, t.green),
                        ),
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
}
