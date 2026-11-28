import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/presentation/widgets/common/analytics_charts.dart';
import 'package:frontend/presentation/widgets/common/status_chips.dart';

Widget _host(Widget child) => MaterialApp(
  home: MediaQuery(
    // The chart reveal must snap, not gate the data behind an animation.
    data: const MediaQueryData(disableAnimations: true),
    child: Scaffold(
      body: Center(child: SizedBox(width: 600, child: child)),
    ),
  ),
);

void main() {
  test('program colours are deterministic and distinct for the CEIT set', () {
    final bsit = CScholarColors.chartColorFor('BSIT');
    expect(CScholarColors.chartColorFor(' bsit '), bsit);

    final bsee = CScholarColors.chartColorFor('BSEE');
    final bscpe = CScholarColors.chartColorFor('BSCpE');
    expect({bsit, bsee, bscpe}.length, 3);

    // Admin labels the bars with the full program name; the same program must
    // not change colour when the label changes from code to name.
    expect(
      CScholarColors.chartColorFor(
        'Bachelor of Science in Information Technology',
      ),
      bsit,
    );
    expect(
      CScholarColors.chartColorFor(
        'Bachelor of Science in Electrical Engineering',
      ),
      bsee,
    );
    expect(
      CScholarColors.chartColorFor(
        'Bachelor of Science in Computer Engineering',
      ),
      bscpe,
    );
  });

  test('a status keeps one colour in the badge and in the chart', () {
    // Approved was green in the analytics ring while the Theses / Capstone
    // badge painted it lilac. Same word, two colours. This pins the chart fill
    // to the chip foreground so the pair can never drift again.
    const statuses = ['published', 'approved', 'draft', 'archived'];
    for (final status in statuses) {
      expect(
        CScholarColors.statusFill[status],
        ThesisStatusStyle.of(status).fg,
        reason: '$status paints one colour as a badge and another in a chart',
      );
    }
    expect(CScholarColors.statusFill['approved'], CScholarColors.violetInk);
  });

  test('the year ramp ends on the strongest step', () {
    expect(
      CScholarColors.yearColor(0, 4),
      isNot(CScholarColors.yearColor(3, 4)),
    );
    expect(CScholarColors.yearColor(2, 1), CScholarColors.yearColor(0, 1));
  });

  testWidgets('donut shows totals, percentages and a hover readout', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const DonutChart(
          centerLabel: 'studies',
          slices: [
            ChartSlice(label: 'Published', value: 20, color: Color(0xFF174F3D)),
            ChartSlice(label: 'Draft', value: 10, color: Color(0xFFA63E25)),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('30'), findsOneWidget);
    expect(find.text('studies'), findsOneWidget);
    expect(find.text('20 · 67%'), findsOneWidget);
    expect(find.text('10 · 33%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bars print a share beside every count', (tester) async {
    await tester.pumpWidget(
      _host(
        const AnalyticsBars(
          slices: [
            ChartSlice(label: 'BSIT', value: 3, color: Color(0xFF174F3D)),
            ChartSlice(label: 'BSEE', value: 1, color: Color(0xFF5B5194)),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('3 · 75%'), findsOneWidget);
    expect(find.text('1 · 25%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'year columns keep their labels and values under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const ColumnChart(
            slices: [
              ChartSlice(
                label: '2023-2024',
                value: 2,
                color: Color(0xFF174F3D),
              ),
              ChartSlice(
                label: '2024-2025',
                value: 4,
                color: Color(0xFF0F3B2E),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.text('2023-2024'), findsOneWidget);
      expect(find.text('2024-2025'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
