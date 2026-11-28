import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/relative_time.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/loading_skeleton.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/glass_panel.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/presentation/widgets/thesis_cover.dart';

/// The student's device-local reading history, rendered inside the Library.
///
/// The list is resolved current-first (see [historyThesesProvider]), so a
/// study that was returned to draft or deleted simply drops out rather than
/// showing a dead row. Grouping is by recency — Today / This week / Earlier —
/// because a flat list of 200 ids is not history, it is a dump.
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
      data: (items) => _content(context, ref, items, entries.length),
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

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    List<HistoryItem> items,
    int storedCount,
  ) {
    if (items.isEmpty) {
      return EmptyState(
        mobile: mobile,
        icon: Icons.history,
        title: 'No reading history',
        message:
            'Studies you open are listed here on this device. '
            'Nothing is sent to the server to build it.',
        actionLabel: 'Browse Repository',
        onAction: () => context.go('/repository'),
      );
    }

    final buckets = <String, List<HistoryItem>>{};
    for (final item in items) {
      buckets.putIfAbsent(_bucket(item.openedAt), () => []).add(item);
    }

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
                  mobile: mobile,
                  onRemove: () {
                    ref
                        .read(readingHistoryProvider.notifier)
                        .remove(item.thesis.id);
                    ref
                        .read(viewedThesisIdsProvider.notifier)
                        .remove(item.thesis.id);
                  },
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
    // Both stores move together: the visible history and the "studies read"
    // tally on the dashboard must never disagree.
    ref.read(readingHistoryProvider.notifier).clear();
    ref.read(viewedThesisIdsProvider.notifier).clear();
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
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.item,
    required this.mobile,
    required this.onRemove,
  });

  final HistoryItem item;
  final bool mobile;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final thesis = item.thesis;
    final when = item.openedAt == null
        ? 'Before timestamps'
        : relativeFrom(item.openedAt!);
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
          padding: EdgeInsets.all(mobile ? 12 : 16),
          child: Row(
            children: [
              // tile-exempt: ThesisCover paints its own illustration.
              ThesisCover(
                seed: thesis.id,
                width: mobile ? 44 : 52,
                height: mobile ? 44 : 52,
                borderRadius: mobile ? 12 : 14,
                iconSize: mobile ? 20 : 24,
              ),
              SizedBox(width: mobile ? 12 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      thesis.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CScholarTextStyles.heading(
                        mobile ? 13 : 14,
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
                size: mobile ? 34 : 36,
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
