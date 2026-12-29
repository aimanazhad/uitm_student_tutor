import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/quiz_service.dart';

const _blue = Color(0xFF2645C8);
const _gradient = LinearGradient(
  colors: [Color(0xFF5031CE), _blue, Color(0xFF0069BC)],
);

class QuizGeneratorTile extends StatelessWidget {
  const QuizGeneratorTile({
    super.key,
    required this.subjects,
    this.tutorName = 'Tutor',
  });
  final List<String> subjects;
  final String tutorName;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: _gradient),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          textColor: Colors.white,
          iconColor: Colors.white,
          leading: const CircleAvatar(
            backgroundColor: Colors.white24,
            child: Icon(Icons.auto_awesome, color: Colors.white),
          ),
          title: const Text(
            'AI Quiz Generator',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: const Text('Create a quiz from your prompt'),
          trailing: const Icon(Icons.arrow_forward_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  QuizGeneratorPage(subjects: subjects, tutorName: tutorName),
            ),
          ),
        ),
      ),
    );
  }
}

class QuizGeneratorPage extends StatefulWidget {
  const QuizGeneratorPage({
    super.key,
    required this.subjects,
    this.tutorName = 'Tutor',
    this.generate = generateQuiz,
  });
  final List<String> subjects;
  final String tutorName;
  final Future<List<QuizQuestion>> Function(String, String, String) generate;

  @override
  State<QuizGeneratorPage> createState() => _QuizGeneratorPageState();
}

class _QuizGeneratorPageState extends State<QuizGeneratorPage> {
  final _topic = TextEditingController();
  late String? _subject = widget.subjects.firstOrNull;
  String _difficulty = 'Medium';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final subject = _subject;
    if (_busy || subject == null) return;
    final topic = _topic.text.trim();
    if (topic.isEmpty) {
      setState(() => _error = 'Enter a topic to generate your quiz.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final questions = await widget
          .generate(subject, topic, _difficulty)
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _QuizPreview(
            questions: questions,
            subject: subject,
            topic: topic,
            difficulty: _difficulty,
            tutorName: widget.tutorName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _error = switch (e) {
        TimeoutException() => 'Generation took too long. Try a narrower topic.',
        FormatException() =>
          'AI returned an incomplete quiz. Please try again.',
        _ => 'Could not generate a quiz. Check your connection and try again.',
      };
      debugPrint('Quiz generation failed: ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(
      context,
    ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Quiz Generator'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: _gradient,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.quiz_outlined, color: Colors.white, size: 32),
                      SizedBox(height: 16),
                      Text(
                        'Create a quiz',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 24,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Ask for 1–20 questions in your prompt. Defaults to 5 when you do not specify a count.',
                        style: TextStyle(color: Colors.white, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (widget.subjects.isEmpty)
                  const Text(
                    'No teaching subjects found. Add a subject to your tutor profile first.',
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue: _subject,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final s in widget.subjects)
                        DropdownMenuItem(value: s, child: Text(s)),
                    ],
                    onChanged: _busy
                        ? null
                        : (s) => setState(() => _subject = s),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _topic,
                    enabled: !_busy,
                    maxLength: 180,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Topic',
                      hintText: 'e.g. Create 10 questions about inheritance',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  Text('Difficulty', style: heading),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final level in ['Easy', 'Medium', 'Hard'])
                        ChoiceChip(
                          label: Text(level),
                          selected: _difficulty == level,
                          onSelected: _busy
                              ? null
                              : (_) => setState(() => _difficulty = level),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _blue,
                      minimumSize: const Size(0, 52),
                    ),
                    onPressed: _busy ? null : _generate,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome),
                    label: Text(_busy ? 'Generating quiz…' : 'Generate Quiz'),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'Only the subject, topic and difficulty are sent to AI. Leave out student details.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuizPreview extends StatefulWidget {
  const _QuizPreview({
    required this.questions,
    required this.subject,
    required this.topic,
    required this.difficulty,
    required this.tutorName,
  });
  final List<QuizQuestion> questions;
  final String subject, topic, difficulty, tutorName;

  @override
  State<_QuizPreview> createState() => _QuizPreviewState();
}

class _QuizPreviewState extends State<_QuizPreview> {
  bool _publishing = false;
  bool _published = false;

  List<QuizQuestion> get questions => widget.questions;
  String get subject => widget.subject;
  String get topic => widget.topic;
  String get difficulty => widget.difficulty;

  Future<void> _copy(BuildContext context) async {
    final text = [
      '$subject · $topic',
      for (final (i, q) in questions.indexed) '${i + 1}. ${q.studentText}',
    ].join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Questions copied without answers.')),
      );
    }
  }

  Future<void> _publish() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _publishing || _published) return;

    setState(() => _publishing = true);
    try {
      final firestore = FirebaseFirestore.instance;
      final quizRef = firestore.collection('quizzes').doc();
      final batch = firestore.batch();
      batch.set(quizRef, {
        'title': topic,
        'subject': subject,
        'difficulty': difficulty,
        'tutorId': user.uid,
        'tutorName': widget.tutorName,
        'questionCount': questions.length,
        'questions': [
          for (final question in questions)
            {'question': question.question, 'options': question.options},
        ],
        'published': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(quizRef.collection('answerKey').doc('answers'), {
        'answers': [
          for (final question in questions)
            {'answer': question.answer, 'explanation': question.explanation},
        ],
      });
      await batch.commit();
      if (!mounted) return;
      setState(() => _published = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Quiz published. Students can now find it.'),
        ),
      );
    } catch (error) {
      debugPrint('Quiz publishing failed: $error');
      if (mounted) {
        final message =
            error is FirebaseException && error.code == 'permission-denied'
            ? 'Firestore rules need to be deployed before quizzes can be shared.'
            : 'Could not publish the quiz. Please try again.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Preview'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '$subject  •  $difficulty  •  ${questions.length} questions',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  topic,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _published
                      ? 'Students can open this quiz from Practice quizzes.'
                      : 'Review the answers, then publish this quiz for students.',
                ),
                const SizedBox(height: 14),
                for (final (i, q) in questions.indexed)
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Question ${i + 1}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(q.question, style: theme.textTheme.titleMedium),
                          for (final (j, option) in q.options.indexed)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text('${'ABCD'[j]}.  $option'),
                            ),
                          const SizedBox(height: 8),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: const EdgeInsets.only(bottom: 12),
                            title: const Text('Answer & explanation'),
                            expandedCrossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Correct answer: ${'ABCD'[q.answer]}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(q.explanation),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                onPressed: _publishing || _published ? null : _publish,
                icon: _publishing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(_published ? Icons.check : Icons.publish),
                label: Text(
                  _published
                      ? 'Published for students'
                      : _publishing
                      ? 'Publishing…'
                      : 'Publish quiz to students',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _copy(context),
                icon: const Icon(Icons.copy),
                label: const Text('Copy questions only'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
