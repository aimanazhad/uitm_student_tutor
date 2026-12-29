import 'package:flutter_test/flutter_test.dart';
import 'package:uitm_student_tutor/main.dart';
import 'package:uitm_student_tutor/pages/splash_page.dart';
import 'package:uitm_student_tutor/pages/welcome_page.dart';

void main() {
  testWidgets('Splash screen transitions to the welcome page', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(SplashPage), findsNothing);
    expect(find.byType(WelcomePage), findsOneWidget);
  });
}
