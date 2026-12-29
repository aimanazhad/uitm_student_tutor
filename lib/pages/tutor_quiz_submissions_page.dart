import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class TutorQuizSubmissionsPage extends StatelessWidget {
  const TutorQuizSubmissionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tutor = FirebaseAuth.instance.currentUser;
    if (tutor == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to review quiz submissions.')),
      );
    }

    final quizzes = FirebaseFirestore.instance
        .collection('quizzes')
        .where('tutorId', isEqualTo: tutor.uid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz submissions'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: quizzes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load your quizzes. Please try again.'),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = [...?snapshot.data?.docs];
          if (docs.isEmpty) {
            return const Center(
              child: Text('You have not published any quizzes yet.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final quiz = docs[index];
              return _QuizSubmissionGroup(quizId: quiz.id, quiz: quiz.data());
            },
          );
        },
      ),
    );
  }
}

class _QuizSubmissionGroup extends StatelessWidget {
  const _QuizSubmissionGroup({required this.quizId, required this.quiz});

  final String quizId;
  final Map<String, dynamic> quiz;

  @override
  Widget build(BuildContext context) {
    final attempts = FirebaseFirestore.instance
        .collection('quizzes')
        .doc(quizId)
        .collection('attempts')
        .snapshots();

    return Card(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: attempts,
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? const [];
          return ExpansionTile(
            leading: const CircleAvatar(child: Icon(Icons.quiz_outlined)),
            title: Text(quiz['title']?.toString() ?? 'Practice quiz'),
            subtitle: Text(
              '${quiz['subject'] ?? 'Subject'}  •  '
              '${docs.length} student submission${docs.length == 1 ? '' : 's'}',
            ),
            children: [
              if (snapshot.hasError)
                const ListTile(title: Text('Could not load submissions.'))
              else if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                )
              else if (docs.isEmpty)
                const ListTile(title: Text('No student submissions yet.'))
              else
                for (final attempt in docs)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(
                      attempt.data()['studentName']?.toString() ?? 'Student',
                    ),
                    subtitle: const Text('Tap to review answers'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _SubmissionDetail(
                          quizId: quizId,
                          quiz: quiz,
                          attempt: attempt.data(),
                        ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _SubmissionDetail extends StatelessWidget {
  const _SubmissionDetail({
    required this.quizId,
    required this.quiz,
    required this.attempt,
  });

  final String quizId;
  final Map<String, dynamic> quiz;
  final Map<String, dynamic> attempt;

  @override
  Widget build(BuildContext context) {
    final answers = attempt['answers'] is List
        ? (attempt['answers'] as List)
              .whereType<num>()
              .map((n) => n.toInt())
              .toList()
        : const <int>[];
    final questions = quiz['questions'] is List
        ? (quiz['questions'] as List)
              .whereType<Map>()
              .map((question) => Map<String, dynamic>.from(question))
              .toList()
        : const <Map<String, dynamic>>[];
    final answerKey = FirebaseFirestore.instance
        .collection('quizzes')
        .doc(quizId)
        .collection('answerKey')
        .doc('answers')
        .get();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review submission'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: answerKey,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError ||
              !snapshot.hasData ||
              !snapshot.data!.exists) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Answer key is unavailable. Older quizzes need to be published again, or Firestore rules need to be deployed.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final keyData = snapshot.data!.data() ?? {};
          final keyAnswers = keyData['answers'] is List
              ? keyData['answers'] as List
              : const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                quiz['title']?.toString() ?? 'Practice quiz',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text('Student: ${attempt['studentName'] ?? 'Student'}'),
              const SizedBox(height: 12),
              for (final (index, question) in questions.indexed)
                _ReviewedQuestion(
                  index: index,
                  question: question,
                  studentAnswer: index < answers.length ? answers[index] : -1,
                  answerKey:
                      index < keyAnswers.length && keyAnswers[index] is Map
                      ? Map<String, dynamic>.from(keyAnswers[index] as Map)
                      : const {},
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ReviewedQuestion extends StatelessWidget {
  const _ReviewedQuestion({
    required this.index,
    required this.question,
    required this.studentAnswer,
    required this.answerKey,
  });

  final int index;
  final Map<String, dynamic> question;
  final int studentAnswer;
  final Map<String, dynamic> answerKey;

  @override
  Widget build(BuildContext context) {
    final options = question['options'] is List
        ? (question['options'] as List).whereType<String>().take(4).toList()
        : const <String>[];
    final correctAnswer = answerKey['answer'] is num
        ? (answerKey['answer'] as num).toInt()
        : -1;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Question ${index + 1}'),
            const SizedBox(height: 6),
            Text(
              question['question']?.toString() ?? '',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Student answered ${_letter(studentAnswer)}',
              style: TextStyle(
                color: studentAnswer == correctAnswer
                    ? Colors.green
                    : Colors.deepOrange,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text('Correct answer ${_letter(correctAnswer)}'),
            if (correctAnswer >= 0 && correctAnswer < options.length)
              Text(options[correctAnswer]),
            if (answerKey['explanation'] is String) ...[
              const SizedBox(height: 6),
              Text(answerKey['explanation'] as String),
            ],
          ],
        ),
      ),
    );
  }

  String _letter(int answer) =>
      answer >= 0 && answer < 4 ? 'ABCD'[answer] : 'no answer';
}
