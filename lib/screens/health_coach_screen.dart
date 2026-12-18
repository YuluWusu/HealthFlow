import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../services/remote_coach_service.dart';
import '../services/voice_input.dart';
import '../theme/app_theme.dart';
import '../utils/health_coach.dart';
import 'breathing_screen.dart';
import 'heart_rate_measure_screen.dart';

class _Message {
  const _Message({
    required this.fromUser,
    required this.text,
    this.suggestions = const [],
    this.action,
    this.urgent = false,
    this.viaAi = false,
  });

  final bool fromUser;
  final String text;
  final List<String> suggestions;
  final CoachAction? action;
  final bool urgent;
  final bool viaAi;
}

/// Trợ lý AI sức khỏe: trả lời dựa trên số liệu thật của người dùng.
class HealthCoachScreen extends StatefulWidget {
  const HealthCoachScreen({super.key, this.initialQuestion});

  /// Câu hỏi tự gửi ngay khi mở màn hình (ví dụ "Tóm tắt tuần này").
  final String? initialQuestion;

  @override
  State<HealthCoachScreen> createState() => _HealthCoachScreenState();
}

class _HealthCoachScreenState extends State<HealthCoachScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Message> _messages = [];
  final VoiceInput _voice = VoiceInput();
  bool _thinking = false;
  bool _started = false;
  bool _listening = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final hello = _buildCoach().answer('xin chào');
    _messages.add(_Message(
      fromUser: false,
      text: hello.text,
      suggestions: hello.suggestions,
    ));
    final first = widget.initialQuestion;
    if (first != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(first));
    }
  }

  @override
  void dispose() {
    _voice.dispose();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  HealthCoach _buildCoach() {
    final app = AppScope.of(context);
    final user = AuthScope.of(context, listen: false).currentUser;
    return HealthCoach(
      metrics: app.health.metrics,
      heightCm: user?.heightCm,
      weightKg: user?.weightKg,
      stepsToday: app.steps.todaySteps,
      stepGoal: app.steps.goal,
    );
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final ok = await _voice.init(
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thiết bị không dùng được nhận dạng giọng nói hoặc chưa cấp quyền micro.'),
        ),
      );
      return;
    }
    setState(() => _listening = true);
    await _voice.listen(
      onResult: (text, isFinal) {
        if (!mounted) return;
        _controller.text = text;
        if (isFinal) {
          setState(() => _listening = false);
          _send(text);
        }
      },
    );
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _thinking) return;
    _controller.clear();

    final coach = _buildCoach();
    final history = [
      for (final m in _messages) (fromUser: m.fromUser, text: m.text),
    ];

    setState(() {
      _messages.add(_Message(fromUser: true, text: text));
      _thinking = true;
    });
    _scrollToEnd();

    // Luôn tính câu trả lời tại chỗ trước: có kiểm tra cấp cứu và là phương án
    // dự phòng nếu mô hình ngôn ngữ không khả dụng.
    final local = coach.answer(text);
    var reply = _Message(
      fromUser: false,
      text: local.text,
      suggestions: local.suggestions,
      action: local.action,
      urgent: local.urgent,
    );

    if (!local.urgent && RemoteCoachService.isConfigured) {
      final remote = await RemoteCoachService.ask(
        question: text,
        dataSummary: coach.summaryForPrompt(),
        history: history,
        completeResponse: true,
      );
      if (remote != null) {
        reply = _Message(
          fromUser: false,
          text: remote,
          suggestions: local.suggestions,
          action: local.action,
          viaAi: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }

    if (!mounted) return;
    setState(() {
      _messages.add(reply);
      _thinking = false;
    });
    _scrollToEnd();
  }

  void _runAction(CoachAction action) {
    final Widget page = action == CoachAction.measureHeartRate
        ? const HeartRateMeasureScreen()
        : const BreathingScreen();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final remote = RemoteCoachService.isConfigured;
    final last = _messages.isEmpty ? null : _messages.last;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14513A), Color(0xFF08241A)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: isLandscape ? 42 : kToolbarHeight,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          elevation: 0,
          title: Row(
            children: [
              const Flexible(
                child: Text(
                  'Trợ lý AI sức khỏe',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isLandscape) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    remote ? '✨ Gemini AI' : '🔒 Xử lý cục bộ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          bottom: isLandscape
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(28),
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: 8,
                      left: 16,
                      right: 16,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        remote
                            ? '✨ AI nâng cao (Gemini). Số liệu tóm tắt, không kèm tên/email, được gửi đi để tạo câu trả lời.'
                            : '🔒 Chạy ngay trên máy, số liệu không rời khỏi điện thoại.',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                itemCount: _messages.length + (_thinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length) return const _TypingBubble();
                  return _Bubble(
                    message: _messages[index],
                    onAction: _runAction,
                  );
                },
              ),
            ),
            if (last != null && !last.fromUser && last.suggestions.isNotEmpty && !_thinking)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: last.suggestions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ActionChip(
                    label: Text(last.suggestions[i]),
                    labelStyle: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.94),
                    side: BorderSide.none,
                    onPressed: () => _send(last.suggestions[i]),
                  ),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        style: const TextStyle(color: AppTheme.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Hỏi về huyết áp, giấc ngủ, nhịp tim...',
                          hintStyle: const TextStyle(
                            color: AppTheme.textSecondary,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: _listening ? 'Dừng nghe' : 'Hỏi bằng giọng nói',
                      style: IconButton.styleFrom(
                        backgroundColor: _listening ? AppTheme.danger : Colors.white,
                      ),
                      onPressed: _thinking ? null : _toggleVoice,
                      icon: Icon(
                        _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                        color: _listening ? Colors.white : AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: AppTheme.primary),
                      onPressed: _thinking ? null : () => _send(_controller.text),
                      icon: const Icon(Icons.send_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onAction});

  final _Message message;
  final void Function(CoachAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final mine = message.fromUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.82;
    final background = mine
        ? AppTheme.primary
        : message.urgent
            ? const Color(0xFFFFE4E4)
            : Colors.white.withValues(alpha: 0.96);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
          border: message.urgent ? Border.all(color: AppTheme.danger, width: 1.4) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.viaAi)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  '✨ AI',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            Text(
              message.text,
              style: TextStyle(
                height: 1.4,
                fontSize: 14,
                color: mine ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            if (message.action != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () => onAction(message.action!),
                icon: Icon(
                  message.action == CoachAction.breathing
                      ? Icons.self_improvement_rounded
                      : Icons.monitor_heart_outlined,
                  size: 18,
                ),
                label: Text(
                  message.action == CoachAction.breathing
                      ? 'Thở thư giãn ngay'
                      : 'Đo nhịp tim bằng camera',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const SizedBox(
          width: 36,
          height: 14,
          child: LinearProgressIndicator(
            color: AppTheme.primary,
            backgroundColor: Colors.transparent,
          ),
        ),
      ),
    );
  }
}
