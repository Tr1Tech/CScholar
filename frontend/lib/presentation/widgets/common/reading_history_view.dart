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
import 'package:frontend/presentation/widgets/mobile/mobile_widgets.dart';
import 'package:frontend/presentation/widgets/thesis_cover.dart';

/// The student's device-local reading history, rendered inside the Library.
///
/// The list is resolved current-first (see [historyThesesProvider]), so a
/// study that was returned to draft or deleted simply drops out rather than
/// showing a dead row. Grouping is by recency — Today / This week / Earlier —
/// because a flat list of 200 ids is not history, it is a dump.
///
/// The study-type filter lives in the Library header ([researchType]) so the
/// one filter bar can serve both halves of the page; this view only applies
/// it, and offers the way back when the type matches nothing.
///
/// Desktop and phone are deliberately two layouts, not one shrunk layout:
///
///   * **desktop** is a clay card list with a labelled "Clear history" button;
///   * **mobile** is a compact activity timeline — a destructive "Clear" pill,
///     dotted day headers, relative-time pills, and swipe-to-remove rows. A
///     swipe is the one thing a phone can do that the web cannot, and it keeps
///     a 44px delete target off every row.
class ReadingHistoryView extends ConsumerWidget {
  const ReadingHistoryView({
    super.key,
    required this.mobile,
    this.researchType,
    this.onClearTypeFilter,
  });

  final bool mobile;

  /// The study type the Library header has selected (`null` or `'All'` for
  /// every type). The header owns the control so both halves of the Library
  /// share one filter bar; this view only applies it to the rows it shows.
  final String? researchType;

  /// Clears that filter from the filtered-empty panel. Null when the caller
  /// has no type control to reset (the phone opens its own filter sheet).
  final VoidCallback? onClearTypeFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyThesesProvider);
    final entries = ref.watch(readingHistoryProvider);
    final savedIds = ref.watch(savedThesisIdsProvider);
    final type = researchType;
    final filtering = type != null && type != 'All';

    return asyncSlot<List<HistoryItem>>(
      history,
      skeleton: SkeletonList(count: 3, cardHeight: mobile ? 78 : 92),
      data: (all) {
        final items = filtering
            ? all
                  .where(
                    (item) =>
                        item.thesis.researchType.toLowerCase() ==
                        type.toLowerCase(),
                  )
                  .toList()
            : all;
        return mobile
            ? _mobileContent(
                context,
                ref,
                items,
                entries.length,
                savedIds,
                filtered: filtering,
                hasHistory: all.isNotEmpty,
              )
            : _desktopContent(
                context,
                ref,
                items,
                entries.length,
                filtered: filtering,
                hasHistory: all.isNotEmpty,
              );
      },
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

  /// The list is filtered to a type the reader has opened nothing of: offer
  /// the way back instead of implying the device has no history at all.
  Widget _emptyForFilter({required bool mobile, required String? type}) {
    return EmptyState(
      mobile: mobile,
      icon: Icons.filter_list_off,
      title: switch (type) {
        'Thesis' => 'No theses in your history',
        'Capstone' => 'No capstones in your history',
        _ => 'No studies in your history',
      },
      message: 'Nothing you opened on this device matches that study type.',
      actionLabel: 'Show all types',
      onAction: onClearTypeFilter,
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
    int storedCount, {
    required bool filtered,
    required bool hasHistory,
  }) {
    if (items.isEmpty) {
      if (filtered && hasHistory) {
        return _emptyForFilter(mobile: false, type: researchType);
      }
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
    // A filtered list must not claim the whole device tally: say how much of
    // it is on screen.
    final String tally;
    if (filtered && items.length != storedCount) {
      tally = '${items.length} of $storedCount studies opened on this device';
    } else {
      tally = storedCount == 1
          ? '1 study opened on this device'
          : '$storedCount studies opened on this device';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tally,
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
    Set<int> savedIds, {
    required bool filtered,
    required bool hasHistory,
  }) {
    if (items.isEmpty) {
      if (filtered && hasHistory) {
        return _emptyForFilter(mobile: true, type: researchType);
      }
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
                      text: filtered && items.length != storedCount
                          ? '${items.length} of $storedCount '
                          : '$storedCount ',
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
            Text(bucket.toUpperCase(), style: t.eyebrow),
            const SizedBox(height: 8),
            for (final item in buckets[bucket]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 11),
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
                  // The SAME card the Saved and Research phone lists use. A
                  // history row is a thesis card, not a second card design;
                  // the minimal form drops the keyword chips and the extra
                  // title lines so the timeline stays a scannable list.
                  child: MobileThesisCard(
                    thesis: item.thesis,
                    saved: savedIds.contains(item.thesis.id),
                    minimal: true,
                    onOpen: () => context.go('/thesis/${item.thesis.id}'),
                    onSave: () {
                      final wasSaved = savedIds.contains(item.thesis.id);
                      ref
                          .read(savedThesisIdsProvider.notifier)
                          .toggle(item.thesis.id);
                      MobileToast.show(
                        context,
                        wasSaved
                            ? 'Removed from saved'
                            : 'Saved to your library',
                      );
                    },
                  ),
                ),
              ),
            const SizedBox(height: 7),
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
