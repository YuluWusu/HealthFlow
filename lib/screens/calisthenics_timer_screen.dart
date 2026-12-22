import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';

/// Màn hình bấm giờ tập luyện (EMOM, Tabata, AMRAP, Giữ tĩnh, Tháp Reps)
/// giao diện sáng, tối giản chữ, thân thiện và trực quan.
class CalisthenicsTimerScreen extends StatefulWidget {
  const CalisthenicsTimerScreen({
    super.key,
    required this.repository,
    this.initialMode = CalisthenicsMode.emom,
    this.initialMovementName,
    this.initialTargetValue,
    this.prKey,
    this.met = 8.0,
  });

  final WorkoutRepository repository;
  final CalisthenicsMode initialMode;
  final String? initialMovementName;
  final int? initialTargetValue;
  final String? prKey;
  final double met;

  @override
  State<CalisthenicsTimerScreen> createState() =>
      _CalisthenicsTimerScreenState();
}

enum _RunState { setup, prep, work, rest, done }

class _CalisthenicsTimerScreenState extends State<CalisthenicsTimerScreen> {
  late CalisthenicsMode _mode;
  late String _movement;
  _RunState _state = _RunState.setup;

  int _emomMinutes = 10;
  int _emomRepsPerMin = 12;

  int _tabataWorkSec = 20;
  int _tabataRestSec = 10;
  int _tabataRounds = 8;

  int _amrapMinutes = 12;
  int _amrapCompletedRounds = 0;

  int _holdTargetSec = 15;
  int _holdSets = 4;
  int _holdRestSec = 45;
  int _bestHoldInSession = 0;
  int _currentHoldElapsed = 0;

  int _pyramidPeak = 8;
  late List<int> _pyramidSteps;
  static const int _pyramidRestSec = 20;

  // Tuỳ chỉnh Kéo / Đẩy & Tạ Street-Lifting
  int _movementGroupIdx = 0;
  bool _comboPullPush = false;
  String _pullMovement = 'Kéo xà đơn';
  String _pushMovement = 'Xà kép (Dips)';
  double _addedWeightKg = 0.0;
  int _savedKcal = 0;

  Timer? _tickTimer;
  int _phaseRemaining = 0;
  int _phaseTotal = 1;
  int _currentRound = 1;
  int _totalRounds = 1;
  int _totalActiveSeconds = 0;
  int _accumulatedReps = 0;
  bool _paused = false;
  bool _emomFinishedCurrentMinEarly = false;
  bool _achievedNewPr = false;

  static const List<({String label, List<String> items})> _movementGroups = [
    (
      label: 'Đẩy (Push)',
      items: ['Hít đất', 'Xà kép (Dips)', 'Kim cương', 'Pike Push-Up', 'Pseudo Push-Up'],
    ),
    (
      label: 'Kéo (Pull)',
      items: ['Kéo xà đơn', 'Kéo xà ngửa tay', 'Kéo xà rộng tay', 'Tuck FL Kéo', 'Muscle-Up'],
    ),
    (
      label: 'Bụng & Chân',
      items: ['Gập bụng', 'Treo xà nâng chân', 'Squat', 'Pistol Squat', 'Plank'],
    ),
    (
      label: 'Kỹ năng',
      items: ['Planche', 'Front Lever', 'Back Lever', 'Trồng chuối', 'Giữ L-Sit', 'Human Flag'],
    ),
  ];

  String get _activeMovementForRound {
    if (_comboPullPush) {
      return _currentRound.isOdd ? _pullMovement : _pushMovement;
    }
    return _movement;
  }

