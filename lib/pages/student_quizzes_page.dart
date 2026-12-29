import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const _quizAvailability = Duration(hours: 24);

DateTime? _quizDeadline(Map<String, dynamic> data) {
  final createdAt = data['createdAt'];
  if (createdAt is! Timestamp) return null;
  return createdAt.toDate().add(_quizAvailability);
}

String _timeRemaining(DateTime deadline) {
  final remaining = deadline.difference(DateTime.now());
  if (remaining <= Duration.zero) return 'Expired';
  final hours = remaining.inHours;
  final minutes = remaining.inMinutes.remainder(60);
  if (hours == 0) return 'Less than 1 hour left';
  return '$hours hr $minutes min left';
}

class StudentQuizzesPage extends StatefulWidget {
  const StudentQuizzesPage({super.key});

  @override
  State<StudentQuizzesPage> createState() => _StudentQuizzesPageState();
}

class _StudentQuizzesPageState extends State<StudentQuizzesPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _quizStream;
  Timer? _expiryTicker;

  @override
  void initState() {
    super.initState();
    final cutoff = Timestamp.fromDate(
      DateTime.now().subtract(_quizAvailability),
    );
    _quizStream = FirebaseFirestore.instance
        .collection('quizzes')
        .where('published', isEqualTo: true)
        .where('createdAt', isGreaterThan: cutoff)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    _expiryTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expiryTicker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Practice Quizzes'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _quizStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load quizzes. Please try again.'),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final activeDocs = [...?snapshot.data?.docs].where((doc) {
            final deadline = _quizDeadline(doc.data());
            return deadline != null && deadline.isAfter(DateTime.now());
          }).toList();
          activeDocs.sort((a, b) {
            final aDate = a.data()['createdAt'] as Timestamp;
            final bDate = b.data()['createdAt'] as Timestamp;
            return bDate.compareTo(aDate);
          });

          if (activeDocs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No active quizzes right now. Each quiz is available for 24 hours after it is shared.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: activeDocs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final doc = activeDocs[index];
              final data = doc.data();
              final deadline = _quizDeadline(data)!;
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.quiz_outlined)),
                  title: Text(data['title']?.toString() ?? 'Practice quiz'),
                  subtitle: Text(
                    '${data['subject'] ?? 'Subject'}  •  '
                    '${data['questionCount'] ?? 0} questions\n'
                    'By ${data['tutorName'] ?? 'Tutor'}  •  ${_timeRemaining(deadline)}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          _SharedQuizDetail(quizId: doc.id, data: data),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _SharedQuizDetail extends StatefulWidget {
  const _SharedQuizDetail({required this.quizId, required this.data});

  final String quizId;
  final Map<String, dynamic> data;

  @override
  State<_SharedQuizDetail> createState() => _SharedQuizDetailState();
}

class _SharedQuizDetailState extends State<_SharedQuizDetail> {
  late final List<Map<String, dynamic>> _questions;
  late final List<int?> _answers;
  Timer? _expiryTicker;
  bool _loadingAttempt = true;
  bool _submitting = false;
  bool _submitted = false;

  DateTime? get _deadline => _quizDeadline(widget.data);
  bool get _expired => _deadline == null || !_deadline!.isAfter(DateTime.now());

  @override
  void initState() {
    super.initState();
    _questions = widget.data['questions'] is List
        ? (widget.data['questions'] as List)
              .whereType<Map>()
              .map((question) => Map<String, dynamic>.from(question))
              .toList()
        : const [];
    _answers = List<int?>.filled(_questions.length, null);
    _loadExistingAttempt();
    _expiryTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expiryTicker?.cancel();
    super.dispose();
  }

  Future<void> _loadExistingAttempt() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loadingAttempt = false);
      return;
    }
    try {
      final attempt = await FirebaseFirestore.instance
          .collection('quizzes')
          .doc(widget.quizId)
          .collection('attempts')
          .doc(user.uid)
          .get();
      if (mounted) setState(() => _submitted = attempt.exists);
    } catch (error) {
      debugPrint('Quiz attempt lookup failed: $error');
    } finally {
      if (mounted) setState(() => _loadingAttempt = false);
    }
  }

  Future<void> _submit() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _expired || _submitted || _submitting) return;
    if (_answers.any((answer) => answer == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Answer every question before submitting.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final studentDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final studentName =
          studentDoc.data()?['name']?.toString() ??
          user.displayName ??
          'Student';
      await FirebaseFirestore.instance
          .collection('quizzes')
          .doc(widget.quizId)
          .collection('attempts')
          .doc(user.uid)
          .set({
            'studentId': user.uid,
            'studentName': studentName,
            'answers': _answers.cast<int>(),
            'questionCount': _questions.length,
            'submittedAt': FieldValue.serverTimestamp(),
          });
      if (!mounted) return;
      setState(() => _submitted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your quiz answers were submitted.')),
      );
    } catch (error) {
      debugPrint('Quiz attempt submit failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _expired
                  ? 'Time is up. This quiz is no longer accepting answers.'
                  : 'Could not submit your answers. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final deadline = _deadline;
    final canAnswer = !_expired && !_submitted && !_loadingAttempt;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${data['subject'] ?? 'Subject'}  •  '
            '${data['difficulty'] ?? 'Medium'}  •  ${_questions.length} questions',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Text(
            data['title']?.toString() ?? 'Practice quiz',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text('Shared by ${data['tutorName'] ?? 'Tutor'}'),
          const SizedBox(height: 8),
          if (deadline != null)
            Text(
              _expired
                  ? 'This quiz has expired.'
                  : 'Time left: ${_timeRemaining(deadline)}',
              style: TextStyle(
                color: _expired
                    ? Colors.red
                    : Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 12),
          if (_loadingAttempt)
            const LinearProgressIndicator()
          else if (_submitted)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('You have submitted this quiz.'),
              ),
            )
          else if (_expired)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('The 24-hour answer window is over.'),
              ),
            )
          else ...[
            for (final (index, question) in _questions.indexed)
              _StudentQuestionCard(
                index: index,
                question: question,
                selectedAnswer: _answers[index],
                enabled: canAnswer,
                onChanged: (answer) => setState(() => _answers[index] = answer),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(_submitting ? 'Submitting…' : 'Submit answers'),
            ),
          ],
        ],
      ),
    );
  }
}

class _StudentQuestionCard extends StatelessWidget {
  const _StudentQuestionCard({
    required this.index,
    required this.question,
    required this.selectedAnswer,
    required this.enabled,
    required this.onChanged,
  });

  final int index;
  final Map<String, dynamic> question;
  final int? selectedAnswer;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = question['options'] is List
        ? (question['options'] as List).whereType<String>().take(4).toList()
        : const <String>[];

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Question ${index + 1}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              question['question']?.toString() ?? '',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            RadioGroup<int>(
              groupValue: selectedAnswer,
              onChanged: enabled ? onChanged : (_) {},
              child: Column(
                children: [
                  for (final (optionIndex, option) in options.indexed)
                    RadioListTile<int>(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${'ABCD'[optionIndex]}.  $option'),
                      value: optionIndex,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
