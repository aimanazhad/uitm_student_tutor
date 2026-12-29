import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'findtutor_page.dart';
import 'studdrawer_page.dart';
import 'forum_page.dart';
import 'student_quizzes_page.dart';
import '../theme_mode_notifier.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class BookingInfo {
  final String bookingId;
  final String tutorId;
  final String subject;
  final String status;
  final String dateLabel;
  final String tutorName;
  final String avatar;
  final DateTime? historyAt;
  final bool reviewRequested;
  final bool reviewed;

  BookingInfo({
    required this.bookingId,
    required this.tutorId,
    required this.subject,
    required this.status,
    required this.dateLabel,
    required this.tutorName,
    required this.avatar,
    this.historyAt,
    this.reviewRequested = false,
    this.reviewed = false,
  });
}

class _StudentDashboardState extends State<StudentDashboard> {
  static const Duration _bookingHistoryVisibleDuration = Duration(hours: 24);
  static const Duration _notificationVisibleDuration = Duration(hours: 24);
  static const Set<String> _historyStatuses = {
    'completed',
    'rejected',
    'cancelled',
  };
  static const Set<String> _approvedStatuses = {
    'confirmed',
    'live',
    'completed',
  };

  int _selectedIndex = 0;
  String _userName = 'Student';
  int _sessionCount = 0;
  int _subjectCount = 0;
  BookingInfo? _liveBooking;
  BookingInfo? _nextBooking;
  List<BookingInfo> _bookingHistory = [];
  StreamSubscription<QuerySnapshot>? _bookingSubscription;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _subscribeToBookings();
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final userData = userDoc.data() ?? {};

