import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/widgets/common/analytics_charts.dart';
import 'package:frontend/presentation/widgets/common/app_shell.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/loading_skeleton.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/common/page_header.dart';
import 'package:frontend/presentation/widgets/faculty_sidebar.dart';
import 'package:frontend/presentation/widgets/faculty_topbar.dart';

/// Faculty: the CEIT program(s) their advised studies belong to.
///
/// A faculty rail labelled "Programs" used to list the adviser's own studies
/// grouped by program — always one row, because an adviser sits in one
/// program. The page now answers the question the row could not: what is this
/// department publishing? It keeps the same route and the same data contract:
/// the adviser's own studies come from `/api/faculty/theses`, and the
/// department's published output comes from `/api/theses?program_id=...` (the
/// list endpoint already forces `status='published'` for non-admins).
class FacultyProgramsScreen extends ConsumerWidget {
  const FacultyProgramsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final theses = ref.watch(facultyThesesProvider);
    final programs = ref.watch(programsProvider);

    return CScholarShell(
      sidebar: const FacultySidebar(currentPath: '/faculty/programs'),
      topbar: FacultyTopbar(user: user),
      mobileTitle: 'My Program',
      backRoute: '/faculty/dashboard',
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: StaggerColumn(
          pitch: MotionPitch.page,
          children: [
            const PageHeader(
              title: 'My Program',
              subtitle:
                  'Published output from the CEIT program you advise in, '
                  'with the advisers and years behind it.',
            ),
            const SizedBox(height: 20),
            asyncSlot<List<Thesis>>(
              theses,
              skeleton: const SkeletonList(count: 2, cardHeight: 220),
              data: (list) =>
                  _content(context, programs.value ?? const <Program>[], list),
              error: (err, _) => EmptyState(
                icon: Icons.error_outline,
                title: "Couldn't load your program",
                message: userFacingError(
                  err,
                  fallback: 'Your advised studies could not be loaded.',
                ),
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(facultyThesesProvider),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Program> programs,
    List<Thesis> theses,
  ) {
    if (theses.isEmpty) {
      return const EmptyState(
        icon: Icons.school_outlined,
        title: 'No program yet',
        message: 'Your program appears once you advise a study.',
      );
    }

    final byId = {for (final program in programs) program.id: program};
    final grouped = <int, List<Thesis>>{};
    for (final thesis in theses) {
      grouped.putIfAbsent(thesis.programId, () => []).add(thesis);
    }
    final ids = grouped.keys.toList()
      ..sort((a, b) {
        final byCount = grouped[b]!.length.compareTo(grouped[a]!.length);
        if (byCount != 0) return byCount;
        return _label(byId[a], a).compareTo(_label(byId[b], b));
      });

    return Column(
      children: [
        for (var i = 0; i < ids.length; i++) ...[
          _ProgramSection(
            programId: ids[i],
            program: byId[ids[i]],
            advised: grouped[ids[i]]!,
          ),
          if (i != ids.length - 1) const SizedBox(height: 16),
        ],
      ],
    );
  }

  static String _label(Program? program, int id) {
    if (program == null) return 'Program $id';
    return program.name.isEmpty ? program.code : program.name;
  }
}

/// One program: department totals, year spread, adviser peers, and the latest
/// published studies. The department list is loaded per program and is
/// already publication-only for a non-admin caller.
class _ProgramSection extends ConsumerWidget {
  const _ProgramSection({
    required this.programId,
    required this.program,
    required this.advised,
  });

  final int programId;
  final Program? program;

  /// The adviser's own studies in this program, including drafts.
  final List<Thesis> advised;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Caps at the API's per_page ceiling (100). The envelope's `total` still
    // reports the true department size, so the header never understates it.
    final published = ref.watch(
      thesisPageProvider(ThesisListParams(programId: programId, pageSize: 100)),
    );

    final name = FacultyProgramsScreen._label(program, programId);
    final code = (program?.code ?? '').trim();

    return CScholarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                // tile-exempt: program code badge, not an icon tile
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CScholarColors.thesisChipBg,
                  borderRadius: BorderRadius.circular(CScholarRadius.md),
                ),
                child: Text(
                  code.isEmpty ? 'N/A' : code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CScholarTextStyles.body(
                    10.5,
                    FontWeight.w800,
                    CScholarColors.primaryGreen,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CScholarTextStyles.heading(
                        17,
                        FontWeight.w700,
                        CScholarColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${advised.length} ${advised.length == 1 ? 'study' : 'studies'} you advise',
                      style: CScholarTextStyles.body(
                        12,
                        FontWeight.w400,
                        CScholarColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: CScholarMaterial.rim, height: 24),
          asyncSlot<ThesisPage>(
            published,
            skeleton: const SkeletonList(count: 3, cardHeight: 56),
            data: (page) => _body(context, page),
            error: (err, _) => EmptyState(
              compact: true,
              icon: Icons.error_outline,
              title: "Couldn't load this program's studies",
              message: userFacingError(
                err,
                fallback: 'The department output could not be loaded.',
              ),
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(
                thesisPageProvider(
                  ThesisListParams(programId: programId, pageSize: 100),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, ThesisPage page) {
    final studies = page.theses;
    final years = <String, int>{};
    final advisers = <String, int>{};
    for (final thesis in studies) {
      final year = (thesis.academicYear?.label ?? '').trim();
      if (year.isNotEmpty) years[year] = (years[year] ?? 0) + 1;
      for (final adviser in thesis.advisers ?? const <Adviser>[]) {
        final advisorName = adviser.fullName.trim();
        if (advisorName.isNotEmpty) {
          advisers[advisorName] = (advisers[advisorName] ?? 0) + 1;
        }
      }
    }

    final yearSlices = [
      for (final entry
          in (years.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
        ChartSlice(
          label: entry.key,
          value: entry.value,
          color: CScholarColors.primaryGreen,
        ),
    ];
    final adviserRows = advisers.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final recent = [...studies]
      ..sort((a, b) {
        final yearCompare = (b.academicYear?.label ?? '').compareTo(
          a.academicYear?.label ?? '',
        );
        if (yearCompare != 0) return yearCompare;
        return b.createdAt.compareTo(a.createdAt);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Pill(label: '${page.total} published'),
            _Pill(label: '${advised.length} you advise'),
            _Pill(
              label:
                  '${advisers.length} ${advisers.length == 1 ? 'adviser' : 'advisers'}',
            ),
          ],
        ),
        if (yearSlices.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Published by academic year',
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.textMuted,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          AnalyticsBars(slices: yearSlices, maxRows: 6),
        ],
        if (adviserRows.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Advisers in this program',
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.textMuted,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final row in adviserRows.take(8))
                _Pill(label: '${row.key} · ${row.value}', muted: true),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Text(
          recent.isEmpty ? 'Published studies' : 'Latest published studies',
          style: CScholarTextStyles.body(
            11,
            FontWeight.w700,
            CScholarColors.textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'No published studies in this program yet. Your drafts are in My Theses.',
              style: CScholarTextStyles.body(
                12,
                FontWeight.w400,
                CScholarColors.textMuted,
              ),
            ),
          )
        else
          for (final thesis in recent.take(5)) _StudyRow(thesis: thesis),
        if (page.total > recent.length)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Showing ${recent.length} of ${page.total} published studies.',
              style: CScholarTextStyles.body(
                11,
                FontWeight.w400,
                CScholarColors.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.muted = false});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: muted ? CScholarMaterial.clayDeep : CScholarColors.thesisChipBg,
        borderRadius: BorderRadius.circular(CScholarRadius.full),
        border: Border.all(color: CScholarMaterial.rim),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CScholarTextStyles.body(
          11,
          FontWeight.w700,
          muted ? CScholarColors.textSecondary : CScholarColors.primaryGreen,
        ),
      ),
    );
  }
}

class _StudyRow extends StatelessWidget {
  const _StudyRow({required this.thesis});

  final Thesis thesis;

  @override
  Widget build(BuildContext context) {
    final meta = [
      thesis.academicYear?.label ?? '',
      thesis.researchType,
    ].where((part) => part.isNotEmpty).join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(CScholarRadius.md),
      onTap: () => context.go('/thesis/${thesis.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(
              Icons.article_outlined,
              size: 18,
              color: CScholarColors.primaryGreen,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thesis.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CScholarTextStyles.body(
                      12.5,
                      FontWeight.w600,
                      CScholarColors.textPrimary,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CScholarTextStyles.body(
                        11,
                        FontWeight.w400,
                        CScholarColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 18, color: CScholarColors.textHint),
          ],
        ),
      ),
    );
  }
}
