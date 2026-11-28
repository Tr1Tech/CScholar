import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/material/material_tokens.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';

/// One value in a chart. Kept deliberately small: every analytics card builds
/// these from a count map, so the painters never know about API payloads.
class ChartSlice {
  final String label;
  final int value;
  final Color color;

  const ChartSlice({
    required this.label,
    required this.value,
    required this.color,
  });
}

/// Status-style donut: a ring for the distribution, plus a legend with exact
/// numbers and percentages. The legend is not decoration — it is the
/// accessible readout; the ring is the glance.
///
/// Hovering or tapping the ring (or a legend row) selects that slice and
/// replaces the centre total with its name, count and share. The bar/ring
/// sweep animates once on arrival and snaps under reduced motion, so the
/// chart never withholds its data from a reader who disabled animation.
class DonutChart extends StatefulWidget {
  final List<ChartSlice> slices;
  final String centerLabel;
  final double size;

  const DonutChart({
    super.key,
    required this.slices,
    this.centerLabel = 'total',
    this.size = 168,
  });

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart> {
  int? _selected;

  int get _total =>
      widget.slices.fold<int>(0, (sum, slice) => sum + slice.value);

  void _selectAt(Offset local, List<ChartSlice> visible, int total) {
    if (visible.isEmpty || total <= 0) return;
    final centre = Offset(widget.size / 2, widget.size / 2);
    final vector = local - centre;
    final distance = vector.distance;
    final radius = widget.size / 2;
    // The ring occupies the outer half; the middle is the readout, not a
    // target. Outside the circle clears the selection.
    if (distance < radius * 0.52 || distance > radius * 1.02) {
      if (_selected != null) setState(() => _selected = null);
      return;
    }
    var angle = math.atan2(vector.dy, vector.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    var start = 0.0;
    for (var i = 0; i < visible.length; i++) {
      final sweep = math.pi * 2 * visible[i].value / total;
      if (angle >= start && angle < start + sweep) {
        if (_selected != i) setState(() => _selected = i);
        return;
      }
      start += sweep;
    }
  }

  void _selectIndex(int? index) {
    if (_selected == index) return;
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    final visible = widget.slices.where((slice) => slice.value > 0).toList();
    final selected = _selected != null && _selected! < visible.length
        ? visible[_selected!]
        : null;

    final chart = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Semantics(
        container: true,
        label:
            'Donut chart. ${visible.map((slice) => '${slice.label} ${slice.value}').join(', ')}.',
        child: MouseRegion(
          onHover: (event) => _selectAt(event.localPosition, visible, total),
          onExit: (_) => _selectIndex(null),
          child: GestureDetector(
            onTapDown: (details) =>
                _selectAt(details.localPosition, visible, total),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: motionDuration(context, CScholarDurations.slow),
              curve: CScholarCurves.settle,
              builder: (context, reveal, _) => CustomPaint(
                painter: _DonutPainter(
                  slices: visible,
                  total: total,
                  reveal: reveal,
                  selected: _selected,
                ),
                child: Center(
                  child: _Readout(
                    selected: selected,
                    total: total,
                    totalLabel: widget.centerLabel,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final legend = _Legend(
      slices: visible,
      total: total,
      selectedIndex: _selected,
      onSelect: _selectIndex,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return Column(children: [chart, const SizedBox(height: 16), legend]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            chart,
            const SizedBox(width: 20),
            Expanded(child: legend),
          ],
        );
      },
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({
    required this.selected,
    required this.total,
    required this.totalLabel,
  });

  final ChartSlice? selected;
  final int total;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final slice = selected;
    if (slice == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$total',
            style: CScholarTextStyles.heading(
              26,
              FontWeight.w800,
              CScholarColors.textPrimary,
            ),
          ),
          Text(
            totalLabel,
            style: CScholarTextStyles.body(
              10.5,
              FontWeight.w600,
              CScholarColors.textMuted,
            ),
          ),
        ],
      );
    }
    final pct = total == 0 ? 0 : (slice.value * 100 / total).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          slice.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: CScholarTextStyles.body(
            10,
            FontWeight.w700,
            CScholarColors.textMuted,
            letterSpacing: 0.4,
          ),
        ),
        Text(
          '${slice.value}',
          style: CScholarTextStyles.heading(
            26,
            FontWeight.w800,
            CScholarColors.textPrimary,
          ),
        ),
        Text(
          '$pct%',
          style: CScholarTextStyles.body(11, FontWeight.w700, slice.color),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final List<ChartSlice> slices;
  final int total;
  final int? selectedIndex;
  final ValueChanged<int?> onSelect;

  const _Legend({
    required this.slices,
    required this.total,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) {
      return Text(
        'No data yet',
        style: CScholarTextStyles.body(
          12,
          FontWeight.w400,
          CScholarColors.textMuted,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < slices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: MouseRegion(
              onEnter: (_) => onSelect(i),
              onExit: (_) => onSelect(null),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => onSelect(i),
                child: AnimatedContainer(
                  duration: motionDuration(context, CScholarDurations.fast),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? CScholarColors.primaryGreenVeryLight
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(CScholarRadius.sm),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: slices[i].color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          slices[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CScholarTextStyles.body(
                            12,
                            FontWeight.w500,
                            CScholarColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${slices[i].value}'
                        '${total == 0 ? '' : ' · ${(slices[i].value * 100 / total).round()}%'}',
                        style: CScholarTextStyles.body(
                          12,
                          FontWeight.w700,
                          CScholarColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartSlice> slices;
  final int total;
  final double reveal;
  final int? selected;

  const _DonutPainter({
    required this.slices,
    required this.total,
    required this.reveal,
    required this.selected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = math.min(size.width, size.height) * 0.16;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = CScholarMaterial.clayDeep;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (total == 0 || slices.isEmpty) return;

    final gap = slices.length > 1 ? 0.035 : 0.0;
    var start = -math.pi / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweep = math.pi * 2 * slice.value / total;
      final drawSweep = math.max(0.0, sweep * reveal - gap);
      paint.color = slice.color;
      if (drawSweep > 0) {
        canvas.drawArc(rect, start + gap / 2, drawSweep, false, paint);
      }
      start += sweep;
    }

    final selectedSlice = selected != null && selected! < slices.length
        ? slices[selected!]
        : null;
    if (selectedSlice != null) {
      var selectedStart = -math.pi / 2;
      for (var i = 0; i < selected!; i++) {
        selectedStart += math.pi * 2 * slices[i].value / total;
      }
      final sweep = math.pi * 2 * selectedSlice.value / total;
      final highlight = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 5
        ..strokeCap = StrokeCap.butt
        ..color = selectedSlice.color;
      canvas.drawArc(rect, selectedStart, sweep, false, highlight);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.slices != slices ||
      oldDelegate.total != total ||
      oldDelegate.reveal != reveal ||
      oldDelegate.selected != selected;
}

/// Horizontal bars for a ranked breakdown (programs, top queries).
class AnalyticsBars extends StatelessWidget {
  final List<ChartSlice> slices;
  final String emptyMessage;
  final int maxRows;

  const AnalyticsBars({
    super.key,
    required this.slices,
    this.emptyMessage = 'No data yet',
    this.maxRows = 8,
  });

  @override
  Widget build(BuildContext context) {
    final rows = slices
        .where((slice) => slice.value > 0)
        .take(maxRows)
        .toList();
    if (rows.isEmpty) {
      return Text(
        emptyMessage,
        style: CScholarTextStyles.body(
          12,
          FontWeight.w400,
          CScholarColors.textMuted,
        ),
      );
    }
    final maxValue = rows.fold<int>(1, (max, row) => math.max(max, row.value));
    final total = rows.fold<int>(0, (sum, row) => sum + row.value);
    return Column(
      children: [
        for (final row in rows)
          Semantics(
            label:
                '${row.label}: ${row.value} ${row.value == 1 ? 'study' : 'studies'}, '
                '${total == 0 ? 0 : (row.value * 100 / total).round()} percent',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CScholarTextStyles.body(
                            12,
                            FontWeight.w600,
                            CScholarColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${row.value}'
                        '${total == 0 ? '' : ' · ${(row.value * 100 / total).round()}%'}',
                        style: CScholarTextStyles.body(
                          12,
                          FontWeight.w700,
                          CScholarColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(CScholarRadius.full),
                    child: SizedBox(
                      height: 8,
                      child: Stack(
                        children: [
                          Container(color: CScholarMaterial.clayDeep),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: motionDuration(
                              context,
                              CScholarDurations.slow,
                            ),
                            curve: CScholarCurves.settle,
                            builder: (context, reveal, _) =>
                                FractionallySizedBox(
                                  widthFactor: (row.value / maxValue) * reveal,
                                  child: Container(color: row.color),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Vertical bars for an ordered series (academic years), with a baseline and
/// two grid lines so a column's height can be read as a value.
class ColumnChart extends StatelessWidget {
  final List<ChartSlice> slices;
  final double height;

  const ColumnChart({super.key, required this.slices, this.height = 160});

  @override
  Widget build(BuildContext context) {
    final rows = slices.where((slice) => slice.value > 0).toList();
    if (rows.isEmpty) {
      return Text(
        'No data yet',
        style: CScholarTextStyles.body(
          12,
          FontWeight.w400,
          CScholarColors.textMuted,
        ),
      );
    }
    final maxValue = rows.fold<int>(1, (max, row) => math.max(max, row.value));
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: const _GridPainter())),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final row in rows)
                Expanded(
                  child: Semantics(
                    label: '${row.label}: ${row.value}',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${row.value}',
                            style: CScholarTextStyles.body(
                              11,
                              FontWeight.w700,
                              CScholarColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Flexible(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: motionDuration(
                                context,
                                CScholarDurations.slow,
                              ),
                              curve: CScholarCurves.settle,
                              builder: (context, reveal, _) =>
                                  FractionallySizedBox(
                                    alignment: Alignment.bottomCenter,
                                    heightFactor:
                                        (row.value / maxValue) * reveal,
                                    child: Container(
                                      width: double.infinity,
                                      constraints: const BoxConstraints(
                                        minHeight: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: row.color,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(
                                                CScholarRadius.sm,
                                              ),
                                            ),
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            row.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: CScholarTextStyles.body(
                              10,
                              FontWeight.w500,
                              CScholarColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = CScholarMaterial.rim
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => false;
}
