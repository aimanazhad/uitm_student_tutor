import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'theme_mode_notifier.dart';
import 'firebase_options.dart';
import 'pages/admin_login.dart';
import 'pages/admin_dashboard.dart';
import 'pages/login_page.dart';
import 'pages/signup_page.dart';
import 'pages/splash_page.dart';
import 'pages/student_dashboard.dart';
import 'pages/studentprofile_page.dart';
import 'pages/studenteditprofile_page.dart';
import 'pages/studentbooking_page.dart';
import 'pages/findtutor_page.dart';
import 'pages/student_notifications.dart';
import 'pages/tutor_dashboard.dart';
import 'pages/tutorbooking_page.dart';
import 'pages/tutor_profile_page.dart';
import 'pages/tutoreditprofile_page.dart';
import 'pages/student_review_page.dart';
import 'pages/forget_password.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (defaultTargetPlatform == TargetPlatform.android) {
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  }
  await loadThemePreference();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'UITM Student Tutor',
          theme: createLightTheme(),
          darkTheme: createDarkTheme(),
          themeMode: mode,
          home: const SplashPage(),
          debugShowCheckedModeBanner: false,
          routes: {
            '/login': (context) => const LoginPage(),
            '/forget-password': (context) => const ForgetPasswordPage(),
            '/signup': (context) => const SignUpPage(),
            '/student-dashboard': (context) => const StudentDashboard(),
            '/student-profile': (context) => const StudentProfilePage(),
            '/student-edit-profile': (context) =>
                const StudentEditProfilePage(),
            '/student-booking': (context) => const StudentBookingPage(),
            '/find-tutor': (context) => const FindTutorPage(),
            '/student-notifications': (context) =>
                const StudentNotificationsPage(),
            '/tutor-dashboard': (context) => const TutorDashboard(),
            '/tutor-profile': (context) => const TutorProfilePage(),
            '/tutor-edit-profile': (context) => const TutorEditProfilePage(),
            '/tutor-booking': (context) => const TutorBookingPage(),
            '/student-review': (context) {
              final args =
                  ModalRoute.of(context)?.settings.arguments
                      as Map<String, dynamic>?;
              return StudentReviewPage(
                bookingId: args?['bookingId']?.toString(),
                tutorId: args?['tutorId']?.toString(),
                tutorName: args?['tutorName']?.toString(),
                subject: args?['subject']?.toString(),
              );
            },
            '/admin-login': (context) => const AdminLoginPage(),
            '/admin-dashboard': (context) => const AdminDashboard(),
          },
        );
      },
    );
  }
}