    if (!mounted) return;
    setState(() {
      _userName = userData['name']?.toString() ?? 'Student';
    });
  }

  void _subscribeToBookings() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _bookingSubscription = FirebaseFirestore.instance
        .collection('bookings')
        .where('studentId', isEqualTo: user.uid)
        .snapshots()
        .listen((snapshot) {
          final bookingHistory = <BookingInfo>[];
          BookingInfo? liveBooking;
          BookingInfo? nextBooking;
          var approvedSessionCount = 0;
          final approvedSubjects = <String>{};

          for (final doc in snapshot.docs) {
            final data = doc.data();
            final bookingId = doc.id;
            final tutorId = data['tutorId']?.toString() ?? '';
            final status = (data['status'] ?? '').toString().toLowerCase();
            final subject = data['subject']?.toString() ?? 'Unknown subject';
            final requestedDate = data['requestedDate'];
            final requestedTime = data['requestedTime']?.toString() ?? '';
            final tutorName = data['tutorName']?.toString() ?? 'Pending tutor';
            final reviewRequested = data['reviewRequested'] == true;
            final reviewed = data['reviewed'] == true;
            final historyAt = _historyTimestampFor(data, status);
            if (_isExpiredHistory(status, historyAt)) {
              continue;
            }
            final dateLabel = requestedDate is Timestamp
                ? '${requestedDate.toDate().day}/${requestedDate.toDate().month}/${requestedDate.toDate().year} ${requestedTime.isNotEmpty ? requestedTime : ''}'
                      .trim()
                : requestedTime.isNotEmpty
                ? requestedTime
                : 'To be scheduled';
            final avatar = subject.isNotEmpty
                ? subject.trim()[0].toUpperCase()
                : 'P';

            final bookingInfo = BookingInfo(
              bookingId: bookingId,
              tutorId: tutorId,
              subject: subject,
              status: status,
              dateLabel: dateLabel,
              tutorName: tutorName,
              avatar: avatar,
              historyAt: historyAt,
              reviewRequested: reviewRequested,
              reviewed: reviewed,
            );

            bookingHistory.add(bookingInfo);

            if (_approvedStatuses.contains(status)) {
              approvedSessionCount++;
              if (subject.trim().isNotEmpty && subject != 'Unknown subject') {
                approvedSubjects.add(subject.trim());
              }
            }

            if (liveBooking == null && status == 'live') {
              liveBooking = bookingInfo;
            }

            if (nextBooking == null &&
                (status == 'pending' || status == 'confirmed')) {
              nextBooking = bookingInfo;
            }
          }

          if (!mounted) return;
          setState(() {
            _liveBooking = liveBooking;
            _nextBooking = nextBooking;
            _bookingHistory = bookingHistory;
            _sessionCount = approvedSessionCount;
            _subjectCount = approvedSubjects.length;
          });
        });
  }

  DateTime? _historyTimestampFor(Map<String, dynamic> data, String status) {
    final timestamp = status == 'completed'
        ? data['completedAt']
        : status == 'rejected'
        ? data['rejectedAt']
        : status == 'cancelled'
        ? data['cancelledAt']
        : null;
    if (timestamp is Timestamp) {
      return timestamp.toDate();
    }

    final updatedAt = data['updatedAt'];
    if (updatedAt is Timestamp) {
      return updatedAt.toDate();
    }

    return null;
  }

  bool _isHistoryStatus(String status) {
    return _historyStatuses.contains(status);
  }

  bool _isExpiredHistory(String status, DateTime? historyAt) {
    if (!_isHistoryStatus(status) || historyAt == null) {
      return false;
    }

    return DateTime.now().difference(historyAt) >=
        _bookingHistoryVisibleDuration;
  }

  bool _isExpiredNotification(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];
    if (createdAt is! Timestamp) {
      return false;
    }

    return DateTime.now().difference(createdAt.toDate()) >=
        _notificationVisibleDuration;
  }

  Future<void> _markVisibleNotificationsRead(
    String userId,
    List<QueryDocumentSnapshot> docs,
  ) async {
    final batch = FirebaseFirestore.instance.batch();
    var writeCount = 0;

    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (_isExpiredNotification(data)) {
        batch.delete(doc.reference);
        writeCount++;
      } else if (data['read'] != true) {
        batch.update(doc.reference, {'read': true});
        writeCount++;
      }
    }

    if (writeCount > 0) {
      await batch.commit();
    }
  }

  @override
  void dispose() {
    _bookingSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: const StudentDrawerPage(),
      appBar: AppBar(
        backgroundColor: const Color(0xFF6200EE),
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white,
              child: Icon(Icons.person, color: Color(0xFF6200EE), size: 18),
            ),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        title: const Text(
          'UITM Student Tutor',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          _buildNotificationMenu(),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: appThemeMode,
            builder: (context, mode, _) => IconButton(
              icon: Icon(
                mode == ThemeMode.dark ? Icons.dark_mode : Icons.light_mode,
              ),
              onPressed: () {
                toggleTheme();
                final newMode = appThemeMode.value == ThemeMode.dark
                    ? 'Dark'
                    : 'Light';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Switched to $newMode mode'),
                    duration: const Duration(milliseconds: 800),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: _selectedIndex == 0
          ? _buildHomeTab()
          : _selectedIndex == 1
          ? _buildSearchTab()
          : _selectedIndex == 2
          ? _buildForumTab()
          : _buildBookingsTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.search),
            label: 'Find Tutor',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.forum_outlined),
            activeIcon: Icon(Icons.forum),
            label: 'Forum',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_outlined),
            activeIcon: Icon(Icons.calendar_today),
            label: 'Bookings',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Welcome Banner
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF6200EE),
                  const Color(0xFF03DAC6).withValues(alpha: 0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back, $_userName! 👋',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Find the perfect tutor for your subjects',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),

          // Quick Stats
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildStatCard(
                  icon: Icons.book_outlined,
                  title: 'Sessions',
                  value: '$_sessionCount',
                  color: Colors.blue,
                ),
                const SizedBox(width: 12),
                _buildStatCard(
                  icon: Icons.menu_book_outlined,
                  title: 'Subjects',
                  value: '$_subjectCount',
                  color: Colors.teal,
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.quiz_outlined)),
                title: const Text('Practice quizzes'),
                subtitle: const Text('Open quizzes shared by tutors'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StudentQuizzesPage()),
                ),
              ),
            ),
          ),

          if (_liveBooking != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Session',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildLiveSessionCard(
                    tutorName: _liveBooking!.tutorName,
                    subject: _liveBooking!.subject,
                    duration: 'Live now',
                    avatar: _liveBooking!.avatar,
                  ),
                ],
              ),
            ),

          if (_liveBooking != null) const SizedBox(height: 24),

          if (_nextBooking != null && _liveBooking == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next Session',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildNextSessionCard(
                    tutorName: _nextBooking!.tutorName,
                    subject: _nextBooking!.subject,
                    dateLabel: _nextBooking!.dateLabel,
                    status: _nextBooking!.status,
                    avatar: _nextBooking!.avatar,
                  ),
                ],
              ),
            ),

          if (_nextBooking != null && _liveBooking == null)
            const SizedBox(height: 24),

          if (_liveBooking == null && _nextBooking == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1E1E1E)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF404040)
                        : Colors.grey.shade200,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No active sessions yet',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your next session will appear here once you request a booking.',
                      style: TextStyle(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFFB0B0B0)
                            : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_liveBooking != null) const SizedBox(height: 24),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1E1E1E)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
            ),
          ],
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF404040)
                : Colors.grey.shade200,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFFE0E0E0)
                    : Colors.black,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFFB0B0B0)
                    : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveSessionCard({
    required String tutorName,
    required String subject,
    required String duration,
    required String avatar,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withValues(alpha: 0.15),
            blurRadius: 15,
            spreadRadius: 1,
          ),
        ],
        border: Border.all(
          color: Colors.red.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6B6B), Color(0xFFFF8E72)],
              ),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                avatar,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tutorName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subject,
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  duration,
                  style: TextStyle(color: Colors.grey[500], fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF6B6B),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'LIVE',
                  style: TextStyle(
                    color: Color(0xFFFF6B6B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextSessionCard({
    required String tutorName,
    required String subject,
    required String dateLabel,
    required String status,
    required String avatar,
  }) {
    final statusColor = status == 'confirmed'
        ? Colors.green
        : status == 'pending'
        ? Colors.orange
        : Colors.blue;
    final statusLabel = status[0].toUpperCase() + status.substring(1);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.15),
            blurRadius: 15,
            spreadRadius: 1,
          ),
        ],
        border: Border.all(
          color: statusColor.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  statusColor.withValues(alpha: 0.8),
                  statusColor.withValues(alpha: 0.5),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                avatar,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tutorName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: isDarkMode
                        ? const Color(0xFFE0E0E0)
                        : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subject,
                  style: TextStyle(
                    color: isDarkMode
                        ? const Color(0xFFB0B0B0)
                        : Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateLabel,
                  style: TextStyle(
                    color: isDarkMode
                        ? const Color(0xFF808080)
                        : Colors.grey[500],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchTab() {
    return const FindTutorPage();
  }

  Widget _buildBookingsTab() {
    final activeBookings = _bookingHistory
        .where((booking) => !_isHistoryStatus(booking.status))
        .toList();
    final previousSessions = _bookingHistory
        .where((booking) => _isHistoryStatus(booking.status))
        .toList();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Bookings',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Book a class for your subject and manage your request here.',
            style: TextStyle(
              color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.black54,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Bookings',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          if (activeBookings.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF404040)
                      : Colors.transparent,
                ),
              ),
              child: Text(
                'Your booking requests will appear here once tutors respond.',
                style: TextStyle(
                  color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.black87,
                ),
              ),
            )
          else
            Column(children: activeBookings.map(_buildBookingCard).toList()),
          const SizedBox(height: 24),
          Text(
            'Previous Sessions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          if (previousSessions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDarkMode
                      ? const Color(0xFF404040)
                      : Colors.transparent,
                ),
              ),
              child: Text(
                'Previous completed sessions will appear here after your tutor ends them.',
                style: TextStyle(
                  color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.black87,
                ),
              ),
            )
          else
            Column(children: previousSessions.map(_buildBookingCard).toList()),
        ],
      ),
    );
  }

  Widget _buildBookingCard(BookingInfo booking) {
    final statusLabel =
        booking.status[0].toUpperCase() + booking.status.substring(1);
    final statusColor = booking.status == 'confirmed'
        ? Colors.green
        : booking.status == 'completed'
        ? Colors.blue
        : booking.status == 'rejected'
        ? Colors.red
        : Colors.orange;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDarkMode
                  ? const Color(0xFF404040)
                  : Colors.grey.shade200,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    booking.avatar,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDarkMode ? Colors.blue[200] : Colors.blue,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.tutorName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDarkMode
                            ? const Color(0xFFE0E0E0)
                            : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Subject: ${booking.subject}',
                      style: TextStyle(
                        color: isDarkMode
                            ? const Color(0xFFB0B0B0)
                            : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Date: ${booking.dateLabel}',
                      style: TextStyle(
                        color: isDarkMode
                            ? const Color(0xFFB0B0B0)
                            : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (booking.reviewRequested && !booking.reviewed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pushNamed(
                    '/student-review',
                    arguments: {
                      'bookingId': booking.bookingId,
                      'tutorId': booking.tutorId,
                      'tutorName': booking.tutorName,
                      'subject': booking.subject,
                    },
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6200EE),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Review Tutor',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNotificationMenu() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return IconButton(
        icon: const Icon(Icons.notifications_outlined, color: Colors.white),
        onPressed: () {},
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final visibleDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return !_isExpiredNotification(data);
        }).toList();
        final unreadCount = visibleDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return data['read'] != true;
        }).length;

        return PopupMenuButton<String>(
          onOpened: () {
            unawaited(_markVisibleNotificationsRead(user.uid, docs));
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined, color: Colors.white),
              if (unreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        unreadCount > 9 ? '9+' : '$unreadCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          color: Colors.white,
          itemBuilder: (context) {
            if (snapshot.hasError) {
              return const [
                PopupMenuItem<String>(
                  value: 'error',
                  child: Text('Unable to load notifications'),
                ),
              ];
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const [
                PopupMenuItem<String>(
                  value: 'loading',
                  child: Text('Loading notifications...'),
                ),
              ];
            }

            if (visibleDocs.isEmpty) {
              return const [
                PopupMenuItem<String>(
                  value: 'empty',
                  child: Text('No notifications yet'),
                ),
              ];
            }

            return visibleDocs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final title = data['title']?.toString() ?? 'Notification';
              final body = data['body']?.toString() ?? '';
              final read = data['read'] as bool? ?? false;
              return PopupMenuItem<String>(
                value: doc.id,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: read ? Colors.black54 : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey[700], fontSize: 12),
                    ),
                  ],
                ),
              );
            }).toList();
          },
          onSelected: (selectedId) async {
            if (selectedId == 'loading' ||
                selectedId == 'empty' ||
                selectedId == 'error') {
              return;
            }
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('notifications')
                .doc(selectedId)
                .update({'read': true});
          },
        );
      },
    );
  }

  Widget _buildForumTab() {
    return const ForumPage();
  }
}
