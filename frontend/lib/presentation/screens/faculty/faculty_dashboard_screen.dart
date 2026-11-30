import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/core/utils/relative_time.dart';
import 'package:frontend/presentation/widgets/material/clay_objects.dart';
import 'package:frontend/presentation/widgets/material/clay_progress.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/loading_skeleton.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/widgets/common/page_header.dart';
import 'package:frontend/presentation/widgets/common/activity_style.dart';
import 'package:frontend/presentation/widgets/common/app_shell.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/kpi_card.dart';
import 'package:frontend/presentation/widgets/faculty_sidebar.dart';
import 'package:frontend/presentation/widgets/faculty_topbar.dart';

class FacultyDashboardScreen extends ConsumerWidget {
  const FacultyDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final stats = ref.watch(facultyStatsProvider);
    final recentActivity = ref.watch(facultyActivityProvider);
    // The old PROGRAMS card counted DISTINCT program ids across the adviser's
    // studies — almost always 1, so it repeated "1 CEIT program" forever.
    // Publication output is the number an adviser can act on.
    final theses = ref.watch(facultyThesesProvider);
    final publication = _publicationSummary(theses.value ?? const <Thesis>[]);
    return CScholarShell(
      sidebar: const FacultySidebar(currentPath: '/faculty/dashboard'),
      topbar: FacultyTopbar(user: user),
      mobileTitle: 'Faculty Dashboard',
      backRoute: '/faculty/dashboard',
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            StaggerColumn(
              pitch: MotionPitch.page,
              children: [
                PageHeader(
                  title: 'Faculty Dashboard',
                  subtitle: 'Track your advisees, research activity, and student progress.',
                  action: NeumorphButton(
                    onPressed: () => context.go('/faculty/thesis/new'),
                    icon: Icons.add,
                    label: 'New Thesis',
                  ),
                ),
                const SizedBox(height: 24),
                // KPI Cards
                LayoutBuilder(
                  builder: (context, constraints) {
                    final count = constraints.maxWidth > 900
                        ? 4
                        : (constraints.maxWidth > 520 ? 2 : 1);
                    final cards = [
                      (
                        label: 'MY THESES',
                        value: '${stats.value?['theses'] ?? 0}',
                        trend: '${stats.value?['published'] ?? 0} published',
                        icon: Icons.article_outlined,
                        iconBg: CScholarColors.thesisChipBg,
                        iconColor: CScholarColors.primaryGreen,
                        onTap: () => context.go('/faculty/theses'),
                      ),
                      (
                        label: 'ADVISEES',
                        value: '${stats.value?['advisees'] ?? 0}',
                        trend:
                            '${stats.value?['active_projects'] ?? 0} active projects',
                        icon: Icons.people_outline,
                        iconBg: CScholarColors.thesisChipBg,
                        iconColor: CScholarColors.primaryGreen,
                        onTap: () => context.go('/faculty/students'),
                      ),
                      (
                        // Latest academic year's published output. The label
                        // names the year so "this year" can never claim a
                        // count from a year the corpus does not cover.
                        label: publication.year.isEmpty
                            ? 'PUBLISHED STUDIES'
                            : 'PUBLISHED ${publication.year}',
                        value: '${publication.thisYear}',
                        trend: publication.total == 0
                            ? 'No advised studies yet'
                            : '${publication.published} published overall',
                        icon: Icons.workspace_premium_outlined,
                        iconBg: CScholarColors.thesisChipBg,
                        iconColor: CScholarColors.primaryGreen,
                        onTap: () => context.go('/faculty/programs'),
                      ),
                      (
                        // Faculty do not review their own
                        // advisees; these are drafts waiting on
                        // an admin to publish them.
                        label: 'FOR PUBLICATION',
                        value: '${stats.value?['pending_reviews'] ?? 0}',
                        trend:
                            '${stats.value?['completed_reviews'] ?? 0} published',
                        icon: Icons.rate_review_outlined,
                        iconBg: CScholarColors.thesisChipBg,
                        iconColor: CScholarColors.primaryGreen,
                        onTap: () => context.go('/faculty/theses'),
                      ),
                    ];
                    return GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      // Fixed extent, not an aspect ratio — see
                      // [kpiGridDelegate].
                      gridDelegate: kpiGridDelegate(context, count),
                      children: [
                        for (var i = 0; i < cards.length; i++)
                          // Diagonal cascade on the feature rhythm
                          // (see the admin dashboard): each cell
                          // carries its finished delay against
                          // the laid-out column count.
                          Stagger(
                            index: i,
                            step: MotionPitch.feature.step,
                            max: MotionPitch.feature.max,
                            rise: MotionPitch.feature.rise,
                            delay: StaggerColumn.diagonalDelay(
                              index: i,
                              columns: count,
                              pitch: MotionPitch.feature,
                            ),
                            child: KpiCard(
                              label: cards[i].label,
                              value: cards[i].value,
                              trend: cards[i].trend,
                              icon: cards[i].icon,
                              iconBg: cards[i].iconBg,
                              iconColor: cards[i].iconColor,
                              onTap: cards[i].onTap,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
            // The content row leaves the shared column so its
            // panels land on their explicit PART 7 beats (+120 /
            // +180) instead of stacking on the column's index.
            const SizedBox(height: 28),
            // Content: Left (Recent Activity) + Right (Advisees).
            // The panels keep their responsive Row/Column split;
            // each carries its own beat. The wrappers sit INSIDE
            // the flex (never between a Flex and its Expanded),
            // so the layout is untouched.
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 860;
                final leftPanel = EntranceReveal(
                  delay: const Duration(milliseconds: 120),
                  rise: 0,
                  child: _recentActivityPanel(context, ref, recentActivity),
                );
                final rightPanel = EntranceReveal(
                  delay: const Duration(milliseconds: 180),
                  rise: 0,
                  child: _adviseesPanel(context, ref),
                );
                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: leftPanel),
                      const SizedBox(width: 24),
                      Expanded(flex: 4, child: rightPanel),
                    ],
                  );
                } else {
                  return Column(
                    children: [
                      leftPanel,
                      const SizedBox(height: 24),
                      rightPanel,
                    ],
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// What the adviser's own record set says about publication output.
  ///
  /// [year] is the newest academic year present in the advised studies (not
  /// the wall clock): the corpus is historical, so "this year" must mean the
  /// latest year the adviser actually has records for. [thisYear] counts
  /// published studies in that year; [published] and [total] are the overall
  /// figures the trend line reports.
  ({String year, int thisYear, int published, int total}) _publicationSummary(
    List<Thesis> theses,
  ) {
    final published = theses.where((t) => t.status == 'published').toList();
    final years = <String>{};
    for (final thesis in theses) {
      final label = (thesis.academicYear?.label ?? '').trim();
      if (label.isNotEmpty) years.add(label);
    }
    final sorted = years.toList()..sort();
    final latest = sorted.isEmpty ? '' : sorted.last;
    final thisYear = latest.isEmpty
        ? 0
        : published
              .where((t) => (t.academicYear?.label ?? '').trim() == latest)
              .length;
    return (
      year: latest,
      thisYear: thisYear,
      published: published.length,
      total: theses.length,
    );
  }

  Widget _recentActivityPanel(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<Map<String, dynamic>>> activity,
  ) {
    return CScholarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Same header rule as the student cards: the title takes the slack,
          // the action stays intrinsic on the trailing edge. Two loose flex
          // children would split the row and leave a dead gap before the pill.
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent Activity',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CScholarTextStyles.heading(
                    16,
                    FontWeight.w700,
                    CScholarColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              NeumorphButton(
                onPressed: () => context.go('/faculty/theses'),
                label: 'View All',
                gel: false,
                icon: Icons.arrow_forward,
              ),
            ],
          ),
          Divider(color: CScholarMaterial.rim, height: 20),
          asyncSlot<List<Map<String, dynamic>>>(
            activity,
            skeleton: const SkeletonList(count: 4, cardHeight: 56),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  compact: true,
                  icon: Icons.history,
                  title: 'No recent activity',
                  message:
                      'Supervised studies and their status will show up here.',
                );
              }
              return Column(
                // Dense feed rows step on the tight rhythm (see the admin
                // dashboard): one gesture, not a cascade competing with the
                // page.
                children: items.take(5).toList().asMap().entries.expand((entry) {
                  final item = entry.value;
                  final style = activityStyleFor(
                    kind: item['kind'] as String?,
                    type: item['activity_type'] as String?,
                  );
                  final row = Stagger(
                    index: entry.key,
                    step: MotionPitch.tight.step,
                    max: MotionPitch.tight.max,
                    rise: MotionPitch.tight.rise,
                    child: _activityItem(
                      icon: style.icon,
                      iconBg: style.background,
                      iconColor: style.tint,
                      title: item['title'] ?? 'Untitled',
                      subtitle: [
                        (item['activity_type'] ?? '').toString().trim(),
                        (item['subtitle'] ?? '').toString().trim(),
                      ].where((part) => part.isNotEmpty).join(' · '),
                      time: relativeTime(item['created_at'] as String?),
                    ),
                  );
                  // Same rim rule the admin feed puts between its rows: the
                  // separator is the card's shared divider, not a second
                  // hand-rolled line.
                  return entry.key == 0
                      ? [row]
                      : [Divider(color: CScholarMaterial.rim, height: 16), row];
                }).toList(),
              );
            },
            error: (err, _) => EmptyState(
              compact: true,
              icon: Icons.error_outline,
              title: "Couldn't load recent activity",
              message: userFacingError(
                err,
                fallback: 'Recent activity could not be loaded. Try again.',
              ),
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(facultyActivityProvider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adviseesPanel(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(facultyStatsProvider);
    return CScholarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'My Advisees',
            style: CScholarTextStyles.heading(
              16,
              FontWeight.w700,
              CScholarColors.textPrimary,
            ),
          ),
          Divider(color: CScholarMaterial.rim, height: 20),
          stats.when(
            data: (s) {
              final count = (s['advisees'] as num?)?.toInt() ?? 0;
              if (count == 0) {
                return const EmptyState(
                  compact: true,
                  icon: Icons.person_search_outlined,
                  title: 'No advisees yet',
                  message: 'Students you advise will appear here.',
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '$count advisee${count == 1 ? '' : 's'} linked to your account',
                    style: CScholarTextStyles.body(
                      13,
                      FontWeight.w400,
                      CScholarColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            },
            loading: () => const ClayLoader(height: 8),
            error: (err, _) => EmptyState(
              compact: true,
              icon: Icons.error_outline,
              title: "Couldn't load advisees",
              message: userFacingError(
                err,
                fallback: 'Your advisees could not be loaded. Try again.',
              ),
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(facultyStatsProvider),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: NeumorphButton(
              onPressed: () => context.go('/faculty/students'),
              label: 'View All Advisees',
              gel: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String time,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClayIconTile(
            icon: icon,
            size: 34,
            gel: false,
            background: iconBg,
            tint: iconColor,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CScholarTextStyles.body(
                    13,
                    FontWeight.w600,
                    CScholarColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: CScholarTextStyles.body(
                    11.5,
                    FontWeight.w400,
                    CScholarColors.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            time,
            style: CScholarTextStyles.body(
              11,
              FontWeight.w400,
              CScholarColors.textHint,
            ),
          ),
        ],
      ),
    );
  }
}
