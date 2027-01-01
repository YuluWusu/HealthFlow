import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../services/audio_service.dart';
import '../data/pose_exercise_catalog.dart';
import '../models/pose_metrics.dart';

/// Quyết định lời nhắc giọng nói tách biệt để kiểm chứng độc lập, không phụ thuộc UI hay TTS engine.
@immutable
class VoiceCueDecision {
  final String key;
  final String text;
  final bool isMilestone;

  const VoiceCueDecision({
    required this.key,
    required this.text,
    this.isMilestone = false,
  });
}

/// Dịch vụ phản hồi giọng nói thời gian thực 100% Offline cho Camera tập luyện:
/// - Dùng `flutter_tts` ưu tiên tiếng Việt (`vi-VN`), fallback an toàn sang âm thanh `AudioService`
///   khi thiết bị chưa cài gói TTS tiếng Việt hoặc chạy trên môi trường không hỗ trợ.
/// - Lọc lỗi bền vững (Debounce ~0.9s) và chống spam (Cooldown 3.5s toàn cục, 5.0s lặp cùng lỗi).
/// - Mọi lệnh phát đều bất đồng bộ hoàn toàn, không chặn luồng 30 FPS của camera.
class PoseVoiceCoachService {
  PoseVoiceCoachService({
    FlutterTts? tts,
    Future<void> Function()? fallbackBeep,
    String? userId,
  }) : _tts = tts ?? FlutterTts(),
       _fallbackBeep = fallbackBeep ?? (() => AudioService().playDing()),
       _userId = (userId == null || userId.trim().isEmpty) ? null : userId.trim();

  static const String _prefKey = 'pose_voice_coach_enabled_v1';

  final String? _userId;

  String get _scopedPrefKey =>
      _userId == null ? _prefKey : '${_prefKey}_$_userId';

  static const Duration faultDebounce = Duration(milliseconds: 900);
  static const Duration minCueGap = Duration(milliseconds: 3500);
  static const Duration sameFaultRepeatGap = Duration(milliseconds: 5000);

  static const List<int> _plankMilestonesSec = <int>[15, 30, 60];
  static const List<int> _frontLeverMilestonesSec = <int>[3, 5, 10];

  final FlutterTts _tts;
  final Future<void> Function() _fallbackBeep;

