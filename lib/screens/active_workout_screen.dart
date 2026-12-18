import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../services/cross_module_intelligence.dart';
import '../services/workout_reminder_service.dart';
import '../services/workout_report_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/workout_readiness_banner.dart';
import 'exercise_detail_sheet.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  MÀN HÌNH TẬP LUYỆN THỰC TẾ (NÂNG CẤP TOÀN DIỆN)
//  Luồng: Chuẩn bị → Bài tập (giây / reps) → Nghỉ → … → Hoàn thành & Lưu SQLite
// ═══════════════════════════════════════════════════════════════════════════════

enum _Phase { preparation, active, rest, completed }

class ActiveWorkoutScreen extends StatefulWidget {
  final WorkoutRepository repository;
  final Workout workout;
  final List<Map<String, dynamic>> exercises;
  final int? initialRestSeconds;
  final double addedWeightKg;
  final Future<void> Function(WorkoutLog log)? onSessionCompleted;

  const ActiveWorkoutScreen({
    super.key,
    required this.repository,
    required this.workout,
    required this.exercises,
    this.initialRestSeconds,
    this.addedWeightKg = 0.0,
    this.onSessionCompleted,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen>
    with TickerProviderStateMixin {
  _Phase _phase = _Phase.preparation;
  int _currentIndex = 0;

  Timer? _timer;
  int _timeLeft = 15;
  int _timeTotal = 15;
  bool _isPaused = false;

  int _totalSeconds = 0;
  Timer? _totalTimer;

  late int _prepDuration;
  late int _restDuration;

  int _completedExercisesCount = 0;
  WorkoutFeedback _selectedFeedback = WorkoutFeedback.justRight;
  final TextEditingController _noteController = TextEditingController();
  WorkoutLog? _savedLog;

  List<Map<String, dynamic>> get _safeExercises => widget.exercises.isNotEmpty
      ? widget.exercises
      : [
          <String, dynamic>{
            'name': widget.workout.name,
            'reps':
                '${widget.workout.durationMinutes.toString().padLeft(2, '0')}:00',
            'image': widget.workout.imageAsset ?? kUnifiedWorkoutImage,
            'muscleGroup': widget.workout.category,
            'met': widget.workout.effectiveMet,
          },
        ];

  @override
  void initState() {
    super.initState();
    final settings = widget.repository.goalSettings;
    _prepDuration = settings.prepSeconds;
    _restDuration = widget.initialRestSeconds ?? settings.defaultRestSeconds;

    _totalTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && _phase != _Phase.completed) {
        _totalSeconds++;
      }
    });
    _startPreparation();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _totalTimer?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  // ── Timer helpers ──────────────────────────────────────────────────────────

  void _tick(VoidCallback onDone) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isPaused) return;
      if (_timeLeft <= 1) {
        _timer?.cancel();
        HapticFeedback.mediumImpact();
        onDone();
      } else {
        if (_timeLeft <= 4) {
          HapticFeedback.selectionClick();
        }
        setState(() => _timeLeft--);
      }
    });
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  // ── Phase transitions ──────────────────────────────────────────────────────

  void _startPreparation() {
    setState(() {
      _phase = _Phase.preparation;
      _timeLeft = _prepDuration;
      _timeTotal = _prepDuration;
      _isPaused = false;
    });
    _tick(_startExercise);
  }

  void _startExercise() {
    final list = _safeExercises;
    if (_currentIndex >= list.length) {
      _complete();
      return;
    }
    AudioService().playDing();
    final ex = list[_currentIndex];
    final reps = ex['reps'] as String? ?? 'x12';
    setState(() {
      _phase = _Phase.active;
      _isPaused = false;
    });

    if (reps.contains(':')) {
      final parts = reps.split(':');
      final sec = ((int.tryParse(parts[0]) ?? 0) * 60 +
              (int.tryParse(parts.length > 1 ? parts[1] : '30') ?? 30))
          .clamp(5, 7200);
      setState(() {
        _timeLeft = sec;
        _timeTotal = sec;
      });
      _tick(_afterExercise);
    } else {
      _timer?.cancel();
      setState(() {
        _timeLeft = 0;
        _timeTotal = 0;
      });
    }
  }

  void _afterExercise() {
    _completedExercisesCount =
        (_completedExercisesCount + 1).clamp(1, _safeExercises.length);
    if (_currentIndex < _safeExercises.length - 1) {
      _startRest();
    } else {
      _complete();
    }
  }

  void _startRest() {
    AudioService().playSlide();
    setState(() {
      _phase = _Phase.rest;
      _timeLeft = _restDuration;
      _timeTotal = _restDuration;
      _isPaused = false;
    });
    _tick(() {
      _currentIndex++;
      _startExercise();
    });
  }

  void _skipToNext() {
    AudioService().playTap();
    _timer?.cancel();
    if (_currentIndex < _safeExercises.length - 1) {
      _currentIndex++;
      _startExercise();
    } else {
      _complete();
    }
  }

  void _goBack() {
    if (_currentIndex > 0) {
      AudioService().playTap();
      _timer?.cancel();
      _currentIndex--;
      _startExercise();
    }
  }

  double _effectiveAddedWeightKg() {
    if (widget.addedWeightKg > 0) return widget.addedWeightKg;
    if (widget.workout.addedWeightKg > 0) return widget.workout.addedWeightKg;
    final weights = [
      for (final e in _safeExercises)
        (e['addedWeightKg'] as num?)?.toDouble() ?? 0.0,
    ];
    if (weights.isEmpty) return 0.0;
    return weights.reduce((a, b) => a + b) / weights.length;
  }

  int _calculateEarnedCalories(double? weightKg) {
    final effectiveSec =
        _totalSeconds > 15 ? _totalSeconds : (widget.workout.durationMinutes * 60);
    final body = (weightKg != null && weightKg > 0) ? weightKg : 65.0;
    final added = _effectiveAddedWeightKg();
    if (added > 0 || weightKg != null && weightKg > 0) {
      return WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: widget.workout.effectiveMet,
        bodyWeightKg: body,
        durationSeconds: effectiveSec,
        addedWeightKg: added,
        isSkillOrExplosive: widget.workout.effectiveMet >= 7.2 || added > 0,
      );
    }
    if (_totalSeconds > 15 && widget.workout.durationMinutes > 0) {
      final ratio =
          (effectiveSec / 60.0) / widget.workout.durationMinutes;
      return (widget.workout.caloriesBurned * ratio).round().clamp(5, 5000);
    }
    return widget.workout.caloriesBurned > 0
        ? widget.workout.caloriesBurned
        : (effectiveSec * 0.12).round().clamp(5, 5000);
  }

  Future<void> _complete({bool partial = false}) async {
    _timer?.cancel();
    _totalTimer?.cancel();
    final doneCount = partial
        ? _completedExercisesCount.clamp(1, _safeExercises.length)
        : _safeExercises.length;
    setState(() {
      _completedExercisesCount = doneCount;
      _phase = _Phase.completed;
    });

    await AudioService().playSuccess();
    HapticFeedback.heavyImpact();

    if (!mounted) return;
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user != null) {
      final log = await widget.repository.completeWorkout(
        userId: user.id,
        workout: widget.workout,
        actualSeconds: _totalSeconds > 10 ? _totalSeconds : null,
        userWeightKg: user.weightKg,
        overrideCalories: _calculateEarnedCalories(user.weightKg),
        exercisesCompleted: doneCount,
        feedback: _selectedFeedback,
        note: _noteController.text.trim(),
      );
      if (mounted) {
        setState(() => _savedLog = log);
      }
      await widget.onSessionCompleted?.call(log);
    }
  }

  Future<void> _persistFeedbackAndNote() async {
    final saved = _savedLog;
    if (saved == null) return;
    final updated = saved.copyWith(
      feedback: _selectedFeedback,
      note: _noteController.text.trim(),
    );
    _savedLog = updated;
    await widget.repository.updateLog(updated);
  }

  // ── Mở hướng dẫn động tác & cài đặt nhanh trên TopBar ──────────────────────

  Future<void> _openCurrentExerciseGuide() async {
    final wasPaused = _isPaused;
    setState(() => _isPaused = true);
    final idx = _phase == _Phase.rest
        ? (_currentIndex + 1).clamp(0, _safeExercises.length - 1)
        : _currentIndex.clamp(0, _safeExercises.length - 1);
    final user = AuthScope.of(context, listen: false).currentUser;
    await showExerciseDetailByMap(
      context,
      _safeExercises[idx],
      userWeightKg: user?.weightKg,
    );
    if (mounted && !wasPaused) {
      setState(() => _isPaused = false);
    }
  }

  Future<void> _openTimerSettingsDialog() async {
    final wasPaused = _isPaused;
    setState(() => _isPaused = true);

    var tempPrep = _prepDuration;
    var tempRest = _restDuration;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Cài đặt đồng hồ tập',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: StatefulBuilder(
          builder: (context, setD) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _stepperRow(
                label: 'Đếm ngược chuẩn bị',
                valueText: '$tempPrep giây',
                onMinus: () {
                  if (tempPrep > 5) setD(() => tempPrep -= 5);
                },
                onPlus: () {
                  if (tempPrep < 60) setD(() => tempPrep += 5);
                },
              ),
              const Divider(height: 24),
              _stepperRow(
                label: 'Nghỉ giữa các động tác',
                valueText: '$tempRest giây',
                onMinus: () {
                  if (tempRest > 10) setD(() => tempRest -= 5);
                },
                onPlus: () {
                  if (tempRest < 180) setD(() => tempRest += 5);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        _prepDuration = tempPrep;
        _restDuration = tempRest;
        if (_phase == _Phase.rest) {
          _timeLeft = tempRest;
          _timeTotal = tempRest;
        }
      });
      final user = AuthScope.of(context, listen: false).currentUser;
      if (user != null) {
        final next = widget.repository.goalSettings.copyWith(
          prepSeconds: tempPrep,
          defaultRestSeconds: tempRest,
        );
        unawaited(widget.repository.updateGoalSettings(user.id, next));
      }
    }

    if (mounted && !wasPaused) {
      setState(() => _isPaused = false);
    }
  }

  Widget _stepperRow({
    required String label,
    required String valueText,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, color: AppTheme.primary),
          onPressed: onMinus,
        ),
        SizedBox(
          width: 64,
          child: Text(
            valueText,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline, color: AppTheme.primary),
          onPressed: onPlus,
        ),
      ],
    );
  }

  // ── Hộp thoại tạm dừng / thoát ─────────────────────────────────────────────

  Future<bool> _onWillPop() async {
    if (_phase == _Phase.completed) {
      await _persistFeedbackAndNote();
      return true;
    }

    final wasPaused = _isPaused;
    setState(() => _isPaused = true);

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Center(
                  child: Text('💪', style: TextStyle(fontSize: 34)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$_completedExercisesCount/${_safeExercises.length} động tác đã hoàn thành · ${_fmt(_totalSeconds)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Mồ hôi nhiều hơn,\ntỏa sáng sau!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, 'resume'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text(
                    'Tiếp tục tập luyện',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (_completedExercisesCount > 0 || _totalSeconds >= 30) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, 'save_partial'),
                    icon: const Icon(Icons.check_circle_outline, size: 19),
                    label: const Text(
                      'Lưu phần đã tập & Kết thúc',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, 'restart'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black,
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text(
                    'Khởi động lại buổi tập này',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context, 'quit'),
                child: const Text(
                  'Thực hiện sau',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: Colors.black54,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (action == 'quit') return true;
    if (action == 'save_partial') {
      await _complete(partial: true);
      return false;
    }
    if (action == 'restart') {
      setState(() {
        _currentIndex = 0;
        _completedExercisesCount = 0;
        _totalSeconds = 0;
      });
      _startPreparation();
      return false;
    }
    if (!wasPaused) setState(() => _isPaused = false);
    return false;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor:
            _phase == _Phase.rest ? AppTheme.primary : Colors.white,
        body: SafeArea(
          top: _phase != _Phase.completed ||
              AdaptiveLayout.isLandscape(context),
          child: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.preparation:
        return _buildPreparation();
      case _Phase.active:
        return _buildActive();
      case _Phase.rest:
        return _buildRest();
      case _Phase.completed:
        return _buildCompleted();
    }
  }

  Widget _topBar({Color color = Colors.black}) {
    final soundOn = AudioService().soundEnabled;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Quay lại',
            icon: Icon(Icons.arrow_back_rounded, color: color),
            onPressed: () => _onWillPop().then((ok) {
              if (ok && mounted) Navigator.pop(context);
            }),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Bài ${_currentIndex + 1}/${_safeExercises.length} · ${_fmt(_totalSeconds)}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Hướng dẫn động tác',
            icon: Icon(
              Icons.menu_book_rounded,
              color: color.withValues(alpha: 0.8),
            ),
            onPressed: _openCurrentExerciseGuide,
          ),
          IconButton(
            tooltip: soundOn ? 'Tắt âm thanh' : 'Bật âm thanh',
            icon: Icon(
              soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: color.withValues(alpha: 0.8),
            ),
            onPressed: () async {
              await AudioService().setSoundEnabled(!soundOn);
              if (mounted) setState(() {});
            },
          ),
          IconButton(
            tooltip: 'Cài đặt thời gian nghỉ',
            icon: Icon(
              Icons.tune_rounded,
              color: color.withValues(alpha: 0.8),
            ),
            onPressed: _openTimerSettingsDialog,
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  //  1. CHUẨN BỊ
  // ═════════════════════════════════════════════════════════════════════════════
  WorkoutReadiness? _resolveReadiness(BuildContext context) {
    final appData =
        context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    if (appData == null) return null;
    final user =
        context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.currentUser;
    return CrossModuleIntelligenceEngine.fromScope(
      user: user,
      appData: appData,
    ).workoutReadiness;
  }

  Widget _buildPreparation() {
    final ex = _safeExercises[_currentIndex];
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final readiness = _resolveReadiness(context);

    Widget countdownRing({double size = 100, double fontSize = 38}) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 48),
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _timeTotal > 0 ? _timeLeft / _timeTotal : 0,
                  strokeWidth: 7,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
                ),
                Center(
                  child: Text(
                    '$_timeLeft',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          IconButton(
            tooltip: 'Bắt đầu ngay',
            onPressed: () {
              _timer?.cancel();
              _startExercise();
            },
            icon: const Icon(
              Icons.chevron_right,
              size: 36,
              color: Colors.black54,
            ),
          ),
        ],
      );
    }

    if (isLandscape) {
      return Column(
        children: [
          _topBar(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final imgH = (constraints.maxHeight - 12)
                            .clamp(80.0, 210.0);
                        return Center(
                          child: GestureDetector(
                            onTap: _openCurrentExerciseGuide,
                            child: _exerciseImage(ex, imgH),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'ĐÃ SẴN SÀNG TẬP!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ex['name'] as String,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: _openCurrentExerciseGuide,
                            child: const Text(
                              'Xem hướng dẫn kỹ thuật >',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          countdownRing(size: 82, fontSize: 30),
                          if (readiness != null &&
                              readiness.level != ReadinessLevel.high) ...[
                            const SizedBox(height: 12),
                            WorkoutReadinessBanner(
                              readiness: readiness,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _topBar(),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: _openCurrentExerciseGuide,
                    child: _exerciseImage(ex, 210),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'ĐÃ SẴN SÀNG TẬP!',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36),
                    child: Text(
                      ex['name'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: _openCurrentExerciseGuide,
                    child: const Text(
                      'Xem hướng dẫn kỹ thuật >',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  countdownRing(),
                  if (readiness != null) ...[
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: WorkoutReadinessBanner(
                        readiness: readiness,
                        compact: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  //  2. BÀI TẬP ĐANG CHẠY
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildActive() {
    final list = _safeExercises;
    final ex = list[_currentIndex];
    final reps = ex['reps'] as String? ?? 'x12';
    final isTimeBased = reps.contains(':');
    final hasNext = _currentIndex < list.length - 1;
    final isLandscape = AdaptiveLayout.isLandscape(context);

    Widget nextBanner() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.playlist_play_rounded,
              size: 18,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tiếp theo: ${list[_currentIndex + 1]['name']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              list[_currentIndex + 1]['reps'] as String? ?? '',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      );
    }

    Widget titleWithGuide({double fontSize = 22}) {
      final exAdded = (ex['addedWeightKg'] as num?)?.toDouble() ?? 0.0;
      final shownAdded = exAdded > 0 ? exAdded : _effectiveAddedWeightKg();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  ex['name'] as String,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _openCurrentExerciseGuide,
                borderRadius: BorderRadius.circular(14),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 20,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          if (shownAdded > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Street-Lifting +${shownAdded % 1 == 0 ? shownAdded.round() : shownAdded.toStringAsFixed(1)}kg',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0369A1),
                ),
              ),
            ),
          ],
        ],
      );
    }

    Widget counterBlock({double fontSize = 56}) {
      if (isTimeBased) {
        return Column(
          children: [
            Text(
              _fmt(_timeLeft),
              style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _timeLeft += 10;
                  _timeTotal += 10;
                });
              },
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('+10s thử thách'),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primary,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.08),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          Text(
            reps,
            style: TextStyle(
              fontSize: fontSize - 2,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Hoàn thành đủ số lần rồi bấm dấu ✓',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ),
        ],
      );
    }

    if (isLandscape) {
      return Column(
        children: [
          _topBar(),
          LinearProgressIndicator(
            value: (_currentIndex + 1) / list.length,
            minHeight: 5,
            backgroundColor: Colors.grey.shade200,
            valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final imgH = (constraints.maxHeight - 8)
                                  .clamp(72.0, 190.0);
                              return Center(
                                child: GestureDetector(
                                  onTap: _openCurrentExerciseGuide,
                                  child: _exerciseImage(ex, imgH),
                                ),
                              );
                            },
                          ),
                        ),
                        if (hasNext) ...[
                          const SizedBox(height: 6),
                          nextBanner(),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          titleWithGuide(fontSize: 19),
                          const SizedBox(height: 10),
                          counterBlock(fontSize: 44),
                          const SizedBox(height: 14),
                          isTimeBased ? _timerControls() : _repsControls(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _topBar(),
        LinearProgressIndicator(
          value: (_currentIndex + 1) / list.length,
          minHeight: 5,
          backgroundColor: Colors.grey.shade200,
          valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              GestureDetector(
                onTap: _openCurrentExerciseGuide,
                child: _exerciseImage(ex, 240),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: titleWithGuide(),
              ),
              const SizedBox(height: 18),
              counterBlock(),
              const Spacer(),
              if (hasNext)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: nextBanner(),
                ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                child: isTimeBased ? _timerControls() : _repsControls(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _timerControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _navBtn(Icons.skip_previous_rounded, _goBack),
        GestureDetector(
          onTap: () {
            AudioService().playTap();
            setState(() => _isPaused = !_isPaused);
          },
          child: Container(
            width: 90,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Icon(
              _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: Colors.white,
              size: 38,
            ),
          ),
        ),
        _navBtn(Icons.skip_next_rounded, _afterExercise),
      ],
    );
  }

  Widget _repsControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _navBtn(Icons.skip_previous_rounded, _goBack),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              height: 60,
              child: ElevatedButton(
                onPressed: _afterExercise,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Icon(Icons.check_rounded, size: 32),
              ),
            ),
          ),
        ),
        _navBtn(Icons.skip_next_rounded, _skipToNext),
      ],
    );
  }

  Widget _navBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(icon, color: Colors.black54),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  //  3. NGHỈ NGƠI
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildRest() {
    final list = _safeExercises;
    final nextEx = list[_currentIndex + 1];
    final isLandscape = AdaptiveLayout.isLandscape(context);

    Widget nextCard() {
      return InkWell(
        onTap: _openCurrentExerciseGuide,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TIẾP THEO ${_currentIndex + 2}/${list.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nextEx['name'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                nextEx['reps'] as String,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.info_outline_rounded,
                color: Colors.white70,
                size: 18,
              ),
            ],
          ),
        ),
      );
    }

    Widget restActionButtons({double height = 54}) {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: height,
              child: ElevatedButton(
                onPressed: () => setState(() => _timeLeft += 20),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  '+20s',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: SizedBox(
              height: height,
              child: ElevatedButton(
                onPressed: () {
                  _timer?.cancel();
                  _currentIndex++;
                  _startExercise();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  'Bỏ qua',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (isLandscape) {
      return Column(
        children: [
          _topBar(color: Colors.white),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: _openCurrentExerciseGuide,
                            child: Container(
                              width: 118,
                              height: 118,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(16),
                              child: _exerciseImage(nextEx, 82),
                            ),
                          ),
                          const SizedBox(height: 12),
                          nextCard(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'NGHỈ NGƠI & HÍT THỞ SÂU',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _fmt(_timeLeft),
                            style: const TextStyle(
                              fontSize: 48,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: _openTimerSettingsDialog,
                            style: TextButton.styleFrom(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.15),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 6,
                              ),
                            ),
                            child: const Text(
                              'Chỉnh sửa thời gian nghỉ',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 14),
                          restActionButtons(height: 48),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _topBar(color: Colors.white),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const Spacer(),
                GestureDetector(
                  onTap: _openCurrentExerciseGuide,
                  child: Container(
                    width: 172,
                    height: 172,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(22),
                    child: _exerciseImage(nextEx, 118),
                  ),
                ),
                const SizedBox(height: 22),
                nextCard(),
                const Spacer(),
                const Text(
                  'NGHỈ NGƠI & HÍT THỞ SÂU',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _fmt(_timeLeft),
                  style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _openTimerSettingsDialog,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                  ),
                  child: const Text(
                    'Chỉnh sửa thời gian nghỉ',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 26),
                restActionButtons(),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  //  4. HOÀN THÀNH BUỔI TẬP
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildCompleted() {
    final user = AuthScope.of(context, listen: false).currentUser;
    final earnedKcal =
        _savedLog?.caloriesBurned ?? _calculateEarnedCalories(user?.weightKg);
    final streakDays = widget.repository.streakInfo.currentStreak;
    final isLandscape = AdaptiveLayout.isLandscape(context);

    Widget feedbackCard() {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bạn cảm thấy thế nào?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Đánh giá được lưu vào nhật ký để hệ thống đưa ra lời khuyên phục hồi phù hợp',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _feedbackOption(WorkoutFeedback.hard, '😣', 'Quá khó'),
                _feedbackOption(WorkoutFeedback.justRight, '😊', 'Đúng rồi'),
                _feedbackOption(WorkoutFeedback.easy, '😏', 'Quá dễ'),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText:
                    'Ghi chú buổi tập (VD: Đỡ mỏi lưng, tăng thêm 5 cái chống đẩy...)',
                hintStyle: const TextStyle(fontSize: 13),
                filled: true,
                fillColor: AppTheme.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
      );
    }

    Widget finishButton() {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: () async {
            await _persistFeedbackAndNote();
            if (mounted) Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: const Text(
            'Hoàn tất & Lưu nhật ký',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    if (isLandscape) {
      return AdaptiveTwoPane(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        leftFlex: 5,
        rightFlex: 6,
        gap: 20,
        left: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 185,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      widget.workout.imageAsset ?? kUnifiedWorkoutImage,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppTheme.primary,
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black38, Colors.black87],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      right: 8,
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                            ),
                            onPressed: () async {
                              await _persistFeedbackAndNote();
                              if (mounted) Navigator.pop(context);
                            },
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Nhắc nhở',
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () => showWorkoutReminderSheet(context),
                          ),
                          IconButton(
                            tooltip: 'Chia sẻ thành tích',
                            icon: const Icon(
                              Icons.share_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () {
                              WorkoutReportService.instance
                                  .shareCompletedSummary(
                                workoutName: widget.workout.name,
                                exercisesCount: _completedExercisesCount,
                                durationText: _fmt(_totalSeconds),
                                calories: earnedKcal,
                                streakDays: streakDays,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (streakDays > 0)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.orange,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '🔥 Chuỗi $streakDays ngày liên tiếp',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          const Text(
                            'Hoàn thành buổi tập!',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${widget.workout.name} · Mức ${widget.workout.intensity.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _statCol('Động tác', '$_completedExercisesCount'),
                  _statCol('Kcal đốt', '$earnedKcal'),
                  _statCol('Thời gian', _fmt(_totalSeconds)),
                ],
              ),
            ),
          ],
        ),
        right: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            feedbackCard(),
            const SizedBox(height: 14),
            finishButton(),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Image.asset(
                widget.workout.imageAsset ?? kUnifiedWorkoutImage,
                height: 290,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 290,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary.withValues(alpha: 0.8),
                        AppTheme.primary,
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                height: 290,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black45, Colors.transparent, Colors.black87],
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 8,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () async {
                    await _persistFeedbackAndNote();
                    if (mounted) Navigator.pop(context);
                  },
                ),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                right: 12,
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => showWorkoutReminderSheet(context),
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: const Text(
                        'Nhắc nhở',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Chia sẻ thành tích',
                      onPressed: () {
                        WorkoutReportService.instance.shareCompletedSummary(
                          workoutName: widget.workout.name,
                          exercisesCount: _completedExercisesCount,
                          durationText: _fmt(_totalSeconds),
                          calories: earnedKcal,
                          streakDays: streakDays,
                        );
                      },
                      icon: const Icon(
                        Icons.share_outlined,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (streakDays > 0)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.orange,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '🔥 Chuỗi $streakDays ngày liên tiếp',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    const Text(
                      'Tuyệt vời, bạn đã hoàn\nthành buổi tập!',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.workout.name} · Mức ${widget.workout.intensity.label}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Thống kê buổi tập thực tế
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _statCol('Động tác', '$_completedExercisesCount'),
                _statCol('Kcal đốt', '$earnedKcal'),
                _statCol('Thời gian', _fmt(_totalSeconds)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: feedbackCard(),
          ),
          const SizedBox(height: 22),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: finishButton(),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _statCol(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _feedbackOption(
    WorkoutFeedback feedback,
    String emoji,
    String label,
  ) {
    final selected = _selectedFeedback == feedback;
    return GestureDetector(
      onTap: () {
        AudioService().playTap();
        setState(() => _selectedFeedback = feedback);
        unawaited(_persistFeedbackAndNote());
      },
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: selected
                  ? AppTheme.primary.withValues(alpha: 0.12)
                  : Colors.grey.shade100,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppTheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 28)),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              color: selected ? Colors.black : AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _exerciseImage(Map<String, dynamic> ex, double height) {
    final rawImage = ex['image'] as String? ?? '';
    final id = ex['id']?.toString() ?? '';
    final name = ex['name']?.toString() ?? '';
    String image = rawImage;
    if (image.isEmpty || image == kUnifiedWorkoutImage) {
      final catalogMatch = (id.isNotEmpty
              ? ExerciseCatalogSource.instance.findByNameOrId(id)
              : null) ??
          (name.isNotEmpty
              ? ExerciseCatalogSource.instance.findByNameOrId(name)
              : null);
      if (catalogMatch != null) {
        image = catalogMatch.imageAsset;
      } else if (id.isNotEmpty) {
        image = resolveMovementImage(id);
      }
    }
    if (image.isEmpty) {
      return Container(
        height: height,
        color: AppTheme.background,
        child: const Center(
          child: Icon(
            Icons.fitness_center_rounded,
            size: 64,
            color: AppTheme.primary,
          ),
        ),
      );
    }
    return Image.asset(
      image,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Container(
        height: height,
        color: AppTheme.background,
        child: const Center(
          child: Icon(
            Icons.fitness_center_rounded,
            size: 64,
            color: AppTheme.primary,
          ),
        ),
      ),
    );
  }
}
