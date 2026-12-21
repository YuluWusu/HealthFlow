import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, HapticFeedback, SystemUiOverlayStyle;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/health_repository.dart';
import '../data/step_accumulator.dart';
import '../data/step_tracker.dart';
import '../models/user.dart';
import '../services/audio_service.dart';
import '../services/step_counter_service.dart';
import '../theme/app_theme.dart';
import '../utils/steps_summary.dart';
import '../widgets/adaptive_layout.dart';

const List<String> _kWeekdaysShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

String _formatThousandsDot(int value) {
  final text = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buf.write('.');
    buf.write(text[i]);
  }
  return value < 0 ? '-$buf' : buf.toString();
}

/// Màn hình tương tác chuyên biệt cho **Đi bộ & Theo dõi bước chân**:
/// - Tự động đồng bộ cảm biến bước chân phần cứng (`Pedometer`) khi đi lại.
/// - Có chế độ **Bấm giờ phiên đi bộ trực tiếp** (Bắt đầu / Tạm dừng / Hoàn tất).
/// - Cho phép cộng nhanh (+500 / +1.000 / +2.000 bước), nhập số bước tùy chọn,
///   điều chỉnh mục tiêu bước hằng ngày và xem biểu đồ 7 ngày.
class StepTrackerScreen extends StatefulWidget {
  const StepTrackerScreen({super.key});

  @override
  State<StepTrackerScreen> createState() => _StepTrackerScreenState();
}