  final ValueNotifier<bool> voiceEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);

  bool _initialized = false;
  bool _ttsAvailable = false;
  bool _disposed = false;
  Timer? _speakingSafetyTimer;

  // Trạng thái debounce & cooldown.
  String? _pendingFaultKey;
  DateTime? _pendingFaultStart;
  DateTime? _lastSpokenAt;
  final Map<String, DateTime> _lastFaultSpokenAt = <String, DateTime>{};
  final Set<int> _announcedMilestonesSec = <int>{};

  Future<void> init() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedPrefKey;
      final saved = prefs.containsKey(key)
          ? prefs.getBool(key)
          : (key == _prefKey ? null : prefs.getBool(_prefKey));
      if (saved != null && !_disposed) {
        voiceEnabled.value = saved;
      }
    } catch (_) {}

    try {
      final isViAvailable = await _isVietnameseTtsAvailable();
      if (_disposed) return;
      if (isViAvailable) {
        await _tts.setLanguage('vi-VN');
        await _tts.setSpeechRate(0.52);
        await _tts.setPitch(1.0);
        await _tts.setVolume(1.0);
        await _tts.awaitSpeakCompletion(false);

        _tts.setStartHandler(() {
          if (!_disposed) isSpeaking.value = true;
        });
        _tts.setCompletionHandler(() {
          _clearSpeakingFlag();
        });
        _tts.setCancelHandler(() {
          _clearSpeakingFlag();
        });
        _tts.setErrorHandler((_) {
          _clearSpeakingFlag();
        });
        _ttsAvailable = true;
      } else {
        _ttsAvailable = false;
      }
    } catch (_) {
      _ttsAvailable = false;
    }
  }

  Future<bool> _isVietnameseTtsAvailable() async {
    try {
      final raw = await _tts.isLanguageAvailable('vi-VN');
      if (raw is bool) return raw;
      if (raw is num) return raw != 0;
      if (raw is String) {
        return raw.toLowerCase() == 'true' || raw == '1';
      }
    } catch (_) {}
    // Thử gọi trực tiếp setLanguage như bước dự phòng vì một số OEM trả null ở isLanguageAvailable.
    try {
      final res = await _tts.setLanguage('vi-VN');
      if (res is num) return res == 1;
      if (res is bool) return res;
    } catch (_) {}
    return false;
  }

  void _clearSpeakingFlag() {
    _speakingSafetyTimer?.cancel();
    _speakingSafetyTimer = null;
    if (!_disposed) {
      isSpeaking.value = false;
    }
  }

  /// Đặt lại trạng thái lọc lỗi & mốc thành tích khi đổi bài tập hoặc reset buổi tập.
  void resetSession() {
    _pendingFaultKey = null;
    _pendingFaultStart = null;
    _lastSpokenAt = null;
    _lastFaultSpokenAt.clear();
    _announcedMilestonesSec.clear();
  }

  Future<void> toggleVoice() => setVoiceEnabled(!voiceEnabled.value);

  Future<void> setVoiceEnabled(bool enabled) async {
    if (_disposed) return;
    voiceEnabled.value = enabled;
    if (!enabled) {
      await stop();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_scopedPrefKey, enabled);
    } catch (_) {}
  }

  /// Xử lý từng khung hình camera hoàn toàn bất đồng bộ (không block `_isProcessingFrame`).
  void onFrame({
    required PoseExerciseType exercise,
    required PoseMetrics prev,
    required PoseMetrics next,
    DateTime? now,
  }) {
    if (_disposed || !voiceEnabled.value) return;
    final cue = evaluateFrame(
      exercise: exercise,
      prev: prev,
      next: next,
      now: now ?? DateTime.now(),
    );
    if (cue != null) {
      unawaited(_speakAsync(cue));
    }
  }

  /// Đánh giá thuần logic xem khung hình hiện tại có phát sinh lời nhắc nào không.
  VoiceCueDecision? evaluateFrame({
    required PoseExerciseType exercise,
    required PoseMetrics prev,
    required PoseMetrics next,
    required DateTime now,
  }) {
    // 1. Ưu tiên mốc thành tích mỗi 5 nhịp (Hít đất / Squat / Kéo xà).
    if (!exercise.isHoldBased &&
        next.reps > prev.reps &&
        next.reps > 0 &&
        next.reps % 5 == 0) {
      final text = next.reps == 5 ? '5 cái, rất tốt!' : '${next.reps} cái!';
      final cue = VoiceCueDecision(
        key: 'rep_milestone_${next.reps}',
        text: text,
        isMilestone: true,
      );
      if (_canEmitGlobal(now, overrideSameGap: true)) {
        _markSpoken(cue.key, now);
        return cue;
      }
      return null;
    }

    // 2. Mốc giữ thế chuẩn (các bài giữ cơ bản: 15s/30s/60s, Front Lever: 3s/5s/10s).
    if (exercise.isHoldBased && next.isGoodForm && next.stage == 'HOLD') {
      final isFrontLever = exercise == PoseExerciseType.frontLever;
      final milestones = isFrontLever
          ? _frontLeverMilestonesSec
          : _plankMilestonesSec;
      final sec = next.holdDuration.inSeconds;
      for (final m in milestones) {
        if (sec >= m && !_announcedMilestonesSec.contains(m)) {
          _announcedMilestonesSec.add(m);
          final text = isFrontLever
              ? 'Giữ chắc, chuẩn form!'
              : 'Giữ chắc, rất tốt!';
          final cue = VoiceCueDecision(
            key: 'hold_milestone_${exercise.name}_$m',
            text: text,
            isMilestone: true,
          );
          if (_canEmitGlobal(now, overrideSameGap: true)) {
            _markSpoken(cue.key, now);
            return cue;
          }
          break;
        }
      }
    }

    // 3. Lọc lỗi bền vững (Debounce ~0.9s) & Cooldown chống spam.
    final fault = next.faultKey;
    if (fault == null || next.isGoodForm) {
      _pendingFaultKey = null;
      _pendingFaultStart = null;
      return null;
    }

    if (_pendingFaultKey != fault) {
      _pendingFaultKey = fault;
      _pendingFaultStart = now;
      return null;
    }

    final startedAt = _pendingFaultStart;
    if (startedAt == null || now.difference(startedAt) < faultDebounce) {
      return null;
    }

    final phrase = phraseForFault(fault);
    if (phrase == null) return null;

    if (!_canEmitFault(fault, now)) {
      return null;
    }

    _markSpoken(fault, now);
    return VoiceCueDecision(key: fault, text: phrase);
  }

  bool _canEmitGlobal(DateTime now, {bool overrideSameGap = false}) {
    final last = _lastSpokenAt;
    if (last == null) return true;
    final minGap = overrideSameGap
        ? const Duration(milliseconds: 1200)
        : minCueGap;
    return now.difference(last) >= minGap;
  }

  bool _canEmitFault(String faultKey, DateTime now) {
    if (!_canEmitGlobal(now)) return false;
    final lastSame = _lastFaultSpokenAt[faultKey];
    if (lastSame != null && now.difference(lastSame) < sameFaultRepeatGap) {
      return false;
    }
    return true;
  }

  void _markSpoken(String key, DateTime now) {
    _lastSpokenAt = now;
    _lastFaultSpokenAt[key] = now;
  }

  /// Câu nhắc ngắn gọn dưới 5 từ theo từng lỗi kỹ thuật (đọc từ Catalog trước).
  static String? phraseForFault(String faultKey) {
    final fromCatalog = PoseExerciseCatalog.voicePhraseForFault(faultKey);
    if (fromCatalog != null) return fromCatalog;
    switch (faultKey) {
      case 'pushup_hip':
        return 'Siết bụng, thẳng lưng!';
      case 'squat_shallow':
        return 'Hạ hông thấp hơn!';
      case 'squat_lean':
        return 'Giữ ngực thẳng lên!';
      case 'pullup_half_rep':
        return 'Duỗi thẳng tay xuống!';
      case 'pullup_swing':
        return 'Giữ thân ổn định!';
      case 'plank_hip':
        return 'Siết bụng, giữ thẳng lưng!';
      case 'fl_bent_arms':
        return 'Thẳng tay ra!';
      case 'fl_legs_low':
        return 'Nâng chân lên!';
      case 'fl_legs_high':
        return 'Hạ chân ngang vai!';
      case 'fl_hip_sag':
        return 'Siết bụng, khóa hông!';
      default:
        return null;
    }
  }

  Future<void> _speakAsync(VoiceCueDecision cue) async {
    if (_disposed || !voiceEnabled.value) return;

    if (!_ttsAvailable) {
      // Fallback an toàn bằng âm thanh ding/beep sẵn có nếu máy thiếu gói vi-VN.
      if (!cue.isMilestone) {
        await _triggerVisualAndBeepFallback();
      }
      return;
    }

    try {
      isSpeaking.value = true;
      _speakingSafetyTimer?.cancel();
      _speakingSafetyTimer = Timer(
        const Duration(milliseconds: 1700),
        _clearSpeakingFlag,
      );
      await _tts.stop();
      if (_disposed || !voiceEnabled.value) {
        _clearSpeakingFlag();
        return;
      }
      await _tts.speak(cue.text);
    } catch (_) {
      _clearSpeakingFlag();
      await _triggerVisualAndBeepFallback();
    }
  }

  Future<void> _triggerVisualAndBeepFallback() async {
    if (_disposed || !voiceEnabled.value) return;
    isSpeaking.value = true;
    _speakingSafetyTimer?.cancel();
    _speakingSafetyTimer = Timer(
      const Duration(milliseconds: 650),
      _clearSpeakingFlag,
    );
    try {
      await _fallbackBeep();
    } catch (_) {}
  }

  Future<void> stop() async {
    _clearSpeakingFlag();
    if (_ttsAvailable) {
      try {
        await _tts.stop();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    voiceEnabled.dispose();
    isSpeaking.dispose();
  }
}
