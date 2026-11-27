import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_scope.dart';
import '../data/nutrition_repository.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../screens/breathing_screen.dart';
import '../screens/health_coach_screen.dart';
import '../screens/heart_rate_measure_screen.dart';
import '../screens/step_tracker_screen.dart';
import '../services/audio_service.dart';
import '../services/step_counter_service.dart';
import '../theme/app_theme.dart';

/// Tính điểm phong độ sức khỏe hôm nay (0 – 100) từ dữ liệu thực tế của cả 3 module.
int computeDailyWellnessScore({
  required AppData app,
  required User? user,
}) {
  final summary = app.nutrition.summary;
  final calorieRatio = summary.calorieGoal > 0
      ? (summary.calories / summary.calorieGoal).clamp(0.0, 1.2)
      : 0.0;
  // Đạt gần 85-105% mục tiêu calo cho tối đa 30 điểm.
  final caloriePts = calorieRatio <= 1.0
      ? (calorieRatio * 30).round()
      : ((1.2 - calorieRatio).clamp(0.0, 0.2) / 0.2 * 10 + 20).round();

  final waterGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
  final waterRatio =
      waterGoal > 0 ? (app.nutrition.waterMl / waterGoal).clamp(0.0, 1.0) : 0.0;
  final waterPts = (waterRatio * 30).round();

  final workoutPts = (app.workout.goalProgress.clamp(0.0, 1.0) * 25).round();

  final hasMetrics = app.health.metrics.isNotEmpty;
  final healthPts = hasMetrics ? 15 : 5;

  return (caloriePts + waterPts + workoutPts + healthPts).clamp(0, 100);
}

String wellnessScoreStatus(int score) {
  if (score >= 80) return 'Phong độ đỉnh cao';
  if (score >= 55) return 'Đang vào guồng tốt';
  if (score >= 30) return 'Khởi đầu tích cực';
  return 'Sẵn sàng bứt phá';
}

