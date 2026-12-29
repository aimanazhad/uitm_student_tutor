import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uitm_student_tutor/pages/quiz_generator_page.dart';
import 'package:uitm_student_tutor/services/quiz_service.dart';

String fixture({int count = 5, int answer = 1}) => jsonEncode({
  'questions': List.generate(
    count,
    (i) => {
      'question': 'Question number $i?',
      'options': ['one', 'two', 'three', 'four'],
      'answer': answer,
      'explanation': 'Reason $i',
    },
  ),
});

void main() {
  test('Rejects incomplete quizzes and invalid answers', () {
    expect(() => parseQuiz(fixture(count: 4)), throwsFormatException);
    expect(() => parseQuiz(fixture(answer: 4)), throwsFormatException);
    expect(parseQuiz(fixture()).first.studentText, isNot(contains('Reason')));
  });
  testWidgets('Tutor chooses an assigned subject and previews a quiz', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(340, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    List<String> input = [];
    await tester.pumpWidget(
      MaterialApp(
        home: QuizGeneratorPage(
          subjects: const ['CSC510', 'MAT423'],
          generate: (s, t, d) async {
            input = [s, t, d];
            return parseQuiz(fixture());
          },
        ),
      ),
    );
    await tester.tap(find.text('Generate Quiz'));
    await tester.pumpAndSettle();
    expect(input, isEmpty);
    await tester.tap(find.text('CSC510').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MAT423').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Derivatives');
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate Quiz'));
    await tester.pumpAndSettle();
    expect(input, ['MAT423', 'Derivatives', 'Hard']);
    expect(find.text('Quiz Preview'), findsOneWidget);
    await tester.tap(find.text('Answer & explanation').first);
    await tester.pumpAndSettle();
    expect(find.text('Correct answer: B'), findsOneWidget);
    expect(find.text('Reason 0'), findsOneWidget);
  });
  testWidgets('No subject prevents generation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: QuizGeneratorPage(subjects: [])),
    );
    expect(find.text('Generate Quiz'), findsNothing);
    expect(find.textContaining('No teaching subjects'), findsOneWidget);
  });
}