  String get _sessionDisplayTitle {
    final base = _comboPullPush ? '$_pullMovement + $_pushMovement' : _movement;
    if (_addedWeightKg <= 0) return base;
    final kgText = _addedWeightKg % 1 == 0
        ? '${_addedWeightKg.round()}'
        : _addedWeightKg.toStringAsFixed(1);
    return '$base (+${kgText}kg)';
  }

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _movement = widget.initialMovementName ??
        (_mode == CalisthenicsMode.staticHold ? 'Planche' : 'Hít đất');
    if (widget.initialTargetValue != null && widget.initialTargetValue! > 0) {
      if (_mode == CalisthenicsMode.staticHold) {
        _holdTargetSec = widget.initialTargetValue!.clamp(5, 180);
      } else if (_mode == CalisthenicsMode.emom) {
        _emomRepsPerMin = widget.initialTargetValue!.clamp(1, 60);
      }
    }
    _rebuildPyramid();
  }

  void _rebuildPyramid() {
    _pyramidSteps = [
      for (var i = 1; i <= _pyramidPeak; i++) i,
      for (var i = _pyramidPeak - 1; i >= 1; i--) i,
    ];
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  String _fmtClock(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  void _beginWorkout() {
    HapticFeedback.mediumImpact();
    AudioService().playTap();
    _rebuildPyramid();
    _totalActiveSeconds = 0;
    _accumulatedReps = 0;
    _amrapCompletedRounds = 0;
    _bestHoldInSession = 0;
    _currentHoldElapsed = 0;
    _savedKcal = 0;
    _achievedNewPr = false;
    _paused = false;

    _totalRounds = switch (_mode) {
      CalisthenicsMode.emom => _emomMinutes,
      CalisthenicsMode.tabata => _tabataRounds,
      CalisthenicsMode.amrap => 1,
      CalisthenicsMode.staticHold => _holdSets,
      CalisthenicsMode.pyramid => _pyramidSteps.length,
    };
    _currentRound = 1;

    setState(() {
      _state = _RunState.prep;
      _phaseRemaining = 5;
      _phaseTotal = 5;
    });
    _startTicker();
  }

  void _startTicker() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused) return;
      if (_state != _RunState.prep && _state != _RunState.done) {
        _totalActiveSeconds++;
      }

      if (_state == _RunState.prep) {
        if (_phaseRemaining <= 1) {
          HapticFeedback.heavyImpact();
          AudioService().playDing();
          _enterWorkPhase();
        } else {
          HapticFeedback.selectionClick();
          setState(() => _phaseRemaining--);
        }
        return;
      }

      switch (_mode) {
        case CalisthenicsMode.emom:
          _tickEmom();
        case CalisthenicsMode.tabata:
          _tickTabata();
        case CalisthenicsMode.amrap:
          _tickAmrap();
        case CalisthenicsMode.staticHold:
          _tickStaticHold();
        case CalisthenicsMode.pyramid:
          _tickPyramid();
      }
    });
  }

  void _enterWorkPhase() {
    switch (_mode) {
      case CalisthenicsMode.emom:
        setState(() {
          _state = _RunState.work;
          _emomFinishedCurrentMinEarly = false;
          _phaseRemaining = 60;
          _phaseTotal = 60;
        });
      case CalisthenicsMode.tabata:
        setState(() {
          _state = _RunState.work;
          _phaseRemaining = _tabataWorkSec;
          _phaseTotal = _tabataWorkSec;
        });
      case CalisthenicsMode.amrap:
        final sec = _amrapMinutes * 60;
        setState(() {
          _state = _RunState.work;
          _phaseRemaining = sec;
          _phaseTotal = sec;
        });
      case CalisthenicsMode.staticHold:
        setState(() {
          _state = _RunState.work;
          _currentHoldElapsed = 0;
          _phaseRemaining = _holdTargetSec;
          _phaseTotal = math.max(1, _holdTargetSec);
        });
      case CalisthenicsMode.pyramid:
        setState(() {
          _state = _RunState.work;
          _phaseRemaining = 0;
          _phaseTotal = 1;
        });
    }
  }

  void _tickEmom() {
    if (_phaseRemaining <= 1) {
      if (!_emomFinishedCurrentMinEarly) {
        _accumulatedReps += _emomRepsPerMin;
      }
      if (_currentRound >= _totalRounds) {
        _finishAndSave();
      } else {
        HapticFeedback.heavyImpact();
        AudioService().playDing();
        setState(() {
          _currentRound++;
          _emomFinishedCurrentMinEarly = false;
          _phaseRemaining = 60;
          _phaseTotal = 60;
          _state = _RunState.work;
        });
      }
    } else {
      if (_phaseRemaining <= 4) HapticFeedback.selectionClick();
      setState(() => _phaseRemaining--);
    }
  }

  void _tickTabata() {
    if (_phaseRemaining <= 1) {
      if (_state == _RunState.work) {
        if (_currentRound >= _totalRounds) {
          _finishAndSave();
        } else {
          HapticFeedback.mediumImpact();
          AudioService().playSlide();
          setState(() {
            _state = _RunState.rest;
            _phaseRemaining = _tabataRestSec;
            _phaseTotal = _tabataRestSec;
          });
        }
      } else {
        HapticFeedback.heavyImpact();
        AudioService().playDing();
        setState(() {
          _currentRound++;
          _state = _RunState.work;
          _phaseRemaining = _tabataWorkSec;
          _phaseTotal = _tabataWorkSec;
        });
      }
    } else {
      if (_phaseRemaining <= 4) HapticFeedback.selectionClick();
      setState(() => _phaseRemaining--);
    }
  }

  void _tickAmrap() {
    if (_phaseRemaining <= 1) {
      _finishAndSave();
    } else {
      if (_phaseRemaining <= 4) HapticFeedback.selectionClick();
      setState(() => _phaseRemaining--);
    }
  }

  void _tickStaticHold() {
    if (_state == _RunState.work) {
      setState(() {
        _currentHoldElapsed++;
        if (_currentHoldElapsed > _bestHoldInSession) {
          _bestHoldInSession = _currentHoldElapsed;
        }
        if (_currentHoldElapsed == _holdTargetSec) {
          HapticFeedback.heavyImpact();
          AudioService().playDing();
        }
      });
    } else if (_state == _RunState.rest) {
      if (_phaseRemaining <= 1) {
        HapticFeedback.heavyImpact();
        AudioService().playDing();
        setState(() {
          _currentRound++;
          _state = _RunState.work;
          _currentHoldElapsed = 0;
        });
      } else {
        if (_phaseRemaining <= 4) HapticFeedback.selectionClick();
        setState(() => _phaseRemaining--);
      }
    }
  }

  void _tickPyramid() {
    if (_state == _RunState.rest) {
      if (_phaseRemaining <= 1) {
        HapticFeedback.heavyImpact();
        AudioService().playDing();
        setState(() {
          _currentRound++;
          _state = _RunState.work;
        });
      } else {
        if (_phaseRemaining <= 4) HapticFeedback.selectionClick();
        setState(() => _phaseRemaining--);
      }
    }
  }

  void _completeCurrentHoldSet() {
    HapticFeedback.mediumImpact();
    if (_currentHoldElapsed > _bestHoldInSession) {
      _bestHoldInSession = _currentHoldElapsed;
    }
    if (_currentRound >= _totalRounds) {
      _finishAndSave();
    } else {
      AudioService().playSlide();
      setState(() {
        _state = _RunState.rest;
        _phaseRemaining = _holdRestSec;
        _phaseTotal = _holdRestSec;
      });
    }
  }

  void _completeCurrentPyramidStep() {
    HapticFeedback.mediumImpact();
    final stepReps = _pyramidSteps[_currentRound - 1];
    _accumulatedReps += stepReps;
    if (_currentRound >= _totalRounds) {
      _finishAndSave();
    } else {
      AudioService().playSlide();
      final scaledRest = (_pyramidRestSec + stepReps * 2).clamp(10, 90);
      setState(() {
        _state = _RunState.rest;
        _phaseRemaining = scaledRest;
        _phaseTotal = scaledRest;
      });
    }
  }

  String? _inferPrKey() {
    if (widget.prKey != null && widget.prKey!.isNotEmpty) return widget.prKey;
    final lower = _movement.toLowerCase();
    if (lower.contains('planche')) return 'planche';
    if (lower.contains('front lever')) return 'front_lever';
    if (lower.contains('handstand') || lower.contains('trồng chuối')) {
      return 'handstand';
    }
    if (lower.contains('l-sit') || lower.contains('lsit')) return 'lsit';
    if (lower.contains('muscle-up')) return 'muscleup';
    if (lower.contains('kéo xà') || lower.contains('pull')) return 'pullup';
    if (lower.contains('dip') || lower.contains('xà kép')) return 'dip';
    if (lower.contains('hít đất') || lower.contains('push')) return 'pushup';
    return null;
  }

  Future<void> _finishAndSave() async {
    _tickTimer?.cancel();
    if (_state == _RunState.done) return;
    setState(() => _state = _RunState.done);

    HapticFeedback.heavyImpact();
    unawaited(AudioService().playSuccess());

    if (!mounted) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    final durSec = math.max(30, _totalActiveSeconds);
    final mins = ((durSec + 30) ~/ 60).clamp(1, 300);

    bool newPr = false;
    if (user != null) {
      final prKey = _inferPrKey();
      if (_mode == CalisthenicsMode.staticHold &&
          prKey != null &&
          _bestHoldInSession > 0) {
        newPr = await widget.repository.updatePersonalRecord(
          user.id,
          key: prKey,
          value: _bestHoldInSession,
          isHold: true,
          onlyIfGreater: true,
        );
      }

      final summaryNote = switch (_mode) {
        CalisthenicsMode.emom => 'EMOM $_currentRound phút · $_accumulatedReps lần',
        CalisthenicsMode.tabata => 'Tabata $_currentRound hiệp',
        CalisthenicsMode.amrap => 'AMRAP $_amrapCompletedRounds vòng',
        CalisthenicsMode.staticHold => 'Giữ tĩnh tốt nhất ${_bestHoldInSession}s',
        CalisthenicsMode.pyramid => 'Tháp $_accumulatedReps lần',
      };

      final bodyWeight = (user.weightKg > 0 ? user.weightKg : 65.0);
      final kcal = WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: widget.met,
        bodyWeightKg: bodyWeight,
        durationSeconds: durSec,
        addedWeightKg: _addedWeightKg,
        isSkillOrExplosive: true,
      );
      _savedKcal = kcal;

      final workoutObj = Workout(
        id: 'cali-${_mode.id}-${DateTime.now().millisecondsSinceEpoch}',
        name: '${_mode.shortTitle} · $_sessionDisplayTitle',
        durationMinutes: mins,
        caloriesBurned: kcal,
        intensity: WorkoutIntensity.intense,
        category: _comboPullPush ? 'Toàn thân' : 'Kỹ năng',
        met: widget.met,
        exerciseCount: _currentRound,
        imageAsset: kUnifiedWorkoutImage,
        addedWeightKg: _addedWeightKg,
      );

      await widget.repository.completeWorkout(
        userId: user.id,
        workout: workoutObj,
        actualSeconds: durSec,
        userWeightKg: user.weightKg,
        overrideCalories: kcal,
        exercisesCompleted: _currentRound,
        feedback: WorkoutFeedback.justRight,
        note: summaryNote,
      );
    }

    if (!mounted) return;
    setState(() {
      if (newPr) _achievedNewPr = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = AdaptiveLayout.isLandscape(context);

    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(
        toolbarHeight: isLandscape ? 46 : kToolbarHeight,
        backgroundColor: AppTheme.surfaceOf(context),
        foregroundColor: AppTheme.textPrimaryOf(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Bấm giờ · ${_mode.shortTitle}',
          style: TextStyle(
            color: AppTheme.textPrimaryOf(context),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_state != _RunState.setup && _state != _RunState.done)
            TextButton(
              onPressed: _finishAndSave,
              child: const Text(
                'Kết thúc',
                style: TextStyle(
                  color: AppTheme.orange,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (_state) {
          _RunState.setup => _buildSetupView(isLandscape),
          _RunState.done => _buildDoneView(),
          _ => _buildActiveRunnerView(isLandscape),
        },
      ),
    );
  }

  Future<void> _promptCustomMovementName() async {
    final res = await showDialog<String>(
      context: context,
      builder: (_) => _CustomMovementDialog(initialValue: _movement),
    );
    if (res != null && res.isNotEmpty && mounted) {
      setState(() {
        _comboPullPush = false;
        _movement = res;
      });
    }
  }

  Widget _buildSetupView(bool isLandscape) {
    final banner = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 84,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/exercise/bg_timer_arena.png',
              fit: BoxFit.cover,
              cacheWidth: 960,
              errorBuilder: (_, _, _) => Container(color: AppTheme.primary),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xDE075A40), Color(0x9916865B)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Chế độ ${_mode.shortTitle}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _mode.guide,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final modeSelector = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final m in CalisthenicsMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(m.shortTitle),
                selected: _mode == m,
                onSelected: (_) => setState(() => _mode = m),
                selectedColor: AppTheme.primary,
                backgroundColor: Colors.white,
                checkmarkColor: Colors.white,
                side: BorderSide(
                  color: _mode == m ? AppTheme.primary : Colors.black12,
                ),
                labelStyle: TextStyle(
                  color: _mode == m ? Colors.white : AppTheme.textPrimaryOf(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );

    final weightOptions = <double>[0, 5, 10, 15, 20, 30];
    final movementCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Chọn bài Kéo / Đẩy / Skill',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimaryOf(context),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _promptCustomMovementName,
                icon: const Icon(Icons.edit_rounded, size: 15),
                label: const Text('Tự nhập'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _movementGroups.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_movementGroups[i].label),
                      selected: !_comboPullPush && _movementGroupIdx == i,
                      onSelected: (_) => setState(() {
                        _comboPullPush = false;
                        _movementGroupIdx = i;
                        _movement = _movementGroups[i].items.first;
                      }),
                      selectedColor: AppTheme.primary,
                      backgroundColor: AppTheme.backgroundOf(context),
                      showCheckmark: false,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: (!_comboPullPush && _movementGroupIdx == i)
                            ? Colors.white
                            : AppTheme.textPrimaryOf(context),
                      ),
                    ),
                  ),
                ChoiceChip(
                  label: const Text('Combo Kéo + Đẩy'),
                  selected: _comboPullPush,
                  onSelected: (_) => setState(() => _comboPullPush = true),
                  selectedColor: HFColors.deepEmerald,
                  backgroundColor: AppTheme.backgroundOf(context),
                  showCheckmark: false,
                  side: BorderSide.none,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _comboPullPush ? Colors.white : AppTheme.textPrimaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_comboPullPush) ...[
            Text(
              'Hiệp lẻ làm bài Kéo · Hiệp chẵn làm bài Đẩy:',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryOf(context)),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pull in _movementGroups[1].items)
                  ChoiceChip(
                    label: Text(pull),
                    selected: _pullMovement == pull,
                    onSelected: (_) => setState(() => _pullMovement = pull),
                    selectedColor: const Color(0xFFDBEAFE),
                    backgroundColor: AppTheme.backgroundOf(context),
                    showCheckmark: false,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _pullMovement == pull
                          ? const Color(0xFF1D4ED8)
                          : AppTheme.textPrimaryOf(context),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final push in _movementGroups[0].items)
                  ChoiceChip(
                    label: Text(push),
                    selected: _pushMovement == push,
                    onSelected: (_) => setState(() => _pushMovement = push),
                    selectedColor: AppTheme.lightGreen,
                    backgroundColor: AppTheme.backgroundOf(context),
                    showCheckmark: false,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _pushMovement == push
                          ? AppTheme.primary
                          : AppTheme.textPrimaryOf(context),
                    ),
                  ),
              ],
            ),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!_movementGroups[_movementGroupIdx].items.contains(_movement))
                  ChoiceChip(
                    label: Text(_movement),
                    selected: true,
                    onSelected: (_) {},
                    selectedColor: AppTheme.lightGreen,
                    backgroundColor: AppTheme.backgroundOf(context),
                    showCheckmark: false,
                    side: const BorderSide(color: AppTheme.primary),
                    labelStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                for (final preset in _movementGroups[_movementGroupIdx].items)
                  ChoiceChip(
                    label: Text(preset),
                    selected: _movement == preset,
                    onSelected: (_) => setState(() => _movement = preset),
                    selectedColor: AppTheme.lightGreen,
                    backgroundColor: AppTheme.backgroundOf(context),
                    showCheckmark: false,
                    side: BorderSide(
                      color: _movement == preset
                          ? AppTheme.primary
                          : Colors.transparent,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _movement == preset
                          ? AppTheme.primary
                          : AppTheme.textPrimaryOf(context),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          Text(
            'Thêm tạ đeo (+kg)',
            style: TextStyle(
              color: AppTheme.textPrimaryOf(context),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final w in weightOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(w == 0 ? 'Bodyweight' : '+${w.round()}kg'),
                      selected: _addedWeightKg == w,
                      onSelected: (_) => setState(() => _addedWeightKg = w),
                      selectedColor: const Color(0xFF0369A1),
                      backgroundColor: AppTheme.backgroundOf(context),
                      showCheckmark: false,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _addedWeightKg == w
                            ? Colors.white
                            : AppTheme.textPrimaryOf(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final configCard = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: _buildModeSpecificSliders(),
    );

    final startButton = SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        key: const ValueKey('cali_timer_start_btn'),
        onPressed: _beginWorkout,
        icon: const Icon(Icons.play_arrow_rounded, size: 22),
        label: const Text(
          'Bắt đầu tập',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );

    if (isLandscape) {
      return AdaptiveTwoPane(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        left: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            banner,
            const SizedBox(height: 10),
            modeSelector,
            const SizedBox(height: 12),
            movementCard,
          ],
        ),
        right: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            configCard,
            const SizedBox(height: 16),
            startButton,
          ],
        ),
      );
    }

    return ListView(
      key: const ValueKey('cali_timer_setup_scroll'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        banner,
        const SizedBox(height: 12),
        modeSelector,
        const SizedBox(height: 14),
        movementCard,
        const SizedBox(height: 14),
        configCard,
        const SizedBox(height: 20),
        startButton,
      ],
    );
  }

  Widget _buildModeSpecificSliders() {
    switch (_mode) {
      case CalisthenicsMode.emom:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sliderRow(
              label: 'Thời gian',
              valueText: '$_emomMinutes phút',
              value: _emomMinutes.toDouble(),
              min: 4,
              max: 30,
              divisions: 26,
              onChanged: (v) => setState(() => _emomMinutes = v.round()),
            ),
            _sliderRow(
              label: 'Mỗi phút',
              valueText: '$_emomRepsPerMin lần',
              value: _emomRepsPerMin.toDouble(),
              min: 2,
              max: 35,
              divisions: 33,
              onChanged: (v) => setState(() => _emomRepsPerMin = v.round()),
            ),
          ],
        );
      case CalisthenicsMode.tabata:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sliderRow(
              label: 'Tập',
              valueText: '${_tabataWorkSec}s',
              value: _tabataWorkSec.toDouble(),
              min: 10,
              max: 60,
              divisions: 10,
              onChanged: (v) => setState(() => _tabataWorkSec = v.round()),
            ),
            _sliderRow(
              label: 'Nghỉ',
              valueText: '${_tabataRestSec}s',
              value: _tabataRestSec.toDouble(),
              min: 5,
              max: 45,
              divisions: 8,
              onChanged: (v) => setState(() => _tabataRestSec = v.round()),
            ),
            _sliderRow(
              label: 'Số hiệp',
              valueText: '$_tabataRounds hiệp',
              value: _tabataRounds.toDouble(),
              min: 4,
              max: 16,
              divisions: 12,
              onChanged: (v) => setState(() => _tabataRounds = v.round()),
            ),
          ],
        );
      case CalisthenicsMode.amrap:
        return _sliderRow(
          label: 'Tổng thời gian',
          valueText: '$_amrapMinutes phút',
          value: _amrapMinutes.toDouble(),
          min: 5,
          max: 30,
          divisions: 25,
          onChanged: (v) => setState(() => _amrapMinutes = v.round()),
        );
      case CalisthenicsMode.staticHold:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sliderRow(
              label: 'Mục tiêu giữ',
              valueText: '${_holdTargetSec}s',
              value: _holdTargetSec.toDouble(),
              min: 5,
              max: 90,
              divisions: 17,
              onChanged: (v) => setState(() => _holdTargetSec = v.round()),
            ),
            _sliderRow(
              label: 'Số hiệp',
              valueText: '$_holdSets hiệp',
              value: _holdSets.toDouble(),
              min: 2,
              max: 8,
              divisions: 6,
              onChanged: (v) => setState(() => _holdSets = v.round()),
            ),
            _sliderRow(
              label: 'Nghỉ giữa hiệp',
              valueText: '${_holdRestSec}s',
              value: _holdRestSec.toDouble(),
              min: 20,
              max: 120,
              divisions: 20,
              onChanged: (v) => setState(() => _holdRestSec = v.round()),
            ),
          ],
        );
      case CalisthenicsMode.pyramid:
        _rebuildPyramid();
        final sum = _pyramidSteps.fold<int>(0, (a, b) => a + b);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sliderRow(
              label: 'Đỉnh tháp',
              valueText: '1 → $_pyramidPeak → 1',
              value: _pyramidPeak.toDouble(),
              min: 4,
              max: 15,
              divisions: 11,
              onChanged: (v) => setState(() {
                _pyramidPeak = v.round();
                _rebuildPyramid();
              }),
            ),
            Text(
              'Tổng cộng $sum lần lặp',
              style: const TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ],
        );
    }
  }

  Widget _sliderRow({
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppTheme.textPrimaryOf(context),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              valueText,
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: AppTheme.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildActiveRunnerView(bool isLandscape) {
    final Color ringColor = switch (_state) {
      _RunState.prep => AppTheme.orange,
      _RunState.rest => AppTheme.blue,
      _ => (_mode == CalisthenicsMode.emom && _emomFinishedCurrentMinEarly)
          ? AppTheme.blue
          : AppTheme.primary,
    };

    final String phaseLabel = switch (_state) {
      _RunState.prep => 'Chuẩn bị',
      _RunState.rest => 'Nghỉ ngơi',
      _ => switch (_mode) {
          CalisthenicsMode.emom => _emomFinishedCurrentMinEarly
              ? 'Nghỉ chờ phút mới'
              : 'Thực hiện $_emomRepsPerMin lần',
          CalisthenicsMode.tabata => 'Đang tập',
          CalisthenicsMode.amrap => 'Đang tính giờ',
          CalisthenicsMode.staticHold => 'Giữ thế (${_holdTargetSec}s)',
          CalisthenicsMode.pyramid =>
            'Bậc này: ${_pyramidSteps[_currentRound - 1]} lần',
        },
    };

    final String centerBigText = switch (_state) {
      _RunState.prep => '$_phaseRemaining',
      _RunState.work when _mode == CalisthenicsMode.staticHold =>
        '${_currentHoldElapsed}s',
      _RunState.work when _mode == CalisthenicsMode.pyramid =>
        'x${_pyramidSteps[_currentRound - 1]}',
      _ => _fmtClock(_phaseRemaining),
    };

    final double ringProgress = switch (_state) {
      _RunState.work when _mode == CalisthenicsMode.staticHold =>
        (_currentHoldElapsed / math.max(1, _holdTargetSec)).clamp(0.0, 1.0),
      _RunState.work when _mode == CalisthenicsMode.pyramid =>
        (_currentRound / math.max(1, _totalRounds)).clamp(0.0, 1.0),
      _ => (_phaseRemaining / math.max(1, _phaseTotal)).clamp(0.0, 1.0),
    };

    final dialWidget = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: ringColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            phaseLabel,
            style: TextStyle(
              color: ringColor,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Container(
          width: isLandscape ? 190 : 236,
          height: isLandscape ? 190 : 236,
          decoration: BoxDecoration(
            color: HFColors.surfaceOf(context),
            shape: BoxShape.circle,
            border: Border.all(
              color: ringColor.withValues(alpha: 0.16),
              width: 1.5,
            ),
            boxShadow: HFShadows.glow(ringColor, blur: 24),
          ),
          child: CustomPaint(
            painter: _CleanDialPainter(progress: ringProgress, color: ringColor),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerBigText,
                    style: TextStyle(
                      color: AppTheme.textPrimaryOf(context),
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _mode == CalisthenicsMode.amrap
                        ? '$_amrapCompletedRounds vòng'
                        : 'Hiệp $_currentRound / $_totalRounds',
                    style: TextStyle(
                      color: AppTheme.textSecondaryOf(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    final controls = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _addedWeightKg > 0
              ? '$_activeMovementForRound (+${_addedWeightKg.round()}kg)'
              : _activeMovementForRound,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textPrimaryOf(context),
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 18),
        if (_state == _RunState.work &&
            _mode == CalisthenicsMode.emom &&
            !_emomFinishedCurrentMinEarly)
          ElevatedButton.icon(
            key: const ValueKey('emom_done_round_btn'),
            onPressed: () {
              HapticFeedback.mediumImpact();
              setState(() {
                _emomFinishedCurrentMinEarly = true;
                _accumulatedReps += _emomRepsPerMin;
              });
            },
            icon: const Icon(Icons.check_rounded),
            label: Text('Xong $_emomRepsPerMin lần · Nghỉ'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        if (_state == _RunState.work && _mode == CalisthenicsMode.amrap)
          ElevatedButton.icon(
            key: const ValueKey('amrap_plus_round_btn'),
            onPressed: () {
              HapticFeedback.heavyImpact();
              AudioService().playTap();
              setState(() => _amrapCompletedRounds++);
            },
            icon: const Icon(Icons.add_rounded),
            label: Text('+1 Vòng ($_amrapCompletedRounds)'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        if (_state == _RunState.work && _mode == CalisthenicsMode.staticHold)
          ElevatedButton.icon(
            key: const ValueKey('hold_release_btn'),
            onPressed: _completeCurrentHoldSet,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: Text('Xong hiệp giữ (${_currentHoldElapsed}s)'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        if (_state == _RunState.work && _mode == CalisthenicsMode.pyramid)
          ElevatedButton.icon(
            key: const ValueKey('pyramid_step_done_btn'),
            onPressed: _completeCurrentPyramidStep,
            icon: const Icon(Icons.check_rounded),
            label: Text('Xong ${_pyramidSteps[_currentRound - 1]} lần'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _paused = !_paused),
                icon: Icon(
                  _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
                label: Text(_paused ? 'Tiếp tục' : 'Tạm dừng'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.textPrimaryOf(context),
                  side: const BorderSide(color: Colors.black12),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            if (_state == _RunState.rest) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _phaseRemaining = 1),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.blue,
                    side: const BorderSide(color: AppTheme.blue),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Bỏ qua nghỉ'),
                ),
              ),
            ],
          ],
        ),
      ],
    );

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(
          children: [
            Expanded(flex: 5, child: dialWidget),
            const SizedBox(width: 24),
            Expanded(flex: 6, child: SingleChildScrollView(child: controls)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      child: Column(
        children: [
          Expanded(child: Center(child: dialWidget)),
          controls,
        ],
      ),
    );
  }

  Widget _buildDoneView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppTheme.softShadow(opacity: 0.06),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _achievedNewPr
                    ? Icons.emoji_events_rounded
                    : Icons.check_circle_rounded,
                size: 56,
                color: _achievedNewPr ? AppTheme.orange : AppTheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _achievedNewPr ? 'Kỷ lục cá nhân mới!' : 'Đã lưu buổi tập!',
                style: TextStyle(
                  color: AppTheme.textPrimaryOf(context),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_mode.shortTitle} · $_sessionDisplayTitle',
                style: TextStyle(
                  color: AppTheme.textSecondaryOf(context),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  _doneStatChip('Thời gian', _fmtClock(_totalActiveSeconds)),
                  if (_savedKcal > 0)
                    _doneStatChip('Kcal đốt', '$_savedKcal'),
                  if (_accumulatedReps > 0)
                    _doneStatChip('Tổng số lần', '$_accumulatedReps'),
                  if (_mode == CalisthenicsMode.amrap)
                    _doneStatChip('Số vòng', '$_amrapCompletedRounds'),
                  if (_mode == CalisthenicsMode.staticHold)
                    _doneStatChip('Giữ tốt nhất', '${_bestHoldInSession}s'),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  key: const ValueKey('cali_timer_done_back_btn'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Xong',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _doneStatChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.lightGreen,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.primary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: AppTheme.textSecondaryOf(context),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _CleanDialPainter extends CustomPainter {
  const _CleanDialPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = Rect.fromLTWH(
      stroke,
      stroke,
      size.width - stroke * 2,
      size.height - stroke * 2,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = color.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (progress <= 0) return;
    final clamped = progress.clamp(0.0, 1.0);
    final sweep = math.pi * 2 * clamped;
    const start = -math.pi / 2;
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: start,
          endAngle: start + math.pi * 2,
          colors: [color.withValues(alpha: 0.72), color, color.withValues(alpha: 0.72)],
          stops: const [0.0, 0.65, 1.0],
          transform: const GradientRotation(start),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // Điểm sáng ở đầu cung đồng hồ
    final radius = rect.width / 2;
    final endAngle = start + sweep;
    final tip = Offset(
      rect.center.dx + radius * math.cos(endAngle),
      rect.center.dy + radius * math.sin(endAngle),
    );
    canvas.drawCircle(tip, stroke * 0.36, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CleanDialPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Hộp thoại tự nhập tên bài tập quản lý vòng đời [TextEditingController] riêng
/// để tránh lỗi truy cập controller đã dispose trong hiệu ứng đóng dialog.
class _CustomMovementDialog extends StatefulWidget {
  const _CustomMovementDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_CustomMovementDialog> createState() => _CustomMovementDialogState();
}

class _CustomMovementDialogState extends State<_CustomMovementDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tự nhập bài tập'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(
          hintText: 'Ví dụ: Kéo xà +10kg, Dip chậm...',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Chọn'),
        ),
      ],
    );
  }
}
