import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'studentprofile_page.dart';
import 'findtutor_page.dart';
import 'Ask_ai.dart';
import 'Premium_AI.dart';

class StudentDrawerPage extends StatefulWidget {
  const StudentDrawerPage({super.key, this.userName});

  final String? userName;

  @override
  State<StudentDrawerPage> createState() => _StudentDrawerPageState();
}

class _StudentDrawerPageState extends State<StudentDrawerPage> {
  String _userName = 'Student';

  @override
  void initState() {
    super.initState();
    if (widget.userName == null) _loadUserName();
  }

  Future<void> _loadUserName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = doc.data();
    if (data != null && data['name'] != null) {
      if (!mounted) return;
      setState(() {
        _userName = data['name'].toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Drawer(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          bottomLeft: Radius.circular(20),
        ),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Color(0xFF6200EE)),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.person,
                      color: Color(0xFF6200EE),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.userName ?? _userName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Quick access to your account',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline, color: Color(0xFF6200EE)),
            title: Text(
              'Profile',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudentProfilePage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.calendar_today_outlined,
              color: Color(0xFF6200EE),
            ),
            title: Text(
              'Bookings',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FindTutorPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.rate_review_outlined,
              color: Color(0xFF6200EE),
            ),
            title: Text(
              'Review Tutor',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/student-review');
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome, color: Color(0xFF6200EE)),
            title: Text(
              'AI Services',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AskAiPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.workspace_premium_outlined,
              color: Color(0xFF6200EE),
            ),
            title: Text(
              'Premium AI',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PremiumAiPage()),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.redAccent),
            title: Text(
              'Logout',
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (route) => false,
              );
            },
          ),
        ],
      ),
    );
  }
}
