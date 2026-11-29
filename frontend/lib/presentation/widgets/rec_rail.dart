import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/widgets/common/animate_x.dart';
import 'package:frontend/presentation/widgets/common/ai_explainer.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/material/clay_progress.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';

/// "AI Recommendations" rail for the repository page (new design).
/// Honest by construction: recommendations are the live semantic matches
/// for the current query — never fabricated, never interest-tracked.
class RecRail extends ConsumerWidget {
  final String query;

  /// Hard cap on the card's height, in logical pixels — the slot the pinned
  /// rail actually has on screen (viewport height minus its top and bottom
  /// gaps). Null means "no cap", for places that render the rail in normal
  /// flow (the design lab).
  ///
  /// A card taller than the viewport cannot float: pinning it would strand its
  /// lower rows below the fold. So when a cap is given, the rows become the
  /// card's ONE scrolling region — the header and the AI note stay put — and
  /// the card always fits its slot, which is what lets it pin at every window
  /// height.
  final double? maxHeight;

  const RecRail({super.key, required this.query, this.maxHeight});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = query.trim().isEmpty ? _placeholder() : _results(context, ref);
    // A compact floating card: this is a companion to the results, not a
    // second page column, so it keeps its own tighter rhythm (16px padding,
    // 15px title, 12px rows) instead of the page-section scale.
    final card = CScholarCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AI Recommendations',
                  style: CScholarTextStyles.heading(
                    15,
                    FontWeight.w700,
                    CScholarColors.textPrimary,
                  ),
                ),
              ),
              NeumorphIconButton(
                icon: Icons.info_outline,
                size: 28,
                tooltip: 'How the AI works',
                onPressed: () => showAiExplainer(context),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Related to your current search',
            style: CScholarTextStyles.body(
              11.5,
              FontWeight.w400,
              CScholarColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          // Fixed chrome above and below, one scrolling middle: a pinned rail
          // stays fully reachable instead of being cut off at the fold.
          if (maxHeight == null)
            rows
          else
            Flexible(
              child: SingleChildScrollView(
                // The page already owns the wheel gesture; the rail only
                // absorbs it when its own rows actually overflow.
                physics: const ClampingScrollPhysics(),
                child: rows,
              ),
            ),
          const SizedBox(height: 12),
          _aiNote(context),
        ],
      ),
    );
    if (maxHeight == null) return card;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight!),
      child: card,
    );
  }

  Widget _placeholder() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        // Recessed well: `backgroundSoft` is the canvas, which is darker than
        // the clay card, so it read as a hole rather than an empty state.
        color: CScholarMaterial.clayDeep,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        border: Border.all(color: CScholarMaterial.rim),
      ),
      child: Center(
        child: Text(
          'Type a query to see related studies',
          textAlign: TextAlign.center,
          style: CScholarTextStyles.body(
            12,
            FontWeight.w500,
            CScholarColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context, WidgetRef ref) {
    final async = ref.watch(semanticSearchProvider(query.trim()));
    return asyncSlot(
      async,
      // The rail is a card body, not a page: the loader stays exactly as it
      // was, it is simply cross-faded instead of swapped.
      skeleton: const ClayLoader(height: 8),
      data: (results) {
        // Top three: the rail is a compact companion to the results, not a
        // second result list — the full ranking lives on the page itself.
        final top = results.take(3).toList();
        if (top.isEmpty) {
          return Text(
            'No related studies for this query yet',
            style: CScholarTextStyles.body(
              12,
              FontWeight.w500,
              CScholarColors.textMuted,
            ),
          );
        }
        return Column(
          // Rail rows step dense on tight inside the rail gliding in from
          // the right — one gesture per row, never competing with the page.
          children: [
            for (var i = 0; i < top.length; i++) ...[
              if (i > 0) const Divider(height: 8),
              Stagger(
                index: i,
                step: MotionPitch.tight.step,
                max: MotionPitch.tight.max,
                rise: MotionPitch.tight.rise,
                child: _recRow(context, top[i].thesis, top[i].similarity),
              ),
            ],
          ],
        );
      },
      error: (_, _) => Text(
        'Recommendations unavailable right now',
        style: CScholarTextStyles.body(
          12,
          FontWeight.w500,
          CScholarColors.textMuted,
        ),
      ),
    );
  }

  Widget _recRow(BuildContext context, Thesis t, double similarity) {
    final isThesis = t.researchType.toLowerCase() == 'thesis';
    final pct = (similarity * 100).round().clamp(0, 100);
    // A rail row is a custom surface, not a button — so it presses like every
    // other non-button surface in the system: clay's press is a sink, and the
    // ripple is deliberately gone.
    //
    // No cover tile here, on purpose. Every row of this rail is a study, so the
    // document mark would be the same glyph three times and would say nothing
    // the row does not already say — while costing 50px of title width in a
    // 5/13 column. The type chip carries Thesis vs Capstone, the line under it
    // carries program and year, and the AI identity is stated ONCE by the
    // panel (title, note, green match line), not repeated per row. Full result
    // cards keep the cover; a compact companion list stays a list.
    return PressableSurface(
      radius: CScholarRadius.md,
      onTap: () => context.go('/thesis/${t.id}', extra: similarity),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CScholarTextStyles.body(
                      12,
                      FontWeight.w600,
                      CScholarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isThesis
                              ? CScholarColors.thesisChipBg
                              : CScholarColors.capstoneChipBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isThesis ? 'Thesis' : 'Capstone',
                          style: CScholarTextStyles.body(
                            9.5,
                            FontWeight.w700,
                            isThesis
                                ? CScholarColors.thesisChipFg
                                : CScholarColors.capstoneChipFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${t.program?.name ?? ''} • ${t.academicYear?.label ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CScholarTextStyles.body(
                            10.5,
                            FontWeight.w400,
                            CScholarColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$pct% match',
                    style: CScholarTextStyles.body(
                      10.5,
                      FontWeight.w700,
                      CScholarColors.primaryGreen,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 16, color: CScholarColors.textHint),
          ],
        ),
      ),
    );
  }

  Widget _aiNote(BuildContext context) {
    final note = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: CScholarColors.primaryGreenLight,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        // Solid rim, not a low-alpha tint: an alpha rim on a light tint is a
        // ~1.2:1 edge and reads as a rendering artefact.
        border: Border.all(
          color: CScholarColors.primaryGreen.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.auto_awesome,
            size: 16,
            color: CScholarColors.primaryGreen,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ranked by meaning, not keywords',
                  style: CScholarTextStyles.body(
                    11.5,
                    FontWeight.w700,
                    CScholarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Semantic search compares the meaning of your query against every study.',
                  style: CScholarTextStyles.body(
                    11,
                    FontWeight.w400,
                    CScholarColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // One-shot shimmer sweep so the default green AI identity announces
    // itself once, then rests. Decor only — the copy carries the meaning.
    return note.shimmerOnce(context);
  }
}
