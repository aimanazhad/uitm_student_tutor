import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uitm_student_tutor/pages/Premium_AI.dart';

void main() {
  for (final scale in [1.0, 1.6]) {
    testWidgets('Premium plans on a narrow phone at scale $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(300, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: scale == 1 ? ThemeData.light() : ThemeData.dark(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const PremiumAiPage(),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Pelan Semasa'), findsOneWidget);
      expect(find.text('Akan Datang'), findsOneWidget);
      final basic = tester.getCenter(find.text('RM0'));
      final premium = tester.getCenter(find.text('RM30.99'));
      if (scale == 1) {
        expect(premium.dx, greaterThan(basic.dx));
      } else {
        expect(premium.dy, greaterThan(basic.dy));
      }
    });
  }
}
