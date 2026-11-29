import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class TutorReviewPage extends StatefulWidget {
  const TutorReviewPage({super.key});

  @override
  State<TutorReviewPage> createState() => _TutorReviewPageState();
}

class _TutorReviewPageState extends State<TutorReviewPage> {
  late Future<List<_TutorReview>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _reviewsFuture = _loadReviews();
  }

  Future<List<_TutorReview>> _loadReviews() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snapshot = await FirebaseFirestore.instance
        .collection('reviews')
        .where('tutorId', isEqualTo: user.uid)
        .get();

    final reviews = <_TutorReview>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      var studentName = data['studentName']?.toString() ?? '';

      if (studentName.isEmpty) {
        studentName = await _loadStudentNameFromBooking(
          data['bookingId']?.toString() ?? '',
        );
      }

      reviews.add(
        _TutorReview(
          id: doc.id,
          studentName: studentName.isNotEmpty ? studentName : 'Unknown Student',
          subject: data['subject']?.toString() ?? 'Not specified',
          comment: data['review']?.toString() ?? '',
          rating: data['rating'] is num
              ? (data['rating'] as num).toDouble()
              : 0.0,
          createdAt: data['createdAt'] is Timestamp
              ? (data['createdAt'] as Timestamp).toDate()
              : null,
        ),
      );
    }

    reviews.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });

    return reviews;
  }

  Future<String> _loadStudentNameFromBooking(String bookingId) async {
    if (bookingId.isEmpty) return '';

    final bookingDoc = await FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId)
        .get();
    final bookingData = bookingDoc.data();
    return bookingData?['studentName']?.toString() ?? '';
  }

  void _refreshReviews() {
    setState(() {
      _reviewsFuture = _loadReviews();
    });
  }

  void _showReviewDetails(_TutorReview review) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Container(
            decoration: BoxDecoration(
              color: isDarkMode ? const Color(0xFF121212) : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF404040)
                            : Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFF6200EE),
                        child: Text(
                          review.initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              review.studentName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDarkMode
                                    ? const Color(0xFFE0E0E0)
                                    : Colors.black,
                              ),
                            ),
                            Text(
                              review.subject,
                              style: TextStyle(
                                color: isDarkMode
                                    ? const Color(0xFFB0B0B0)
                                    : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      _RatingBadge(rating: review.rating),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Comment',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? const Color(0xFFE0E0E0)
                          : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    review.comment.isNotEmpty
                        ? review.comment
                        : 'No comment provided.',
                    style: TextStyle(
                      color: isDarkMode
                          ? const Color(0xFFB0B0B0)
                          : Colors.grey[800],
                      height: 1.4,
                    ),
                  ),
                  if (review.dateLabel.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      review.dateLabel,
                      style: TextStyle(
                        color: isDarkMode
                            ? const Color(0xFFB0B0B0)
                            : Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      color: const Color(0xFF6200EE),
      onRefresh: () async => _refreshReviews(),
      child: FutureBuilder<List<_TutorReview>>(
        future: _reviewsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6200EE)),
            );
          }

          if (snapshot.hasError) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _EmptyReviewsMessage(
                  icon: Icons.error_outline,
                  title: 'Unable to load reviews',
                  subtitle: 'Please try again later.',
                  isDarkMode: isDarkMode,
                ),
              ],
            );
          }

          final reviews = snapshot.data ?? [];
          if (reviews.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _EmptyReviewsMessage(
                  icon: Icons.rate_review_outlined,
                  title: 'No reviews yet',
                  subtitle:
                      'Student reviews will appear here after they submit feedback.',
                  isDarkMode: isDarkMode,
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Student Reviews',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap a review to read the full student comment.',
                style: TextStyle(
                  color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.black54,
                ),
              ),
              const SizedBox(height: 20),
              ...reviews.map(
                (review) => _ReviewCard(
                  review: review,
                  onTap: () => _showReviewDetails(review),
                  isDarkMode: isDarkMode,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TutorReview {
  final String id;
  final String studentName;
  final String subject;
  final String comment;
  final double rating;
  final DateTime? createdAt;

  const _TutorReview({
    required this.id,
    required this.studentName,
    required this.subject,
    required this.comment,
    required this.rating,
    required this.createdAt,
  });

  String get initials {
    final words = studentName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'S';
    return words.take(2).map((word) => word[0]).join().toUpperCase();
  }

  String get dateLabel {
    final date = createdAt;
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _ReviewCard extends StatelessWidget {
  final _TutorReview review;
  final VoidCallback onTap;
  final bool isDarkMode;

  const _ReviewCard({
    required this.review,
    required this.onTap,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDarkMode ? const Color(0xFF404040) : Colors.grey.shade200,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFF6200EE).withValues(alpha: 0.1),
              child: Text(
                review.initials,
                style: const TextStyle(
                  color: Color(0xFF6200EE),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review.studentName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? const Color(0xFFE0E0E0)
                          : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    review.comment.isNotEmpty
                        ? review.comment
                        : 'No comment provided.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDarkMode
                          ? const Color(0xFFB0B0B0)
                          : Colors.grey[700],
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    review.subject,
                    style: TextStyle(
                      color: isDarkMode
                          ? const Color(0xFFB0B0B0)
                          : Colors.grey[500],
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _RatingBadge(rating: review.rating),
          ],
        ),
      ),
    );
  }
}

class _RatingBadge extends StatelessWidget {
  final double rating;

  const _RatingBadge({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star, color: Colors.amber, size: 16),
          const SizedBox(width: 3),
          Text(
            rating.toStringAsFixed(1),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _EmptyReviewsMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDarkMode;

  const _EmptyReviewsMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF404040) : Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: const Color(0xFF6200EE)),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