/// Vòng điểm sức khỏe nhỏ gọn đặt trực tiếp trong Hero Header của Trang chủ.
class DailyWellnessScoreBadge extends StatelessWidget {
  const DailyWellnessScoreBadge({
    super.key,
    required this.score,
  });

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: (score / 100).clamp(0.05, 1.0),
                  strokeWidth: 4,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFA7F3D0),
                  ),
                ),
                Text(
                  '$score',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Điểm sinh lực',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  wellnessScoreStatus(score),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 1. MẦM CÂY SINH LỰC FLOWY (Tương tác nuôi cây sức khỏe vui nhộn)
// =============================================================================

class VitalityCompanionCard extends StatefulWidget {
  const VitalityCompanionCard({
    super.key,
    required this.app,
    required this.user,
  });

  final AppData app;
  final User? user;

  @override
  State<VitalityCompanionCard> createState() => _VitalityCompanionCardState();
}

class _VitalityCompanionCardState extends State<VitalityCompanionCard>
    with SingleTickerProviderStateMixin {
  static const List<String> _cheers = [
    'Chạm vào mình mỗi khi bạn cần tiếp thêm năng lượng nha! 🌱',
    'Uống thêm một ngụm nước mát để cả hai cùng tươi tắn nào! 💧',
    'Hôm nay bạn đã cố gắng rất nhiều rồi, tự hào về bạn lắm! ✨',
    'Nhớ thả lỏng hai vai và hít sâu 3 nhịp thật êm nhé! 🍃',
    'Mỗi thói quen nhỏ hôm nay là một bông hoa khỏe mạnh ngày mai! 🌸',
  ];

  late final AnimationController _bounceController;
  int _petBonus = 0;
  int _quoteIndex = 0;
  bool _showSparkle = false;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _loadCareBonus();
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  String _todayKey() {
    final now = DateTime.now();
    final uid = widget.user?.id ?? 'guest';
    return 'hf_plant_care_v1_${uid}_${now.year}_${now.month}_${now.day}';
  }

  Future<void> _loadCareBonus() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_todayKey()) ?? 0;
    if (mounted) {
      setState(() => _petBonus = saved);
    }
  }

  Future<void> _petPlant() async {
    HapticFeedback.lightImpact();
    AudioService().playTap();
    _bounceController.forward(from: 0);
    final nextBonus = (_petBonus + 3).clamp(0, 20);
    setState(() {
      _petBonus = nextBonus;
      _quoteIndex = (_quoteIndex + 1) % _cheers.length;
      _showSparkle = true;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_todayKey(), nextBonus);
  }

  Future<void> _waterPlant() async {
    final user = widget.user;
    HapticFeedback.mediumImpact();
    AudioService().playTap();
    _bounceController.forward(from: 0);
    if (user != null) {
      final cup = widget.app.nutrition.cupMl;
      await widget.app.nutrition.addWater(userId: user.id, deltaMl: cup);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Đã tưới cây & cộng +$cup ml nước cho bạn! 💧'),
            ),
          );
      }
    }
    setState(() {
      _quoteIndex = 1;
      _showSparkle = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final baseScore = computeDailyWellnessScore(
      app: widget.app,
      user: widget.user,
    );
    final vitality = (baseScore + _petBonus).clamp(0, 100);
    final stage = vitality >= 80
        ? 3
        : vitality >= 55
            ? 2
            : vitality >= 28
                ? 1
                : 0;
    const stageNames = [
      'Hạt Mầm Nhỏ',
      'Chồi Non Tươi Tắn',
      'Cây Xanh Rạng Rỡ',
      'Cây Nở Hoa Ánh Dương',
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF143326),
                  AppTheme.darkSurface,
                ]
              : [
                  const Color(0xFFE7F8EF),
                  const Color(0xFFF6FBF8),
                ],
        ),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: isDark ? 0.32 : 0.18),
        ),
        boxShadow: isDark ? null : AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.eco_rounded,
                        size: 14,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          stageNames[stage],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Sinh lực $vitality/100',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                key: const ValueKey('vitality_plant_avatar'),
                onTap: _petPlant,
                child: AnimatedBuilder(
                  animation: _bounceController,
                  builder: (context, child) {
                    final t = _bounceController.value;
                    final scale = 1.0 + math.sin(t * math.pi) * 0.12;
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Stack(
                    alignment: Alignment.topRight,
                    children: [
                      Container(
                        width: 88,
                        height: 94,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: CustomPaint(
                          painter: _PlantCompanionPainter(
                            stage: stage,
                            vitality: vitality,
                          ),
                        ),
                      ),
                      if (_showSparkle)
                        const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 16,
                            color: Color(0xFFEC4899),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bạn đồng hành Flowy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppTheme.darkSurfaceElevated
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _cheers[_quoteIndex],
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _MiniActionPill(
                icon: Icons.water_drop_rounded,
                label: 'Tưới +${widget.app.nutrition.cupMl}ml',
                color: AppTheme.blue,
                onTap: _waterPlant,
              ),
              _MiniActionPill(
                icon: Icons.air_rounded,
                label: 'Thở dịu tâm trí',
                color: AppTheme.primary,
                onTap: () {
                  AudioService().playTap();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BreathingScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlantCompanionPainter extends CustomPainter {
  const _PlantCompanionPainter({
    required this.stage,
    required this.vitality,
  });

  final int stage;
  final int vitality;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final bottom = size.height - 12;

    // Vầng sáng sinh lực phía sau
    final glowPaint = Paint()
      ..color = const Color(0xFF34D399).withValues(alpha: 0.16);
    canvas.drawCircle(Offset(cx, size.height * 0.42), 32, glowPaint);

    // Chậu cây đất nung dễ thương
    final potPaint = Paint()..color = const Color(0xFFE07A5F);
    final potRimPaint = Paint()..color = const Color(0xFFD0674C);
    final potPath = Path()
      ..moveTo(cx - 22, bottom - 26)
      ..lineTo(cx + 22, bottom - 26)
      ..lineTo(cx + 17, bottom)
      ..lineTo(cx - 17, bottom)
      ..close();
    canvas.drawPath(potPath, potPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, bottom - 27),
          width: 48,
          height: 7,
        ),
        const Radius.circular(4),
      ),
      potRimPaint,
    );

    // Khuôn mặt mỉm cười trên chậu
    final facePaint = Paint()
      ..color = const Color(0xFF4A251D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final eyeFill = Paint()..color = const Color(0xFF4A251D);
    canvas.drawCircle(Offset(cx - 7, bottom - 15), 1.8, eyeFill);
    canvas.drawCircle(Offset(cx + 7, bottom - 15), 1.8, eyeFill);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, bottom - 13),
        width: 9,
        height: 6,
      ),
      0.15,
      math.pi - 0.3,
      false,
      facePaint,
    );

    // Thân cây
    final stemHeight = 18.0 + stage * 10.0;
    final stemTop = bottom - 30 - stemHeight;
    final stemPaint = Paint()
      ..color = const Color(0xFF1E8E5A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    final stemPath = Path()
      ..moveTo(cx, bottom - 30)
      ..quadraticBezierTo(cx - 3, bottom - 30 - stemHeight / 2, cx, stemTop);
    canvas.drawPath(stemPath, stemPaint);

    // Lá cây mọc thêm theo cấp độ
    final leafPaint = Paint()..color = const Color(0xFF2BB673);
    void drawLeaf(Offset anchor, double angle, double len) {
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(angle);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * 0.5, -len * 0.45, len, 0)
        ..quadraticBezierTo(len * 0.5, len * 0.45, 0, 0);
      canvas.drawPath(p, leafPaint);
      canvas.restore();
    }

    drawLeaf(Offset(cx, stemTop + 6), -2.4, 15);
    drawLeaf(Offset(cx, stemTop + 6), -0.7, 15);

    if (stage >= 1) {
      drawLeaf(Offset(cx, stemTop + 16), -2.6, 17);
      drawLeaf(Offset(cx, stemTop + 16), -0.5, 17);
    }
    if (stage >= 2) {
      drawLeaf(Offset(cx, stemTop + 2), -1.57, 16);
    }
    // Cấp 3: Nở bông hoa vàng hồng rực rỡ trên đỉnh!
    if (stage >= 3) {
      final petalPaint = Paint()..color = const Color(0xFFF472B6);
      for (var i = 0; i < 5; i++) {
        final a = (i * 2 * math.pi) / 5;
        canvas.drawCircle(
          Offset(cx + math.cos(a) * 6.5, stemTop - 3 + math.sin(a) * 6.5),
          4.5,
          petalPaint,
        );
      }
      canvas.drawCircle(
        Offset(cx, stemTop - 3),
        4,
        Paint()..color = const Color(0xFFFBBF24),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PlantCompanionPainter oldDelegate) {
    return oldDelegate.stage != stage || oldDelegate.vitality != vitality;
  }
}

class _MiniActionPill extends StatelessWidget {
  const _MiniActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 2. VÒNG QUAY THỬ THÁCH MINI 60 GIÂY (Mini-Quest có đồng hồ đếm ngược trực tiếp)
// =============================================================================

class _MiniQuest {
  const _MiniQuest({
    required this.title,
    required this.subtitle,
    required this.seconds,
    required this.xp,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final int seconds;
  final int xp;
  final IconData icon;
  final Color color;
}

class DailyMiniQuestCard extends StatefulWidget {
  const DailyMiniQuestCard({
    super.key,
    required this.userId,
  });

  final String? userId;

  @override
  State<DailyMiniQuestCard> createState() => _DailyMiniQuestCardState();
}

class _DailyMiniQuestCardState extends State<DailyMiniQuestCard> {
  static const List<_MiniQuest> _quests = [
    _MiniQuest(
      title: 'Đứng dậy vươn vai mở ngực',
      subtitle: 'Giảm mỏi cổ vai gáy ngay tại bàn làm việc',
      seconds: 45,
      xp: 15,
      icon: Icons.accessibility_new_rounded,
      color: AppTheme.primary,
    ),
    _MiniQuest(
      title: 'Quy tắc mắt 20-20-20',
      subtitle: 'Nhìn xa 6 mét và chớp mắt chậm giúp dịu mắt',
      seconds: 30,
      xp: 10,
      icon: Icons.visibility_outlined,
      color: AppTheme.blue,
    ),
    _MiniQuest(
      title: 'Hít thở hộp 4-4-4-4',
      subtitle: 'Hít 4s · Giữ 4s · Thở 4s giúp hạ nhịp tim',
      seconds: 60,
      xp: 20,
      icon: Icons.self_improvement_rounded,
      color: AppTheme.purple,
    ),
    _MiniQuest(
      title: 'Đi bộ nâng gối nhẹ tại chỗ',
      subtitle: 'Kích hoạt tuần hoàn máu và đốt năng lượng nhanh',
      seconds: 60,
      xp: 20,
      icon: Icons.directions_walk_rounded,
      color: AppTheme.orange,
    ),
    _MiniQuest(
      title: 'Nhón gót chân 20 nhịp',
      subtitle: 'Tăng bơm máu từ bắp chân về tim hiệu quả',
      seconds: 40,
      xp: 15,
      icon: Icons.bolt_rounded,
      color: AppTheme.pink,
    ),
  ];

  int _questIndex = 0;
  int _remainingSeconds = 45;
  bool _isRunning = false;
  int _totalXp = 0;
  int _completedToday = 0;
  Timer? _timer;

  String get _xpKey => 'hf_quest_xp_v1_${widget.userId ?? 'guest'}';

  String _doneTodayKey() {
    final d = DateTime.now();
    return 'hf_quest_done_${widget.userId ?? 'guest'}_${d.year}_${d.month}_${d.day}';
  }

  @override
  void initState() {
    super.initState();
    _remainingSeconds = _quests.first.seconds;
    _loadStats();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _totalXp = prefs.getInt(_xpKey) ?? 0;
      _completedToday = prefs.getInt(_doneTodayKey()) ?? 0;
    });
  }

  void _shuffleQuest() {
    HapticFeedback.selectionClick();
    AudioService().playTap();
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _questIndex = (_questIndex + 1) % _quests.length;
      _remainingSeconds = _quests[_questIndex].seconds;
    });
  }

  void _toggleTimer() {
    HapticFeedback.lightImpact();
    AudioService().playTap();
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
      return;
    }

    setState(() => _isRunning = true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _completeQuest();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _completeQuest() async {
    _timer?.cancel();
    HapticFeedback.mediumImpact();
    AudioService().playSuccess();
    final quest = _quests[_questIndex];
    final nextXp = _totalXp + quest.xp;
    final nextDone = _completedToday + 1;
    setState(() {
      _isRunning = false;
      _totalXp = nextXp;
      _completedToday = nextDone;
      _questIndex = (_questIndex + 1) % _quests.length;
      _remainingSeconds = _quests[_questIndex].seconds;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_xpKey, nextXp);
    await prefs.setInt(_doneTodayKey(), nextDone);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Tuyệt vời! Bạn vừa nhận +${quest.xp} XP năng lượng 🎉',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final quest = _quests[_questIndex];
    final progress = 1.0 - (_remainingSeconds / quest.seconds).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderColorOf(context)),
        boxShadow: isDark ? null : AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.orange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.casino_rounded,
                        size: 14,
                        color: AppTheme.orange,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Thử thách · $_totalXp XP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (_completedToday > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: Text(
                    '$_completedToday ✓',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'Đổi thử thách khác',
                onPressed: _shuffleQuest,
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 19,
                  color: textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: quest.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(quest.icon, color: quest.color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quest.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quest.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _isRunning ? progress : 0,
              minHeight: 5,
              backgroundColor: quest.color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(quest.color),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_outlined, size: 15, color: quest.color),
                    const SizedBox(width: 5),
                    Text(
                      '${_remainingSeconds}s · +${quest.xp} XP',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _toggleTimer,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: Icon(
                  _isRunning
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 17,
                ),
                label: Text(_isRunning ? 'Tạm dừng' : 'Bắt đầu'),
              ),
              OutlinedButton(
                onPressed: _completeQuest,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Xong ngay'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. TRẠM CẢM XÚC & NĂNG LƯỢNG HÔM NAY (Check-in tâm trạng + gợi ý 1 chạm)
// =============================================================================

class _MoodOption {
  const _MoodOption({
    required this.id,
    required this.emoji,
    required this.label,
    required this.tip,
    required this.actionLabel,
    required this.color,
  });

  final String id;
  final String emoji;
  final String label;
  final String tip;
  final String actionLabel;
  final Color color;
}

class MoodEnergyCheckInCard extends StatefulWidget {
  const MoodEnergyCheckInCard({
    super.key,
    required this.app,
    required this.user,
    this.onNavigateTab,
  });

  final AppData app;
  final User? user;
  final ValueChanged<int>? onNavigateTab;

  @override
  State<MoodEnergyCheckInCard> createState() => _MoodEnergyCheckInCardState();
}

class _MoodEnergyCheckInCardState extends State<MoodEnergyCheckInCard> {
  static const List<_MoodOption> _moods = [
    _MoodOption(
      id: 'great',
      emoji: '🤩',
      label: 'Hứng khởi',
      tip: 'Năng lượng đang rất sung! Tranh thủ hoàn thành một bài tập ngắn nhé.',
      actionLabel: 'Mở Tập luyện',
      color: AppTheme.primary,
    ),
    _MoodOption(
      id: 'good',
      emoji: '😊',
      label: 'Vui vẻ',
      tip: 'Tinh thần tích cực giúp hệ miễn dịch và giấc ngủ tốt hơn mỗi ngày.',
      actionLabel: 'Hỏi Trợ lý AI',
      color: AppTheme.blue,
    ),
    _MoodOption(
      id: 'calm',
      emoji: '😌',
      label: 'Bình yên',
      tip: 'Nhịp độ nhẹ nhàng. Hãy duy trì đủ nước và bữa ăn cân bằng hôm nay.',
      actionLabel: '+1 cốc nước',
      color: Color(0xFF0D9488),
    ),
    _MoodOption(
      id: 'tired',
      emoji: '😴',
      label: 'Hơi mệt',
      tip: 'Cơ thể đang báo hiệu cần nghỉ ngắn và bù nước để tỉnh táo lại.',
      actionLabel: 'Uống nước ngay',
      color: AppTheme.orange,
    ),
    _MoodOption(
      id: 'stressed',
      emoji: '🤯',
      label: 'Áp lực',
      tip: 'Đừng quá sức nhé. 1 phút thở chậm sẽ giúp hạ nhịp tim rất nhanh.',
      actionLabel: 'Thở thư giãn',
      color: AppTheme.pink,
    ),
  ];

  String? _selectedMoodId;

  String _storageKey() {
    final now = DateTime.now();
    final uid = widget.user?.id ?? 'guest';
    return 'hf_mood_v1_${uid}_${now.year}_${now.month}_${now.day}';
  }

  @override
  void initState() {
    super.initState();
    _loadMood();
  }

  Future<void> _loadMood() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey());
    if (mounted && saved != null) {
      setState(() => _selectedMoodId = saved);
    }
  }

  Future<void> _selectMood(String id) async {
    HapticFeedback.selectionClick();
    AudioService().playTap();
    setState(() => _selectedMoodId = id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey(), id);
  }

  Future<void> _triggerMoodAction(_MoodOption mood) async {
    AudioService().playTap();
    switch (mood.id) {
      case 'great':
        widget.onNavigateTab?.call(2);
      case 'good':
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HealthCoachScreen()),
        );
      case 'calm':
      case 'tired':
        final u = widget.user;
        if (u != null) {
          final cup = widget.app.nutrition.cupMl;
          await widget.app.nutrition.addWater(userId: u.id, deltaMl: cup);
          if (mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(content: Text('Đã nạp thêm +$cup ml nước mát!')),
              );
          }
        }
      case 'stressed':
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final activeMood = _moods.where((m) => m.id == _selectedMoodId).firstOrNull;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderColorOf(context)),
        boxShadow: isDark ? null : AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hôm nay bạn cảm thấy thế nào?',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < _moods.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _MoodTile(
                    option: _moods[i],
                    selected: _selectedMoodId == _moods[i].id,
                    onTap: () => _selectMood(_moods[i].id),
                  ),
                ),
              ],
            ],
          ),
          if (activeMood != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: activeMood.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      activeMood.tip,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _triggerMoodAction(activeMood),
                    style: TextButton.styleFrom(
                      foregroundColor: activeMood.color,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      activeMood.actionLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoodTile extends StatelessWidget {
  const _MoodTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _MoodOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppTheme.textSecondaryOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? option.color.withValues(alpha: 0.16)
              : AppTheme.backgroundOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? option.color : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(option.emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                option.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? option.color : textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. DẢI CÔNG CỤ THÔNG MINH 1 CHẠM TRÊN TRANG CHỦ
// =============================================================================

class SmartToolsBentoStrip extends StatelessWidget {
  const SmartToolsBentoStrip({
    super.key,
    this.onQuickWeight,
  });

  final VoidCallback? onQuickWeight;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Column(
      children: [
        // Hai thẻ tương tác nổi bật cho Đo nhịp tim & Đi bộ đếm bước chân
        ListenableBuilder(
          listenable: Listenable.merge([
            app.steps,
            app.health,
            StepCounterService.instance,
          ]),
          builder: (context, _) {
            final liveSteps = math.max(
              app.steps.todaySteps,
              StepCounterService.instance.todaySteps,
            );
            final latestHr = app.health.latestOf(HealthMetricType.heartRate);
            final hrText = latestHr != null
                ? '${latestHr.value.round()} bpm gần nhất'
                : 'Đo bằng camera 30s';
            final stepText = liveSteps > 0
                ? '$liveSteps / ${app.steps.goal} bước'
                : 'Tự động & bấm giờ';

            return Row(
              children: [
                Expanded(
                  child: _FeaturedInteractiveToolCard(
                    key: const ValueKey('home_hero_heart_rate_card'),
                    icon: Icons.monitor_heart_rounded,
                    title: 'Đo nhịp tim',
                    subtitle: hrText,
                    badge: 'Mở đo >',
                    gradient: const [Color(0xFFE11D48), Color(0xFFF43F5E)],
                    onTap: () {
                      AudioService().playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HeartRateMeasureScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FeaturedInteractiveToolCard(
                    key: const ValueKey('home_hero_step_tracker_card'),
                    icon: Icons.directions_walk_rounded,
                    title: 'Đi bộ & Bước',
                    subtitle: stepText,
                    badge: 'Theo dõi >',
                    gradient: const [Color(0xFF0D9488), Color(0xFF10B981)],
                    onTap: () {
                      AudioService().playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StepTrackerScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SmartShortcutTile(
                icon: Icons.auto_awesome_rounded,
                label: 'Trợ lý AI',
                sub: 'Gemini tư vấn',
                color: AppTheme.primary,
                onTap: () {
                  AudioService().playTap();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HealthCoachScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmartShortcutTile(
                icon: Icons.self_improvement_rounded,
                label: 'Thở 4-7-8',
                sub: 'Giảm stress',
                color: AppTheme.blue,
                onTap: () {
                  AudioService().playTap();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BreathingScreen(),
                    ),
                  );
                },
              ),
            ),
            if (onQuickWeight != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: _SmartShortcutTile(
                  key: const ValueKey('home_quick_weight_tile'),
                  icon: Icons.monitor_weight_outlined,
                  label: 'Cân nhanh',
                  sub: 'Cập nhật BMI',
                  color: AppTheme.purple,
                  onTap: () {
                    AudioService().playTap();
                    onQuickWeight!();
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _FeaturedInteractiveToolCard extends StatelessWidget {
  const _FeaturedInteractiveToolCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.gradient,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final List<Color> gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient,
            ),
            boxShadow: [
              BoxShadow(
                color: gradient.first.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          badge,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmartShortcutTile extends StatelessWidget {
  const _SmartShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.sub,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String sub;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Material(
      color: AppTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : color.withValues(alpha: 0.16),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  sub,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 5. BỂ SÓNG SINH KHÍ & CHẠM NỔ BONG BÓNG XẢ STRESS (Hiệu ứng động trực tiếp)
// =============================================================================

class _FloatingBubble {
  _FloatingBubble({
    required this.xFrac,
    required this.yFrac,
    required this.radius,
    required this.speed,
    required this.wobbleSeed,
    required this.color,
  });

  double xFrac;
  double yFrac;
  double radius;
  double speed;
  double wobbleSeed;
  Color color;
}

class _PopBurst {
  _PopBurst({
    required this.origin,
    required this.color,
    required this.bornAt,
  });

  final Offset origin;
  final Color color;
  final double bornAt;
}

/// Thẻ bể sóng nước chuyển động thời gian thực kèm trò chơi chạm nổ bong bóng
/// xả stress với pháo hoa hạt sáng và bộ đếm Combo trực quan.
class EnergyBubbleTankCard extends StatefulWidget {
  const EnergyBubbleTankCard({
    super.key,
    required this.app,
    required this.user,
  });

  final AppData app;
  final User? user;

  @override
  State<EnergyBubbleTankCard> createState() => _EnergyBubbleTankCardState();
}

class _EnergyBubbleTankCardState extends State<EnergyBubbleTankCard>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = [
    Color(0xFF34D399),
    Color(0xFF38BDF8),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFFFBBF24),
  ];

  static const List<String> _popCheers = [
    'Tan biến căng thẳng! ✨',
    'Bừng sáng sinh lực! ⚡',
    'Tinh thần sảng khoái! 🫧',
    'Combo xả stress cực đã! 🔥',
    'Tâm trí nhẹ tênh! 🍃',
  ];

  late final AnimationController _waveController;
  final math.Random _rng = math.Random(42);
  final List<_FloatingBubble> _bubbles = [];
  final List<_PopBurst> _bursts = [];

  double _clock = 0;
  double _lastTickValue = 0;
  int _poppedCount = 0;
  int _combo = 0;
  String _statusLine = 'Chạm vào các bong bóng đang bay để xả stress nhé!';

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 9; i++) {
      _bubbles.add(_spawnBubble(randomY: true));
    }
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )
      ..addListener(_tickPhysics)
      ..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  _FloatingBubble _spawnBubble({bool randomY = false}) {
    return _FloatingBubble(
      xFrac: 0.1 + _rng.nextDouble() * 0.8,
      yFrac: randomY ? (0.15 + _rng.nextDouble() * 0.8) : (1.05 + _rng.nextDouble() * 0.2),
      radius: 13 + _rng.nextDouble() * 11,
      speed: 0.14 + _rng.nextDouble() * 0.16,
      wobbleSeed: _rng.nextDouble() * math.pi * 2,
      color: _palette[_rng.nextInt(_palette.length)],
    );
  }

  void _tickPhysics() {
    final v = _waveController.value;
    var dv = v - _lastTickValue;
    if (dv < 0) dv += 1.0;
    _lastTickValue = v;

    final dt = (dv * 4.0).clamp(0.0, 0.12);
    _clock += dt;

    for (var i = 0; i < _bubbles.length; i++) {
      final b = _bubbles[i];
      b.yFrac -= b.speed * dt;
      if (b.yFrac < -0.15) {
        _bubbles[i] = _spawnBubble();
      }
    }

    _bursts.removeWhere((burst) => (_clock - burst.bornAt) > 0.65);
  }

  void _handleCanvasTap(Offset localPos, Size canvasSize) {
    HapticFeedback.lightImpact();
    AudioService().playTap();

    int? hitIndex;
    var bestDist = double.infinity;

    for (var i = 0; i < _bubbles.length; i++) {
      final b = _bubbles[i];
      final bx = (b.xFrac + math.sin(_clock * 2.2 + b.wobbleSeed) * 0.03) *
          canvasSize.width;
      final by = b.yFrac * canvasSize.height;
      final d = (Offset(bx, by) - localPos).distance;
      if (d <= b.radius + 22 && d < bestDist) {
        bestDist = d;
        hitIndex = i;
      }
    }

    Color burstColor = _palette[_poppedCount % _palette.length];
    Offset burstCenter = localPos;

    if (hitIndex != null) {
      final hit = _bubbles[hitIndex];
      burstColor = hit.color;
      burstCenter = Offset(
        (hit.xFrac + math.sin(_clock * 2.2 + hit.wobbleSeed) * 0.03) *
            canvasSize.width,
        hit.yFrac * canvasSize.height,
      );
      _bubbles[hitIndex] = _spawnBubble();
    }

    setState(() {
      _poppedCount++;
      _combo++;
      _bursts.add(
        _PopBurst(origin: burstCenter, color: burstColor, bornAt: _clock),
      );
      _statusLine = _popCheers[_poppedCount % _popCheers.length];
    });
  }

  void _spawnWhirlwind() {
    HapticFeedback.mediumImpact();
    AudioService().playTap();
    setState(() {
      for (var i = 0; i < 6 && _bubbles.length < 18; i++) {
        _bubbles.add(_spawnBubble(randomY: true));
      }
      for (final b in _bubbles) {
        b.yFrac = 0.25 + _rng.nextDouble() * 0.7;
        b.speed = 0.22 + _rng.nextDouble() * 0.18;
      }
      _combo += 2;
      _statusLine = 'Cơn lốc bong bóng năng lượng đã kích hoạt! 🌊';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final waterGoal =
        NutritionRepository.waterGoalFor(widget.user?.weightKg ?? 55);
    final waterFill = waterGoal > 0
        ? (widget.app.nutrition.waterMl / waterGoal).clamp(0.28, 0.85)
        : 0.45;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderColorOf(context)),
        boxShadow: isDark ? null : AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.blue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bubble_chart_rounded,
                        size: 15,
                        color: AppTheme.blue,
                      ),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Bể Sóng Sinh Khí',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_combo > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppTheme.pink.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Combo x$_combo',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.pink,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _statusLine,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 148,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvasSize = Size(constraints.maxWidth, 148);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: GestureDetector(
                    key: const ValueKey('energy_bubble_tank_canvas'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        _handleCanvasTap(details.localPosition, canvasSize),
                    child: AnimatedBuilder(
                      animation: _waveController,
                      builder: (context, _) {
                        return CustomPaint(
                          size: canvasSize,
                          painter: _EnergyTankPainter(
                            clock: _clock,
                            waterFill: waterFill,
                            bubbles: _bubbles,
                            bursts: _bursts,
                            isDark: isDark,
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Đã nổ: $_poppedCount bong bóng',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              _MiniActionPill(
                icon: Icons.auto_awesome_motion_rounded,
                label: 'Cơn lốc bong bóng',
                color: AppTheme.purple,
                onTap: _spawnWhirlwind,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EnergyTankPainter extends CustomPainter {
  _EnergyTankPainter({
    required this.clock,
    required this.waterFill,
    required this.bubbles,
    required this.bursts,
    required this.isDark,
  });

  final double clock;
  final double waterFill;
  final List<_FloatingBubble> bubbles;
  final List<_PopBurst> bursts;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Nền bể kính chuyển sắc sâu
    final bgRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFF0E2235), Color(0xFF091826)]
            : const [Color(0xFFE0F4FF), Color(0xFFC7EBFF)],
      ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    // Hai lớp sóng nước chuyển động lệch pha mượt mà
    final baseLevel = size.height * (1.0 - waterFill);
    _drawWave(
      canvas: canvas,
      size: size,
      baseY: baseLevel + 5,
      amplitude: 6,
      phase: clock * 2.1,
      color: isDark
          ? const Color(0xFF0284C7).withValues(alpha: 0.36)
          : const Color(0xFF38BDF8).withValues(alpha: 0.34),
    );
    _drawWave(
      canvas: canvas,
      size: size,
      baseY: baseLevel,
      amplitude: 7.5,
      phase: -clock * 2.8 + 1.1,
      color: isDark
          ? const Color(0xFF10B981).withValues(alpha: 0.42)
          : const Color(0xFF2BB673).withValues(alpha: 0.32),
    );

    // Vẽ các bong bóng ánh sáng bay lên
    for (final b in bubbles) {
      final bx =
          (b.xFrac + math.sin(clock * 2.2 + b.wobbleSeed) * 0.03) * size.width;
      final by = b.yFrac * size.height;
      final center = Offset(bx, by);

      final fillPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            Colors.white.withValues(alpha: 0.85),
            b.color.withValues(alpha: 0.55),
            b.color.withValues(alpha: 0.25),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: b.radius));
      canvas.drawCircle(center, b.radius, fillPaint);

      final rimPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, b.radius, rimPaint);

      // Điểm phản quang nhỏ trên bong bóng
      canvas.drawCircle(
        center + Offset(-b.radius * 0.32, -b.radius * 0.32),
        b.radius * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }

    // Vẽ hiệu ứng pháo hoa hạt sáng & vòng gợn sóng tại vị trí vừa chạm nổ
    for (final burst in bursts) {
      final t = ((clock - burst.bornAt) / 0.65).clamp(0.0, 1.0);
      final alpha = (1.0 - t).clamp(0.0, 1.0);

      final ringPaint = Paint()
        ..color = burst.color.withValues(alpha: alpha * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * (1.0 - t * 0.5);
      canvas.drawCircle(burst.origin, 10 + t * 34, ringPaint);

      final sparkPaint = Paint()
        ..color = burst.color.withValues(alpha: alpha);
      for (var i = 0; i < 8; i++) {
        final angle = (i * math.pi * 2) / 8 + t * 0.5;
        final dist = 8 + Curves.easeOut.transform(t) * 32;
        final pos = burst.origin +
            Offset(math.cos(angle) * dist, math.sin(angle) * dist);
        canvas.drawCircle(pos, 3.4 * (1.0 - t * 0.7), sparkPaint);
      }
    }
  }

  void _drawWave({
    required Canvas canvas,
    required Size size,
    required double baseY,
    required double amplitude,
    required double phase,
    required Color color,
  }) {
    final path = Path()..moveTo(0, size.height);
    path.lineTo(0, baseY);
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final x = (size.width / steps) * i;
      final y =
          baseY + math.sin((i / steps) * math.pi * 2 + phase) * amplitude;
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _EnergyTankPainter oldDelegate) => true;
}
