import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class TutorProfilePage extends StatefulWidget {
  const TutorProfilePage({super.key});

  @override
  State<TutorProfilePage> createState() => _TutorProfilePageState();
}

class _TutorProfilePageState extends State<TutorProfilePage> {
  static const Set<String> _approvedStatuses = {
    'confirmed',
    'live',
    'completed',
  };

  String name = 'Loading...';
  String matric = 'Loading...';
  String email = 'Loading...';
  String phoneNumber = 'Loading...';
  String specialization = 'Loading...';
  String bio = 'Loading...';
  double rating = 0.0;
  int studentsTaught = 0;
  String status = 'Tutor';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final bookingSnapshot = await FirebaseFirestore.instance
        .collection('bookings')
        .where('tutorId', isEqualTo: user.uid)
        .get();
    final approvedStudentIds = <String>{};
    for (final booking in bookingSnapshot.docs) {
      final data = booking.data();
      final bookingStatus = data['status']?.toString().toLowerCase() ?? '';
      final studentId = data['studentId']?.toString() ?? '';
      if (_approvedStatuses.contains(bookingStatus) && studentId.isNotEmpty) {
        approvedStudentIds.add(studentId);
      }
    }

    if (!mounted) return;

    setState(() {
      name = doc.data()?['name']?.toString() ?? 'No name';
      matric = doc.data()?['matric']?.toString() ?? 'No matric';
      email = doc.data()?['email']?.toString() ?? 'No email';
      phoneNumber = doc.data()?['phone']?.toString() ?? 'No phone';
      specialization = doc.data()?['subject']?.toString() ?? 'Not specified';
      bio = doc.data()?['bio']?.toString() ?? 'No bio available';
      rating = doc.data()?['rating'] is num
          ? (doc.data()?['rating'] as num).toDouble()
          : 0.0;
      studentsTaught = approvedStudentIds.length;
      status = (doc.data()?['role']?.toString() ?? 'tutor').toUpperCase();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF121212) : Colors.grey[50],
      appBar: AppBar(
        backgroundColor: const Color(0xFF6200EE),
        elevation: 0,
        title: const Text(
          'Tutor Profile',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile Content
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Profile Title
                  Center(
                    child: Text(
                      'PROFILE',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: isDarkMode ? const Color(0xFFB0B0B0) : null,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Avatar with initial
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6200EE), Color(0xFF03DAC6)],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'T',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Profile Information Card
                  Container(
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF1E1E1E)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: isDarkMode
                              ? Colors.black.withValues(alpha: 0.6)
                              : Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildProfileField('Name:', name, isDarkMode),
                        const SizedBox(height: 16),
                        _buildProfileField('Matric:', matric, isDarkMode),
                        const SizedBox(height: 16),
                        _buildProfileField('Email:', email, isDarkMode),
                        const SizedBox(height: 16),
                        _buildProfileField(
                          'Phone No:',
                          phoneNumber,
                          isDarkMode,
                        ),
                        const SizedBox(height: 16),
                        _buildProfileField(
                          'Specialization:',
                          specialization,
                          isDarkMode,
                        ),
                        const SizedBox(height: 16),
                        _buildProfileField('Bio:', bio, isDarkMode),
                        const SizedBox(height: 16),
                        _buildProfileField('Status:', status, isDarkMode),
                        const SizedBox(height: 20),
                        // Stats Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildStatItem(
                              'Students',
                              studentsTaught.toString(),
                            ),
                            _buildRatingItem(
                              'Rating',
                              rating.toStringAsFixed(1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Edit Profile Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        await Navigator.of(
                          context,
                        ).pushNamed('/tutor-edit-profile');
                        _loadProfile();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6200EE),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Edit Profile',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Log Out Button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        _showLogoutConfirmation(context);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF6200EE),
                        side: const BorderSide(
                          color: Color(0xFF6200EE),
                          width: 2,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Log Out',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileField(String label, String value, bool isDarkMode) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.grey,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF6200EE),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildRatingItem(String label, String value) {
    return Column(
      children: [
        Row(
          children: [
            const Icon(Icons.star, color: Colors.amber, size: 16),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6200EE),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text('Are you sure you want to log out?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(context);
                await FirebaseAuth.instance.signOut();
                if (!mounted) return;
                navigator.pop();
                navigator.pushReplacementNamed('/login');
              },
              child: const Text('Log Out', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }
}