class _StepTrackerScreenState extends State<StepTrackerScreen> {
  Timer? _walkTimer;
  bool _walkingActive = false;
  bool _walkingPaused = false;
  int _walkElapsedSeconds = 0;
  int _sessionStartSensorSteps = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = AppScope.of(context);
      final user = AuthScope.of(context, listen: false).currentUser;
      if (user != null &&
          app.steps.autoSensorEnabled &&
          app.steps.status == StepTrackerStatus.idle) {
        app.steps.start(userId: user.id, health: app.health).ignore();
      }
      app.steps.flush().ignore();
    });
  }

  @override
  void dispose() {
    _walkTimer?.cancel();
    super.dispose();
  }

  int _currentTotalSteps(StepTracker tracker, HealthRepository health) {
    final week = StepsSummary.lastDays(
      health.metrics,
      todaySteps: math.max(
        tracker.todaySteps,
        StepCounterService.instance.todaySteps,
      ),
    );
    return week.last;
  }

  int _sessionStepsPreview(StepTracker tracker) {
    final sensorDelta = math.max(0, tracker.todaySteps - _sessionStartSensorSteps);
    if (sensorDelta > 0) return sensorDelta;
    // Khi máy ảo / thiết bị chưa phát xung cảm biến thì ước lượng ~100 bước/phút
    // để người dùng thấy tiến độ trực quan trong phiên bấm giờ đi bộ.
    return (_walkElapsedSeconds * 100 / 60).round();
  }

  void _startOrResumeWalk(StepTracker tracker) {
    HapticFeedback.mediumImpact();
    AudioService().playTap();
    if (!_walkingActive) {
      _sessionStartSensorSteps = tracker.todaySteps;
      _walkElapsedSeconds = 0;
    }
    setState(() {
      _walkingActive = true;
      _walkingPaused = false;
    });
    _walkTimer?.cancel();
    _walkTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _walkElapsedSeconds++);
    });
  }

  void _pauseWalk() {
    HapticFeedback.selectionClick();
    _walkTimer?.cancel();
    setState(() => _walkingPaused = true);
  }

  Future<void> _finishWalk(
    StepTracker tracker,
    HealthRepository health,
    User? user,
  ) async {
    _walkTimer?.cancel();
    HapticFeedback.mediumImpact();
    AudioService().playSuccess();

    final sensorDelta = math.max(0, tracker.todaySteps - _sessionStartSensorSteps);
    final estimatedSteps = (_walkElapsedSeconds * 100 / 60).round();
    // Nếu cảm biến phần cứng chưa tự cộng bước nào nhưng người dùng đã đi bộ
    // có bấm giờ, ghi nhận số bước ước tính theo thời gian đi bộ.
    final toCredit = sensorDelta > 0 ? 0 : estimatedSteps;
    final recordedSteps = sensorDelta > 0 ? sensorDelta : estimatedSteps;

    setState(() {
      _walkingActive = false;
      _walkingPaused = false;
      _walkElapsedSeconds = 0;
    });

    if (toCredit > 0) {
      await _addSteps(
        delta: toCredit,
        tracker: tracker,
        health: health,
        user: user,
        silentSnack: true,
      );
    } else {
      await tracker.flush();
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            recordedSteps > 0
                ? 'Đã hoàn tất phiên đi bộ (+${_formatThousandsDot(recordedSteps)} bước)!'
                : 'Đã kết thúc phiên đi bộ.',
          ),
        ),
      );
  }

  Future<void> _addSteps({
    required int delta,
    required StepTracker tracker,
    required HealthRepository health,
    required User? user,
    bool silentSnack = false,
  }) async {
    if (delta <= 0) return;
    HapticFeedback.lightImpact();
    AudioService().playTap();

    final currentDisplayed = _currentTotalSteps(tracker, health);
    final syncGap = math.max(0, currentDisplayed - tracker.todaySteps);
    await tracker.addManualSteps(
      syncGap + delta,
      userId: user?.id,
      health: health,
    );
    if (user != null) {
      StepCounterService.instance.syncTotal(
        user.id,
        tracker.todaySteps,
      );
    }

    if (!mounted || silentSnack) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã cộng thêm +${_formatThousandsDot(delta)} bước chân!'),
        ),
      );
  }

  Future<void> _openCustomStepsDialog(
    StepTracker tracker,
    HealthRepository health,
    User? user,
  ) async {
    final added = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomStepInputDialog(),
    );
    if (added == null || added <= 0 || !mounted) return;
    await _addSteps(
      delta: added,
      tracker: tracker,
      health: health,
      user: user,
    );
  }

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tracker = app.steps;
    final health = app.health;
    final user = AuthScope.of(context).currentUser;
    final isLandscape = AdaptiveLayout.isLandscape(context);

    return LeaderThemeScope(
      child: Builder(
        builder: (context) {
          final isDark = AppTheme.isDark(context);
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [
                        Color(0xFF0A3327),
                        Color(0xFF0E4031),
                        AppTheme.darkBackground,
                      ]
                    : const [
                        Color(0xFF0F4C3A),
                        Color(0xFF145A43),
                        Color(0xFFF3F7F5),
                      ],
                stops: const [0.0, 0.32, 0.32],
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                toolbarHeight: isLandscape ? 46 : kToolbarHeight,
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
                title: const Text(
                  'Đi bộ & Bước chân',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              body: SafeArea(
                top: false,
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    tracker,
                    health,
                    StepCounterService.instance,
                  ]),
                  builder: (context, _) {
                    final month = StepsSummary.lastDays(
                      health.metrics,
                      todaySteps: math.max(
                        tracker.todaySteps,
                        StepCounterService.instance.todaySteps,
                      ),
                      days: 30,
                    );
                    final week = month.sublist(month.length - 7);
                    final todaySteps = week.last;
                    final goal = tracker.goal;
                    final progress =
                        (todaySteps / goal).clamp(0.0, 1.0).toDouble();
                    final stats = StepStats(
                      heightCm: user?.heightCm ?? 165,
                      weightKg: user?.weightKg ?? 60,
                    );
                    final streak = StepsSummary.streak(month, goal);
                    final best = month.fold<int>(0, math.max);
                    final nonZero = week.where((v) => v > 0).toList();
                    final avg7 = nonZero.isEmpty
                        ? 0
                        : (nonZero.reduce((a, b) => a + b) / nonZero.length)
                            .round();

                    final heroCard = _buildHeroRingCard(
                      tracker: tracker,
                      todaySteps: todaySteps,
                      goal: goal,
                      progress: progress,
                      stats: stats,
                      compact: isLandscape,
                    );

                    final walkSessionCard = _buildLiveWalkSessionCard(
                      tracker: tracker,
                      health: health,
                      user: user,
                      stats: stats,
                    );

                    final quickAddCard = _buildQuickAddCard(
                      tracker: tracker,
                      health: health,
                      user: user,
                    );

                    final analyticsCard = _buildHistoryAndGoalCard(
                      tracker: tracker,
                      week: week,
                      goal: goal,
                      streak: streak,
                      avg7: avg7,
                      best: best,
                    );

                    if (isLandscape) {
                      return AdaptiveTwoPane(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                        left: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heroCard,
                            const SizedBox(height: 14),
                            quickAddCard,
                          ],
                        ),
                        right: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            walkSessionCard,
                            const SizedBox(height: 14),
                            analyticsCard,
                          ],
                        ),
                      );
                    }

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: [
                        heroCard,
                        const SizedBox(height: 16),
                        walkSessionCard,
                        const SizedBox(height: 16),
                        quickAddCard,
                        const SizedBox(height: 16),
                        analyticsCard,
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroRingCard({
    required StepTracker tracker,
    required int todaySteps,
    required int goal,
    required double progress,
    required StepStats stats,
    required bool compact,
  }) {
    final reached = todaySteps >= goal;
    final remaining = math.max(0, goal - todaySteps);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final (IconData statusIcon, String statusLabel, Color statusColor) =
        switch (tracker.status) {
      StepTrackerStatus.tracking => (
          Icons.sensors_rounded,
          'Đếm tự động đang bật',
          AppTheme.primary,
        ),
      StepTrackerStatus.pausedByUser => (
          Icons.pause_circle_outline_rounded,
          'Đã tắt đếm tự động',
          textSecondary,
        ),
      StepTrackerStatus.permissionDenied => (
          Icons.privacy_tip_outlined,
          'Chưa cấp quyền đếm bước tự động',
          AppTheme.orange,
        ),
      StepTrackerStatus.unsupported => (
          Icons.directions_walk_rounded,
          'Chế độ bấm giờ & nhập bước thủ công',
          AppTheme.blue,
        ),
      StepTrackerStatus.starting || StepTrackerStatus.idle => (
          Icons.motion_photos_on_rounded,
          tracker.autoSensorEnabled
              ? 'Cảm biến sẵn sàng ghi nhận'
              : 'Đã tắt đếm tự động',
          tracker.autoSensorEnabled ? AppTheme.primary : textSecondary,
        ),
    };

    return Container(
      padding: EdgeInsets.all(compact ? 18 : 22),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: AppTheme.softShadow(opacity: 0.08),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(statusIcon, size: 18, color: statusColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                      if (tracker.status == StepTrackerStatus.pausedByUser)
                        Text(
                          'Chỉ ghi nhận khi bấm giờ hoặc cộng tay',
                          style: TextStyle(
                            fontSize: 11,
                            color: textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (tracker.status == StepTrackerStatus.permissionDenied)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: AppTheme.orange,
                    ),
                    onPressed: () async {
                      await tracker.retry();
                      if (tracker.status ==
                          StepTrackerStatus.permissionDenied) {
                        await tracker.openSystemSettings();
                      }
                    },
                    child: const Text(
                      'Cấp quyền',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  Switch.adaptive(
                    key: const ValueKey('auto_sensor_switch'),
                    value: tracker.autoSensorEnabled,
                    activeTrackColor: AppTheme.primary,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (enabled) async {
                      HapticFeedback.selectionClick();
                      AudioService().playTap();
                      await tracker.setAutoSensorEnabled(enabled);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, _) {
              final ringDim = compact ? 168.0 : 196.0;
              return SizedBox(
                width: ringDim,
                height: ringDim,
                child: CustomPaint(
                  painter: _LargeStepRingPainter(
                    progress: animatedProgress,
                    color: reached ? AppTheme.primary : AppTheme.blue,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          reached
                              ? Icons.emoji_events_rounded
                              : Icons.directions_walk_rounded,
                          color: reached ? AppTheme.primary : AppTheme.blue,
                          size: 28,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatThousandsDot(todaySteps),
                          key: const ValueKey('step_tracker_today_value'),
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          '/ ${_formatThousandsDot(goal)} bước',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            reached
                ? 'Tuyệt vời! Bạn đã hoàn thành mục tiêu bước chân hôm nay 🎉'
                : 'Còn ${_formatThousandsDot(remaining)} bước nữa để cán mốc hôm nay',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: reached ? AppTheme.primary : textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _MetricPill(
                  icon: Icons.route_rounded,
                  color: AppTheme.primary,
                  value: '${stats.km(todaySteps).toStringAsFixed(2)} km',
                  label: 'Quãng đường',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricPill(
                  icon: Icons.local_fire_department_rounded,
                  color: AppTheme.orange,
                  value: '${stats.kcal(todaySteps).round()} kcal',
                  label: 'Tiêu hao',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricPill(
                  icon: Icons.timer_outlined,
                  color: AppTheme.blue,
                  value: '${stats.activeMinutes(todaySteps)} phút',
                  label: 'Vận động',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveWalkSessionCard({
    required StepTracker tracker,
    required HealthRepository health,
    required User? user,
    required StepStats stats,
  }) {
    final sessionSteps = _walkingActive ? _sessionStepsPreview(tracker) : 0;
    final sessionKm = stats.km(sessionSteps);
    final sessionKcal = stats.kcal(sessionSteps).round();
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _walkingActive
              ? const [Color(0xFF134E4A), Color(0xFF0F766E)]
              : (isDark
                  ? const [AppTheme.darkSurface, AppTheme.darkSurfaceElevated]
                  : const [Color(0xFFFFFFFF), Color(0xFFF6FBF8)]),
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _walkingActive
              ? Colors.transparent
              : AppTheme.primary.withValues(alpha: 0.18),
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _walkingActive
                      ? Colors.white.withValues(alpha: 0.18)
                      : AppTheme.tintOf(
                          context,
                          AppTheme.lightGreen,
                          AppTheme.primary,
                        ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_run_rounded,
                  color: _walkingActive ? Colors.white : AppTheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phiên đi bộ bấm giờ trực tiếp',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: _walkingActive ? Colors.white : textPrimary,
                      ),
                    ),
                    Text(
                      _walkingActive
                          ? (_walkingPaused
                              ? 'Đang tạm dừng — bấm Tiếp tục khi sẵn sàng'
                              : 'Đang bấm giờ và theo dõi quãng đường đi bộ...')
                          : 'Bấm bắt đầu khi bạn ra ngoài đi dạo hoặc đi bộ thể dục',
                      style: TextStyle(
                        fontSize: 12,
                        color: _walkingActive ? Colors.white70 : textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_walkingActive) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _SessionCounterCol(
                    value: _formatClock(_walkElapsedSeconds),
                    label: 'Thời gian',
                  ),
                  _SessionCounterCol(
                    value: '+${_formatThousandsDot(sessionSteps)}',
                    label: 'Bước phiên này',
                  ),
                  _SessionCounterCol(
                    value: '${sessionKm.toStringAsFixed(2)} km · $sessionKcal kcal',
                    label: 'Ước tính',
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!_walkingActive)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                key: const ValueKey('start_walk_session_btn'),
                onPressed: () => _startOrResumeWalk(tracker),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'Bắt đầu phiên đi bộ',
                  style: TextStyle(fontWeight: FontWeight.bold),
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
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _walkingPaused
                        ? () => _startOrResumeWalk(tracker)
                        : _pauseWalk,
                    icon: Icon(
                      _walkingPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                    ),
                    label: Text(_walkingPaused ? 'Tiếp tục' : 'Tạm dừng'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    key: const ValueKey('finish_walk_session_btn'),
                    onPressed: () => _finishWalk(tracker, health, user),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text(
                      'Hoàn tất & Lưu',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F766E),
                      elevation: 0,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildQuickAddCard({
    required StepTracker tracker,
    required HealthRepository health,
    required User? user,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ghi nhận bước chân thủ công',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Dùng khi bạn đi bộ trên máy chạy hoặc không mang điện thoại theo người.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in const [500, 1000, 2000])
                ActionChip(
                  key: ValueKey('quick_step_add_$preset'),
                  avatar: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppTheme.primary,
                  ),
                  label: Text('+${_formatThousandsDot(preset)} bước'),
                  backgroundColor: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  side: BorderSide.none,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                    fontSize: 12.5,
                  ),
                  onPressed: () => _addSteps(
                    delta: preset,
                    tracker: tracker,
                    health: health,
                    user: user,
                  ),
                ),
              ActionChip(
                key: const ValueKey('custom_step_input_chip'),
                avatar: const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: AppTheme.blue,
                ),
                label: const Text('Nhập số khác...'),
                backgroundColor: AppTheme.tintOf(
                  context,
                  AppTheme.lightBlue,
                  AppTheme.blue,
                ),
                side: BorderSide.none,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.blue,
                  fontSize: 12.5,
                ),
                onPressed: () => _openCustomStepsDialog(tracker, health, user),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryAndGoalCard({
    required StepTracker tracker,
    required List<int> week,
    required int goal,
    required int streak,
    required int avg7,
    required int best,
  }) {
    final today = DateTime.now();
    final peak = math.max(goal, week.fold<int>(0, math.max));

    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Phong độ 7 ngày & Mục tiêu',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _RecordTile(
                emoji: '🔥',
                value: '$streak ngày',
                caption: 'Chuỗi đạt chuẩn',
              ),
              const SizedBox(width: 8),
              _RecordTile(
                emoji: '📈',
                value: _formatThousandsDot(avg7),
                caption: 'Trung bình 7 ngày',
              ),
              const SizedBox(width: 8),
              _RecordTile(
                emoji: '🏆',
                value: _formatThousandsDot(best),
                caption: 'Kỷ lục 30 ngày',
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 118,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < week.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          week[i] >= 1000
                              ? '${(week[i] / 1000).toStringAsFixed(1)}k'
                              : '${week[i]}',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 18,
                          height: math.max(6.0, (week[i] / peak) * 76),
                          decoration: BoxDecoration(
                            color: week[i] >= goal
                                ? AppTheme.primary
                                : (i == week.length - 1
                                    ? AppTheme.blue
                                    : AppTheme.blue.withValues(alpha: 0.32)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _kWeekdaysShort[DateTime(
                                    today.year,
                                    today.month,
                                    today.day - (week.length - 1 - i),
                                  ).weekday -
                              1],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == week.length - 1
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: i == week.length - 1
                                ? textPrimary
                                : textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mục tiêu bước mỗi ngày',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                '${_formatThousandsDot(goal)} bước',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          Slider(
            value: goal.toDouble().clamp(2000, 20000).toDouble(),
            min: 2000,
            max: 20000,
            divisions: 36,
            activeColor: AppTheme.primary,
            onChanged: (v) => tracker.setGoal((v / 500).round() * 500),
          ),
        ],
      ),
    );
  }
}

class _LargeStepRingPainter extends CustomPainter {
  const _LargeStepRingPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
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
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LargeStepRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCounterCol extends StatelessWidget {
  const _SessionCounterCol({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.emoji,
    required this.value,
    required this.caption,
  });

  final String emoji;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: AppTheme.tintOf(
            context,
            AppTheme.lightGreen,
            AppTheme.primary,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomStepInputDialog extends StatefulWidget {
  const _CustomStepInputDialog();

  @override
  State<_CustomStepInputDialog> createState() => _CustomStepInputDialogState();
}

class _CustomStepInputDialogState extends State<_CustomStepInputDialog> {
  final _ctrl = TextEditingController(text: '1500');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_ctrl.text.trim());
    if (parsed == null || parsed <= 0 || parsed > 100000) {
      setState(() => _error = 'Nhập số bước hợp lệ (1 – 100.000).');
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Cộng thêm bước chân'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Số bước muốn cộng thêm',
          suffixText: 'bước',
          errorText: _error,
          prefixIcon: const Icon(Icons.directions_walk_rounded, size: 20),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
