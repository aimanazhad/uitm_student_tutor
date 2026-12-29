import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'Premium_AI.dart';

class AskAiPage extends StatefulWidget {
  const AskAiPage({super.key});

  @override
  State<AskAiPage> createState() => _AskAiPageState();
}

class _AskAiPageState extends State<AskAiPage> {
  static const int _questionLimit = 5;
  static const Duration _cooldownDuration = Duration(hours: 24);
  static const String _usageDocumentId = 'current';

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isSending = false;
  bool _isUsageLoading = true;
  int _questionsUsed = 0;
  DateTime? _cooldownUntil;
  Timer? _cooldownTimer;

  DocumentReference<Map<String, dynamic>>? get _usageReference {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('aiUsage')
        .doc(_usageDocumentId);
  }

  @override
  void initState() {
    super.initState();
    _loadUsage();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _cooldownUntil != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadUsage() async {
    try {
      final reference = _usageReference;
      if (reference == null) throw StateError('Please sign in to use Tutor AI.');
      final snapshot = await reference.get();
      final data = snapshot.data();
      if (!mounted) return;
      setState(() {
        _questionsUsed = (data?['questionsUsed'] as num?)?.toInt() ?? 0;
        final lockedAt = data?['lockedAt'];
        _cooldownUntil = lockedAt is Timestamp
            ? lockedAt.toDate().add(_cooldownDuration)
            : null;
        _isUsageLoading = false;
      });
      if (_isCoolingDown) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openPremiumPage();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isUsageLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tak dapat semak kuota Tutor AI: $error')),
      );
    }
  }

  bool get _isCoolingDown =>
      _cooldownUntil != null && DateTime.now().isBefore(_cooldownUntil!);

  String get _cooldownLabel {
    final remaining = _cooldownUntil?.difference(DateTime.now());
    if (remaining == null || remaining.isNegative) return '0j 0m';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    return '${hours}j ${minutes}m ${seconds}s';
  }

  Future<void> _reserveQuestion() async {
    final reference = _usageReference;
    if (reference == null) throw StateError('Please sign in to use Tutor AI.');

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      final questionsUsed = (data?['questionsUsed'] as num?)?.toInt() ?? 0;
      final lockedAt = data?['lockedAt'];

      if (lockedAt is Timestamp) {
        final unlockTime = lockedAt.toDate().add(_cooldownDuration);
        if (DateTime.now().isBefore(unlockTime)) {
          throw StateError('Kuota habis. Cuba lagi selepas cooldown tamat.');
        }
        transaction.update(reference, {
          'questionsUsed': 1,
          'lockedAt': null,
        });
        return;
      }

      if (questionsUsed >= _questionLimit) {
        throw StateError('Kuota habis. Cuba lagi selepas cooldown tamat.');
      }

      final newCount = questionsUsed + 1;
      transaction.set(reference, {
        'questionsUsed': newCount,
        'lockedAt': newCount == _questionLimit
            ? FieldValue.serverTimestamp()
            : null,
      });
    });

    final updatedSnapshot = await reference.get();
    final updatedData = updatedSnapshot.data();
    if (!mounted) return;
    setState(() {
      _questionsUsed = (updatedData?['questionsUsed'] as num?)?.toInt() ?? 0;
      final lockedAt = updatedData?['lockedAt'];
      _cooldownUntil = lockedAt is Timestamp
          ? lockedAt.toDate().add(_cooldownDuration)
          : null;
    });
  }

  Future<void> _sendMessage() async {
    final question = _messageController.text.trim();
    if (question.isEmpty || _isSending || _isUsageLoading || _isCoolingDown) {
      return;
    }

    try {
      await _reserveQuestion();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tak dapat guna Tutor AI: $error')),
      );
      await _loadUsage();
      return;
    }

    setState(() {
      _messages.add(_ChatMessage(text: question, isUser: true));
      _isSending = true;
    });
    _messageController.clear();
    _scrollToBottom();

    try {
      final conversation = _messages
          .map((message) => '${message.isUser ? 'Student' : 'Tutor AI'}: ${message.text}')
          .join('\n');
      final model = FirebaseAI.googleAI(
        auth: FirebaseAuth.instance,
        appCheck: FirebaseAppCheck.instance,
      ).generativeModel(
        model: 'gemini-3.5-flash-lite',
        generationConfig: GenerationConfig(temperature: 0.5, maxOutputTokens: 1024),
      );
      final response = await model.generateContent([
        Content.text('''You are a friendly university study tutor. Explain concepts clearly and step by step. If a student asks for an answer to a problem, guide them through the reasoning. Be honest when unsure and do not invent facts. Keep the response focused and use the student's language when possible.

Conversation:
$conversation

Tutor AI:'''),
      ]);
      final answer = response.text?.trim();
      if (answer == null || answer.isEmpty) {
        throw Exception('Tutor AI did not return an answer. Please try again.');
      }
      if (!mounted) return;
      setState(() => _messages.add(_ChatMessage(text: answer, isUser: false)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add(
        _ChatMessage(
          text: 'Maaf, Tutor AI tak dapat menjawab sekarang. Sila cuba lagi.',
          isUser: false,
        ),
      ));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mendapatkan jawapan: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
        if (_isCoolingDown) _openPremiumPage();
      }
    }
  }

  void _openPremiumPage() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PremiumAiPage()),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tutor AI'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome, size: 52, color: Color(0xFF6200EE)),
                          const SizedBox(height: 16),
                          Text(
                            'Hai! Saya Tutor AI.',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tanya soalan tentang subjek atau topik yang sedang kau belajar.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: isDark ? Colors.white70 : Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length + (_isSending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (_isSending && index == _messages.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }
                      final message = _messages[index];
                      return Align(
                        alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: message.isUser
                                ? const Color(0xFF6200EE)
                                : (isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: SelectableText(
                            message.text,
                            style: TextStyle(color: message.isUser ? Colors.white : (isDark ? Colors.white : Colors.black87)),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _isUsageLoading
                    ? 'Semak kuota soalan...'
                    : _isCoolingDown
                    ? 'Had $_questionLimit soalan dicapai. Cuba lagi dalam ${_cooldownLabel}. Premium akan datang.'
                    : 'Soalan hari ini: $_questionsUsed/$_questionLimit',
                style: TextStyle(
                  color: _isCoolingDown
                      ? Colors.deepOrange
                      : (isDark ? Colors.white70 : Colors.black54),
                  fontSize: 12,
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !_isUsageLoading && !_isCoolingDown,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Tulis soalan kau...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending || _isUsageLoading || _isCoolingDown
                        ? null
                        : _sendMessage,
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFF6200EE)),
                    icon: const Icon(Icons.send, color: Colors.white),
                    tooltip: 'Hantar soalan',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}
