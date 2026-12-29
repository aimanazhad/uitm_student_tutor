import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../constants/subjects.dart';
import '../services/tutor_recommendation_service.dart';

class FindTutorPage extends StatefulWidget {
  const FindTutorPage({super.key});

  @override
  State<FindTutorPage> createState() => _FindTutorPageState();
}

class _FindTutorPageState extends State<FindTutorPage> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _learningNeedController = TextEditingController();
  final TutorRecommendationService _recommendationService =
      TutorRecommendationService();
  String _selectedSubject = 'All Subjects';
  final List<String> _subjects = kTutorFilterSubjects;
  List<Map<String, dynamic>> _filteredTutors = [];
  List<Map<String, dynamic>> _candidates = [];
  bool _subjectMatches = false;
  bool _isLoading = false;
  bool _isGettingRecommendations = false;
  bool _showingAiRecommendations = false;
  int _recommendationRequestId = 0;

  @override
  void initState() {
    super.initState();
    _loadTutors();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _learningNeedController.dispose();
    super.dispose();
  }

  Future<void> _loadTutors() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _subjectMatches = false;
      _isGettingRecommendations = false;
      _showingAiRecommendations = false;
    });
    _recommendationRequestId++;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'tutor')
          .get();

      final searchText = _searchController.text.toLowerCase().trim();
      final tutors = <Map<String, dynamic>>[];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final name = data['name']?.toString() ?? 'Unknown';

        final subjectList = <String>[];
        if (data['subjects'] is List) {
          subjectList.addAll(
            (data['subjects'] as List)
                .map((item) => item.toString())
                .where((item) => item.isNotEmpty),
          );
        }

        final subject = subjectList.isNotEmpty
            ? subjectList.join(', ')
            : (data['subject']?.toString() ?? 'Unknown');

        final subjectOptions = subjectList.isNotEmpty
            ? subjectList
            : [if (subject.isNotEmpty) subject];

        final matchesSubject =
            _selectedSubject == 'All Subjects' ||
            subjectOptions.contains(_selectedSubject) ||
            subject == _selectedSubject;

        final matchesSearch =
            searchText.isEmpty ||
            name.toLowerCase().contains(searchText) ||
            subject.toLowerCase().contains(searchText) ||
            subjectList.any((item) => item.toLowerCase().contains(searchText));

        if (!matchesSubject || !matchesSearch) {
          continue;
        }

        tutors.add({
          'id': doc.id,
          'name': name,
          'subject': subject,
          'subjects': subjectOptions,
          'rating': (data['rating'] is num)
              ? (data['rating'] as num).toDouble()
              : 0.0,
          'reviewCount': data['reviewCount'] ?? 0,
          'price': (data['price'] is num)
              ? (data['price'] as num).toDouble()
              : 50.0,
          'bio': data['bio']?.toString() ?? 'No bio available',
          'phone': data['phone']?.toString() ?? 'N/A',
          'experience': data['experience']?.toString() ?? 'Unknown',
        });
      }

      if (mounted) {
        setState(() {
          _candidates = _filteredTutors = tutors;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading tutors: $e')));
      }
    }
  }

  void _filterTutors() {
    _loadTutors();
  }

  Future<void> _getAiRecommendations() async {
    final learningNeed = _learningNeedController.text.trim();
    if (learningNeed.isEmpty) {
      _showMessage('Describe what you need help with first.');
      return;
    }
    if (_filteredTutors.isEmpty) {
      _showMessage('No tutors match the selected filters yet.');
      return;
    }

    final requestId = ++_recommendationRequestId;
    setState(() {
      _filteredTutors = _candidates;
      _subjectMatches = false;
      _isGettingRecommendations = true;
      _showingAiRecommendations = false;
    });

    try {
      final recommendations = await _recommendationService
          .recommendTutors(
            learningNeed: learningNeed,
            selectedSubject: _selectedSubject,
            tutors: _candidates,
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted || requestId != _recommendationRequestId) return;

      final tutorsById = {
        for (final tutor in _filteredTutors) tutor['id'].toString(): tutor,
      };
      final recommendedTutors = <Map<String, dynamic>>[];
      for (final recommendation in recommendations) {
        final tutor = tutorsById[recommendation.tutorId];
        if (tutor == null) continue;
        recommendedTutors.add({
          ...tutor,
          'aiReason': recommendation.reason,
          'aiScore': recommendation.score,
        });
      }

      if (recommendedTutors.isEmpty) {
        _showMessage(
          'AI could not find a suitable tutor. Try describing your need differently.',
        );
        return;
      }

      setState(() {
        _filteredTutors = recommendedTutors;
        _showingAiRecommendations = true;
      });
    } catch (error, stackTrace) {
      debugPrint('Tutor recommendation failed: $error\n$stackTrace');
      if (mounted && requestId == _recommendationRequestId) {
        final matches = _candidates
            .where(
              (tutor) => TutorRecommendationService.matchesSubject(
                learningNeed,
                (tutor['subjects'] as List).whereType<String>(),
              ),
            )
            .toList();
        if (matches.isNotEmpty) {
          setState(() {
            _filteredTutors = matches;
            _subjectMatches = true;
          });
        }
        final issue = error is TimeoutException
            ? 'AI took too long.'
            : 'AI recommendations unavailable.';
        _showMessage(
          matches.isEmpty
              ? '$issue Try filtering by subject.'
              : '$issue Showing subject matches instead.',
        );
      }
    } finally {
      if (mounted && requestId == _recommendationRequestId) {
        setState(() {
          _isGettingRecommendations = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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
          'Find Tutor',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search and Filter Section
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Bar
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search tutor name or subject...',
                      hintStyle: TextStyle(color: Theme.of(context).hintColor),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Color(0xFF6200EE),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF6200EE)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDarkMode
                              ? const Color(0xFF404040)
                              : Colors.grey[300]!,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFF6200EE),
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: isDarkMode
                          ? const Color(0xFF1E1E1E)
                          : Colors.white,
                    ),
                    style: TextStyle(
                      color: isDarkMode
                          ? const Color(0xFFE0E0E0)
                          : Colors.black87,
                    ),
                    onChanged: (value) {
                      _filterTutors();
                    },
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'AI tutor recommendations',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? const Color(0xFFE0E0E0)
                          : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _learningNeedController,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText:
                          'For example: I need help understanding recursion and prefer step-by-step examples.',
                      helperText:
                          'Describe the topic and how you prefer to learn. Avoid personal details.',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: isDarkMode
                          ? const Color(0xFF1E1E1E)
                          : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isGettingRecommendations || _isLoading
                          ? null
                          : _getAiRecommendations,
                      icon: _isGettingRecommendations
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome),
                      label: Text(
                        _isGettingRecommendations
                            ? 'Finding suitable tutors...'
                            : 'Recommend tutors with AI',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF6200EE),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Subject Filter
                  Text(
                    'Filter by Subject',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? const Color(0xFFE0E0E0)
                          : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _subjects.map((subject) {
                        final isSelected = _selectedSubject == subject;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(subject),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                _selectedSubject = subject;
                              });
                              _filterTutors();
                            },
                            backgroundColor: isDarkMode
                                ? const Color(0xFF1E1E1E)
                                : Colors.white,
                            selectedColor: const Color(0xFF6200EE),
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : (isDarkMode
                                        ? const Color(0xFFE0E0E0)
                                        : Colors.black87),
                              fontWeight: FontWeight.w500,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? const Color(0xFF6200EE)
                                  : (isDarkMode
                                        ? const Color(0xFF404040)
                                        : Colors.grey[300]!),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // Results Summary
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _subjectMatches
                    ? 'Subject matches (without AI) · ${_filteredTutors.length}'
                    : _showingAiRecommendations
                    ? 'AI recommended ${_filteredTutors.length} tutor${_filteredTutors.length != 1 ? 's' : ''}'
                    : 'Found ${_filteredTutors.length} tutor${_filteredTutors.length != 1 ? 's' : ''}',
                style: TextStyle(
                  color: isDarkMode
                      ? const Color(0xFFB0B0B0)
                      : Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Tutors List
            if (_isLoading)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(
                    color: const Color(0xFF6200EE),
                  ),
                ),
              )
            else if (_filteredTutors.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_outlined,
                        size: 64,
                        color: isDarkMode
                            ? const Color(0xFF404040)
                            : Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No tutors found',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: isDarkMode
                                  ? const Color(0xFFE0E0E0)
                                  : Colors.black87,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Try adjusting your search criteria',
                        style: TextStyle(
                          color: isDarkMode
                              ? const Color(0xFFB0B0B0)
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _filteredTutors.length,
                  itemBuilder: (context, index) {
                    final tutor = _filteredTutors[index];
                    return _buildTutorCard(tutor);
                  },
                ),
              ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorCard(Map<String, dynamic> tutor) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF404040) : Colors.transparent,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Avatar and Basic Info
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6200EE),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Center(
                    child: Text(
                      (tutor['name'] as String)
                          .split(' ')
                          .map((word) => word[0])
                          .join()
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Name and Subject
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tutor['name'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode
                              ? const Color(0xFFE0E0E0)
                              : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.blue.withValues(alpha: 0.2)
                              : Colors.blue[50],
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tutor['subject'],
                          style: TextStyle(
                            color: isDarkMode
                                ? Colors.blue[200]
                                : Colors.blue[700],
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            '${tutor['rating']} (${tutor['reviewCount']} reviews)',
                            style: TextStyle(
                              color: isDarkMode
                                  ? const Color(0xFFB0B0B0)
                                  : Colors.grey[700],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Bio
            Text(
              tutor['bio'],
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.grey[700],
                fontSize: 13,
              ),
            ),

            if (tutor['aiReason'] is String) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF2B2140)
                      : const Color(0xFFF3ECFF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 16,
                          color: Color(0xFF6200EE),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'AI match · ${tutor['aiScore']}/100 estimate',
                          style: const TextStyle(
                            color: Color(0xFF6200EE),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      tutor['aiReason'],
                      style: TextStyle(
                        color: isDarkMode
                            ? const Color(0xFFE0D7F0)
                            : Colors.black87,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Info Row
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        size: 14,
                        color: isDarkMode
                            ? const Color(0xFFB0B0B0)
                            : Colors.grey[600],
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Experience: ${tutor['experience']}',
                          style: TextStyle(
                            color: isDarkMode
                                ? const Color(0xFFB0B0B0)
                                : Colors.grey[600],
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _showTutorProfile(tutor);
                    },
                    icon: const Icon(Icons.visibility, size: 16),
                    label: const Text('View Profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF6200EE),
                      side: const BorderSide(color: Color(0xFF6200EE)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _bookTutor(tutor);
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: const Text('Book'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6200EE),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showTutorProfile(Map<String, dynamic> tutor) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF121212) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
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
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6200EE),
                    borderRadius: BorderRadius.circular(35),
                  ),
                  child: Center(
                    child: Text(
                      (tutor['name'] as String)
                          .split(' ')
                          .map((word) => word[0])
                          .join()
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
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
                        tutor['name'],
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode
                              ? const Color(0xFFE0E0E0)
                              : Colors.black,
                        ),
                      ),
                      Text(
                        tutor['subject'],
                        style: TextStyle(
                          color: isDarkMode
                              ? const Color(0xFFB0B0B0)
                              : Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            '${tutor['rating']} (${tutor['reviewCount']} reviews)',
                            style: TextStyle(
                              color: isDarkMode
                                  ? const Color(0xFFB0B0B0)
                                  : Colors.grey[700],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'About',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tutor['bio'],
              style: TextStyle(
                color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Experience', tutor['experience'], isDarkMode),
            _buildDetailRow(
              'Hourly Rate',
              'RM ${tutor['price'].toStringAsFixed(2)}/hour',
              isDarkMode,
            ),
            _buildDetailRow('Phone', tutor['phone'], isDarkMode),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _bookTutor(tutor);
                },
                icon: const Icon(Icons.calendar_today),
                label: const Text('Book This Tutor'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6200EE),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, bool isDarkMode) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isDarkMode ? const Color(0xFFB0B0B0) : Colors.grey[600],
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: isDarkMode ? const Color(0xFFE0E0E0) : Colors.black,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  void _bookTutor(Map<String, dynamic> tutor) {
    Navigator.pushNamed(
      context,
      '/student-booking',
      arguments: {
        'tutorId': tutor['id'],
        'tutorName': tutor['name'],
        'tutorSubjects': tutor['subjects'],
      },
    );
  }
}
