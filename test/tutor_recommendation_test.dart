import 'package:flutter_test/flutter_test.dart';
import 'package:uitm_student_tutor/services/tutor_recommendation_service.dart';

void main() {
  const matches = TutorRecommendationService.matchesSubject;
  test('Math requests match tutors offering MAT courses', () {
    for (final word in ['maths', 'mathematics', 'matematik']) {
      expect(matches('Help with $word?', ['CSC510', 'MAT423']), isTrue);
      expect(matches('Help with $word?', ['CSC510']), isFalse);
    }
  });

  test('Course codes match whole words only', () {
    expect(matches('Help with csc404!', ['CSC404']), isTrue);
    expect(matches('CSC4040', ['CSC404']), isFalse);
  });
}
