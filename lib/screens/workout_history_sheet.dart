import 'package:flutter/material.dart';

import '../data/auth_scope.dart';
import '../data/workout_repository.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';

/// Mở màn hình Lịch sử Tập luyện đầy đủ (Lịch tháng có chấm ngày tập, bộ lọc,
/// sửa/xóa hoàn tác và ghi nhanh buổi tập).
Future<void> openWorkoutHistoryScreen(
  BuildContext context,
  WorkoutRepository workout,
) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => WorkoutHistoryScreen(workout: workout)),
  );
}

/// Mở bảng Ghi nhanh buổi tập (ngoài trời / thể thao / tự tập hoặc sửa bản ghi).
Future<WorkoutLog?> showQuickLogWorkoutSheet(
  BuildContext context,
  WorkoutRepository workout, {
  WorkoutLog? existingLog,
}) {
  return showModalBottomSheet<WorkoutLog>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickLogWorkoutSheet(
      workout: workout,
      existingLog: existingLog,
    ),
  );
}

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  late DateTime _focusedMonth;
  DateTime? _selectedDate;
  String _selectedCategory = 'Tất cả';

  static const _categories = [
    'Tất cả',
    'Bụng',
    'Cánh tay',
    'Cẳng tay',
    'Ngực',
    'Chân',
    'Mông',
    'Vai & Lưng',
    'Tim mạch',
    'Đốt mỡ',
    'Thư giãn',
    'Tùy chỉnh',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateTime(DateTime d) {
    final now = DateTime.now();
    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (_sameDay(d, now)) return 'Hôm nay · $time';
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (_sameDay(d, yesterday)) return 'Hôm qua · $time';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} · $time';
  }

  Future<void> _deleteWithUndo(WorkoutLog log) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final removed = await widget.workout.deleteLog(user.id, log.id);
    if (removed == null || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text('Đã xóa "${removed.workoutName}"'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            textColor: Colors.amberAccent,
            onPressed: () {
              widget.workout.restoreLog(removed);
            },
          ),
        ),
      );
  }

  Future<void> _repeatLog(WorkoutLog log) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    await widget.workout.addManualLog(
      userId: user.id,
      workoutName: log.workoutName,
      category: log.category,
      minutes: log.minutes,
      intensity: log.intensity,
      customCalories: log.caloriesBurned,
      feedback: log.feedback,
      note: log.note,
    );
    await AudioService().playSuccess();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(
            'Đã ghi nhận tập lại "${log.workoutName}" (${log.minutes} phút · ${log.caloriesBurned} kcal)',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceOf(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Nhật ký & Lịch tập luyện',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryOf(context),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Ghi nhanh buổi tập',
            icon: const Icon(Icons.add_circle_rounded, color: AppTheme.primary),
            onPressed: () => showQuickLogWorkoutSheet(context, widget.workout),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        onPressed: () => showQuickLogWorkoutSheet(context, widget.workout),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Ghi buổi tập',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListenableBuilder(
        listenable: widget.workout,
        builder: (context, _) {
          final allLogs = widget.workout.allLogs;
          final activeDayKeys = <DateTime, int>{};
          for (final l in allLogs) {
            final d = DateTime(
              l.completedAt.year,
              l.completedAt.month,
              l.completedAt.day,
            );
            activeDayKeys[d] = (activeDayKeys[d] ?? 0) + 1;
          }

          final filtered = allLogs.where((l) {
            if (_selectedDate != null &&
                !_sameDay(l.completedAt, _selectedDate!)) {
              return false;
            }
            if (_selectedCategory != 'Tất cả' &&
                l.category.toLowerCase() != _selectedCategory.toLowerCase()) {
              return false;
            }
            return true;
          }).toList();

          final totalMins = filtered.fold<int>(0, (s, l) => s + l.minutes);
          final totalKcal =
              filtered.fold<int>(0, (s, l) => s + l.caloriesBurned);
          final isLandscape = AdaptiveLayout.isLandscape(context);

          Widget summaryAndLogs() {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceOf(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        _selectedDate == null
                            ? 'Đang xem: ${filtered.length} buổi tập'
                            : 'Ngày ${_selectedDate!.day}/${_selectedDate!.month}: ${filtered.length} buổi',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryOf(context),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$totalMins phút · $totalKcal kcal',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                          if (_selectedDate != null) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => setState(() => _selectedDate = null),
                              child: const Text(
                                'Bỏ lọc ngày',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.blue,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceOf(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.fitness_center_rounded,
                          size: 46,
                          color: AppTheme.textSecondaryOf(context).withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Chưa có buổi tập nào khớp bộ lọc',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Bấm "Ghi buổi tập" để lưu hoạt động chạy bộ, cầu lông, gym hoặc bắt đầu một lộ trình.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final log in filtered) _buildLogCard(log),
              ],
            );
          }

          if (isLandscape) {
            return AdaptiveTwoPane(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
              leftFlex: 5,
              rightFlex: 6,
              gap: 18,
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMonthCalendar(activeDayKeys, compact: true),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final cat in _categories)
                        ChoiceChip(
                          label: Text(cat),
                          selected: cat == _selectedCategory,
                          selectedColor: AppTheme.primary,
                          backgroundColor: AppTheme.surfaceOf(context),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cat == _selectedCategory
                                ? Colors.white
                                : AppTheme.textSecondaryOf(context),
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                    ],
                  ),
                ],
              ),
              right: summaryAndLogs(),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
            children: [
              // 1. Lịch tháng điểm danh
              _buildMonthCalendar(activeDayKeys),
              const SizedBox(height: 14),

              // 2. Bộ lọc nhóm cơ
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final cat = _categories[idx];
                    final sel = cat == _selectedCategory;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: sel,
                      selectedColor: AppTheme.primary,
                      backgroundColor: AppTheme.surfaceOf(context),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : AppTheme.textSecondaryOf(context),
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // 3 & 4. Tóm tắt và danh sách bản ghi
              summaryAndLogs(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLogCard(WorkoutLog log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow(opacity: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.bolt_rounded, color: AppTheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log.workoutName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_formatDateTime(log.completedAt)} · ${log.category}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: Colors.white,
                onSelected: (action) {
                  if (action == 'edit') {
                    showQuickLogWorkoutSheet(
                      context,
                      widget.workout,
                      existingLog: log,
                    );
                  } else if (action == 'repeat') {
                    _repeatLog(log);
                  } else if (action == 'delete') {
                    _deleteWithUndo(log);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'repeat',
                    child: Row(
                      children: [
                        Icon(Icons.replay_rounded, size: 19),
                        SizedBox(width: 10),
                        Text('Tập lại buổi này'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 19),
                        SizedBox(width: 10),
                        Text('Chỉnh sửa'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: Colors.redAccent,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Xóa bản ghi',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _metaChip(
                Icons.schedule_rounded,
                '${log.minutes} phút',
                AppTheme.primary,
              ),
              _metaChip(
                Icons.local_fire_department_rounded,
                '${log.caloriesBurned} kcal',
                AppTheme.orange,
              ),
              _metaChip(
                Icons.speed_rounded,
                'Cường độ ${log.intensity.label}',
                AppTheme.blue,
              ),
              if (log.feedback != WorkoutFeedback.none)
                _metaChip(
                  Icons.sentiment_satisfied_alt_rounded,
                  '${log.feedback.emoji} ${log.feedback.label}',
                  AppTheme.textSecondaryOf(context),
                ),
            ],
          ),
          if (log.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '📝 ${log.note}',
              style: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthCalendar(
    Map<DateTime, int> activeDayKeys, {
    bool compact = false,
  }) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - 1; // T2 = 0 .. CN = 6
    final now = DateTime.now();

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: compact ? VisualDensity.compact : null,
                onPressed: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month - 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                'Tháng ${_focusedMonth.month} / ${_focusedMonth.year}',
                style: TextStyle(
                  fontSize: compact ? 15 : 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              IconButton(
                visualDensity: compact ? VisualDensity.compact : null,
                onPressed: () {
                  setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month + 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text('T2', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('T3', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('T4', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('T5', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('T6', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('T7', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
              Text('CN', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryOf(context))),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingEmpty + daysInMonth,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: compact ? 4 : 6,
              crossAxisSpacing: 4,
              childAspectRatio: compact ? 1.32 : 1.05,
            ),
            itemBuilder: (context, index) {
              if (index < leadingEmpty) return const SizedBox.shrink();
              final dayNum = index - leadingEmpty + 1;
              final date = DateTime(
                _focusedMonth.year,
                _focusedMonth.month,
                dayNum,
              );
              final sessions = activeDayKeys[date] ?? 0;
              final isSelected =
                  _selectedDate != null && _sameDay(date, _selectedDate!);
              final isToday = _sameDay(date, now);

              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _selectedDate = null;
                    } else {
                      _selectedDate = date;
                    }
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primary
                        : (sessions > 0
                            ? AppTheme.primary.withValues(alpha: 0.14)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(10),
                    border: isToday && !isSelected
                        ? Border.all(color: AppTheme.primary, width: 1.5)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: (sessions > 0 || isToday || isSelected)
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: isSelected
                              ? Colors.white
                              : (sessions > 0
                                  ? AppTheme.primary
                                  : AppTheme.textPrimaryOf(context)),
                        ),
                      ),
                      if (sessions > 0)
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color:
                                isSelected ? Colors.white : AppTheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BẢNG GHI NHANH / CHỈNH SỬA BUỔI TẬP (TÍNH MET KCAL TỰ ĐỘNG)
// ═══════════════════════════════════════════════════════════════════════════════

class _QuickLogWorkoutSheet extends StatefulWidget {
  const _QuickLogWorkoutSheet({
    required this.workout,
    this.existingLog,
  });

  final WorkoutRepository workout;
  final WorkoutLog? existingLog;

  @override
  State<_QuickLogWorkoutSheet> createState() => _QuickLogWorkoutSheetState();
}

class _QuickLogWorkoutSheetState extends State<_QuickLogWorkoutSheet> {
  static const _quickPresets = [
    (name: 'Chạy bộ ngoài trời', category: 'Tim mạch', intensity: WorkoutIntensity.intense, mins: 30),
    (name: 'Đi bộ nhanh', category: 'Tim mạch', intensity: WorkoutIntensity.moderate, mins: 25),
    (name: 'Đạp xe thể dục', category: 'Tim mạch', intensity: WorkoutIntensity.moderate, mins: 30),
    (name: 'Cầu lông', category: 'Đốt mỡ', intensity: WorkoutIntensity.moderate, mins: 45),
    (name: 'Bơi lội', category: 'Tim mạch', intensity: WorkoutIntensity.intense, mins: 30),
    (name: 'Tập Gym / Tạ', category: 'Tăng cơ', intensity: WorkoutIntensity.intense, mins: 45),
    (name: 'Yoga & Giãn cơ', category: 'Thư giãn', intensity: WorkoutIntensity.light, mins: 20),
  ];

  static const _categories = [
    'Tim mạch',
    'Đốt mỡ',
    'Tăng cơ',
    'Thư giãn',
    'Bụng',
    'Ngực',
    'Chân',
    'Mông',
    'Cánh tay',
    'Vai & Lưng',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _customKcalCtrl;
  late final TextEditingController _noteCtrl;

  late String _category;
  late WorkoutIntensity _intensity;
  late int _minutes;
  late DateTime _completedAt;
  late WorkoutFeedback _feedback;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existingLog;
    _nameCtrl = TextEditingController(text: ex?.workoutName ?? 'Chạy bộ ngoài trời');
    _customKcalCtrl = TextEditingController(
      text: ex != null ? '${ex.caloriesBurned}' : '',
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
    _category = ex != null && _categories.contains(ex.category)
        ? ex.category
        : _categories.first;
    _intensity = ex?.intensity ?? WorkoutIntensity.moderate;
    _minutes = ex?.minutes.clamp(5, 180) ?? 30;
    _completedAt = ex?.completedAt ?? DateTime.now();
    _feedback = ex?.feedback == WorkoutFeedback.none || ex == null
        ? WorkoutFeedback.justRight
        : ex.feedback;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _customKcalCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int _estimatedKcal(double? userWeightKg) {
    final w = (userWeightKg != null && userWeightKg > 0) ? userWeightKg : 60.0;
    return WorkoutCalculator.estimateCalories(
      met: _intensity.met,
      weightKg: w,
      durationSeconds: _minutes * 60,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _completedAt.isAfter(now) ? now : _completedAt,
      firstDate: DateTime(2024),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_completedAt),
    );
    setState(() {
      _completedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _completedAt.hour,
        time?.minute ?? _completedAt.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên hoạt động tập luyện.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final manualKcal = int.tryParse(_customKcalCtrl.text.trim());
      final kcal = (manualKcal != null && manualKcal > 0)
          ? manualKcal
          : _estimatedKcal(user.weightKg);

      WorkoutLog saved;
      if (widget.existingLog != null) {
        saved = widget.existingLog!.copyWith(
          workoutName: name,
          category: _category,
          intensity: _intensity,
          minutes: _minutes,
          durationSeconds: _minutes * 60,
          caloriesBurned: kcal,
          completedAt: _completedAt,
          feedback: _feedback,
          note: _noteCtrl.text.trim(),
        );
        await widget.workout.updateLog(saved);
      } else {
        saved = await widget.workout.addManualLog(
          userId: user.id,
          workoutName: name,
          category: _category,
          minutes: _minutes,
          intensity: _intensity,
          userWeightKg: user.weightKg,
          customCalories: kcal,
          completedAt: _completedAt,
          feedback: _feedback,
          note: _noteCtrl.text.trim(),
        );
      }

      await AudioService().playSuccess();
      if (!mounted) return;
      Navigator.pop(context, saved);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            content: Text(
              widget.existingLog != null
                  ? 'Đã cập nhật "${saved.workoutName}".'
                  : 'Đã lưu "${saved.workoutName}" · ${saved.minutes} phút · ${saved.caloriesBurned} kcal!',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final autoKcal = _estimatedKcal(user?.weightKg);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existingLog != null;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isEditing ? 'Chỉnh sửa buổi tập' : 'Ghi nhanh buổi tập',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 12),

            if (!isEditing) ...[
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickPresets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final p = _quickPresets[idx];
                    final selected = _nameCtrl.text == p.name;
                    return ActionChip(
                      label: Text(p.name),
                      backgroundColor: selected
                          ? AppTheme.primary.withValues(alpha: 0.15)
                          : AppTheme.backgroundOf(context),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? AppTheme.primary : AppTheme.textPrimaryOf(context),
                      ),
                      onPressed: () {
                        setState(() {
                          _nameCtrl.text = p.name;
                          _category = p.category;
                          _intensity = p.intensity;
                          _minutes = p.mins;
                          _customKcalCtrl.clear();
                        });
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
            ],

            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Tên bài tập / môn thể thao',
                filled: true,
                fillColor: AppTheme.backgroundOf(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Nhóm / Danh mục',
                      filled: true,
                      fillColor: AppTheme.backgroundOf(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: [
                      for (final c in _categories)
                        DropdownMenuItem(
                          value: c,
                          child: Text(
                            c,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<WorkoutIntensity>(
                    initialValue: _intensity,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Cường độ',
                      filled: true,
                      fillColor: AppTheme.backgroundOf(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: [
                      for (final i in WorkoutIntensity.values)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            i.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _intensity = v;
                          if (!isEditing) _customKcalCtrl.clear();
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: Text(
                    'Thời lượng: $_minutes phút',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Ước tính: ~$autoKcal kcal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            Slider(
              value: _minutes.toDouble(),
              min: 5,
              max: 180,
              divisions: 35,
              activeColor: AppTheme.primary,
              label: '$_minutes phút',
              onChanged: (v) {
                setState(() {
                  _minutes = v.round();
                  if (!isEditing) _customKcalCtrl.clear();
                });
              },
            ),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customKcalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Calo đốt (để trống = $autoKcal)',
                      filled: true,
                      fillColor: AppTheme.backgroundOf(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundOf(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          size: 18,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_completedAt.day.toString().padLeft(2, '0')}/${_completedAt.month.toString().padLeft(2, '0')} ${_completedAt.hour.toString().padLeft(2, '0')}:${_completedAt.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
                filled: true,
                fillColor: AppTheme.backgroundOf(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  isEditing ? 'Lưu thay đổi' : 'Lưu vào nhật ký tập luyện',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
