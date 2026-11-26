import 'package:flutter/material.dart';

import '../data/auth_scope.dart';
import '../data/workout_repository.dart';
import '../services/workout_report_service.dart';
import '../theme/app_theme.dart';

/// Mở hộp chọn kỳ hạn và xuất báo cáo tập luyện ra tệp PDF hoặc CSV (Excel).
Future<void> showWorkoutReportSheet(
  BuildContext context,
  WorkoutRepository workout,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => WorkoutReportSheet(workout: workout),
  );
}

enum _ExportRange {
  last7('7 ngày gần nhất'),
  thisWeek('Tuần này'),
  last30('30 ngày gần nhất'),
  thisMonth('Tháng này');

  const _ExportRange(this.label);
  final String label;

  (DateTime, DateTime) span(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (this) {
      case _ExportRange.last7:
        return (today.subtract(const Duration(days: 6)), today);
      case _ExportRange.thisWeek:
        return (today.subtract(Duration(days: today.weekday - 1)), today);
      case _ExportRange.last30:
        return (today.subtract(const Duration(days: 29)), today);
      case _ExportRange.thisMonth:
        return (DateTime(today.year, today.month, 1), today);
    }
  }
}

class WorkoutReportSheet extends StatefulWidget {
  const WorkoutReportSheet({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  State<WorkoutReportSheet> createState() => _WorkoutReportSheetState();
}

class _WorkoutReportSheetState extends State<WorkoutReportSheet> {
  _ExportRange _range = _ExportRange.last7;
  bool _busy = false;
  String? _busyType;

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(text),
        ),
      );
  }

  Future<void> _export({required bool pdf}) async {
    if (_busy) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;

    setState(() {
      _busy = true;
      _busyType = pdf ? 'PDF' : 'CSV';
    });

    try {
      final (from, to) = _range.span(DateTime.now());
      final logs = await widget.workout.logsInRange(user.id, from, to);
      if (logs.isEmpty) {
        if (mounted) {
          _toast('Chưa có buổi tập nào trong khoảng ${_fmtDate(from)} – ${_fmtDate(to)}.');
        }
        return;
      }

      final streak = widget.workout.streakInfo;
      final service = WorkoutReportService.instance;
      final file = pdf
          ? await service.writePdf(
              logs: logs,
              from: from,
              to: to,
              userName: user.effectiveDisplayName,
              weeklyDaysGoal: widget.workout.goalSettings.weeklyDaysGoal,
              currentStreak: streak.currentStreak,
              bestStreak: streak.bestStreak,
            )
          : await service.writeCsv(
              logs: logs,
              from: from,
              to: to,
              weeklyDaysGoal: widget.workout.goalSettings.weeklyDaysGoal,
            );

      await service.shareFile(file);
    } catch (_) {
      if (mounted) _toast('Không thể xuất báo cáo lúc này. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyType = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _range.span(DateTime.now());
    final preview = widget.workout.summarizePeriod(from: from, to: to);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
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
              const SizedBox(height: 16),
              const Text(
                'Xuất báo cáo tập luyện',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Khoảng thời gian: ${_fmtDate(from)} – ${_fmtDate(to)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in _ExportRange.values)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: _range == r,
                      selectedColor: AppTheme.primary.withValues(alpha: 0.16),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _range == r
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      onSelected: (_) => setState(() => _range = r),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _miniKpi('Buổi tập', '${preview.totalSessions}'),
                    _miniKpi('Tổng phút', '${preview.totalMinutes}p'),
                    _miniKpi('Kcal đốt', '${preview.totalCalories}'),
                    _miniKpi('Ngày tập', '${preview.activeDays}'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _export(pdf: false),
                      icon: _busy && _busyType == 'CSV'
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.table_chart_outlined, size: 19),
                      label: const Text('Xuất CSV'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: const BorderSide(color: AppTheme.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : () => _export(pdf: true),
                      icon: _busy && _busyType == 'PDF'
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 19),
                      label: const Text(
                        'Xuất PDF A4',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniKpi(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
