import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/presentation/widgets/common/cscholar_footer.dart';

const _copy = 'Caraga State University · CEIT Campus Portal';

Widget _host(Widget child, {double width = 900}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);

void main() {
  testWidgets('the footer is the compact campus line', (tester) async {
    await tester.pumpWidget(_host(const CScholarFooter()));

    expect(find.text(_copy), findsOneWidget);
    // The long affiliation sentence belongs to the retired full lockup; if it
    // comes back, the login and the student pages are describing two products
    // again.
    expect(
      find.textContaining('College of Engineering and Information Technology'),
      findsNothing,
    );

    final glyph = tester.widget<Icon>(find.byIcon(Icons.school));
    expect(glyph.size, 14);
    expect(glyph.color, CScholarColors.primaryGreen);

    final text = tester.widget<Text>(find.text(_copy));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.style?.fontWeight, FontWeight.w500);
  });

  testWidgets('a narrow surface ellipsizes instead of overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const CScholarFooter(), width: 180));

    expect(tester.takeException(), isNull);
    expect(find.text(_copy), findsOneWidget);
  });

  test('every caller uses the one footer, not a variant', () {
    // The footer used to take a `compact` flag: login rendered one lockup and
    // student pages another. With a single final footer the flag is gone, so a
    // caller that still passes it would not compile — but a future variant
    // added under a new name would. Pin the call sites the flow actually uses.
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .map((file) => file.readAsStringSync())
        .join('\n');

    expect(
      RegExp(r'CScholarFooter\(\s*compact').hasMatch(sources),
      isFalse,
      reason: 'the footer has no compact/full split any more',
    );

    for (final path in const [
      'lib/presentation/widgets/common/auth_shell.dart',
      'lib/presentation/widgets/mobile/mobile_auth.dart',
      'lib/presentation/screens/student/student_dashboard_screen.dart',
      'lib/presentation/screens/student/profile_screen.dart',
      'lib/presentation/screens/student/saved_theses_screen.dart',
      'lib/presentation/screens/repository/repository_screen.dart',
    ]) {
      final text = File(path).readAsStringSync();
      expect(
        text.contains('CScholarFooter('),
        isTrue,
        reason: '$path must end on the shared footer',
      );
    }
  });
}
