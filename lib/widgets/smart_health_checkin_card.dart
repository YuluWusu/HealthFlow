import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../models/health_metric.dart';
import '../services/audio_service.dart';
import '../services/smart_health_cadence_service.dart';
import '../theme/app_theme.dart';

/// Thẻ nhắc thông minh cho giấc ngủ hằng ngày (xác nhận 1 chạm) và các chỉ số
/// đo định kỳ (cân nặng 7 ngày, nhịp tim 3 ngày, huyết áp 14 ngày / 3 ngày,
/// đường huyết 30 ngày / 7 ngày) kèm khung giờ đo chuẩn.
class SmartHealthCheckinCard extends StatefulWidget {
  const SmartHealthCheckinCard({
    super.key,
    this.compact = false,
    this.onLogMetric,
    this.lightSurfaceOnly = false,
  });

  final bool compact;
  final ValueChanged<HealthMetricType>? onLogMetric;

  /// Đặt `true` khi thẻ nằm trên màn nền tối cố định có các thẻ trắng.
  final bool lightSurfaceOnly;

  @override
  State<SmartHealthCheckinCard> createState() => _SmartHealthCheckinCardState();
}

class _SmartHealthCheckinCardState extends State<SmartHealthCheckinCard> {
  double? _adjustedHours;
  bool _savingSleep = false;

  Future<void> _confirmSleep(SleepEstimate estimate) async {
    if (_savingSleep) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final health = AppScope.of(context).health;
    final hours = _adjustedHours ?? estimate.hours;

    setState(() => _savingSleep = true);
    HapticFeedback.lightImpact();
    AudioService().playCheckIn();

    try {
      await health.addMetric(
        HealthMetric(
          id: 'sleep_${estimate.dayKey}_${user.id}',
          userId: user.id,
          type: HealthMetricType.sleep,
          value: hours,
          recordedAt: DateTime.now(),
          note: estimate.fromLifecycle
              ? 'Ước lượng tự động theo giờ nghỉ màn hình'
              : 'Xác nhận nhanh theo lịch ngủ (${estimate.rangeText})',
        ),
      );
      await SmartHealthCadenceService.instance.markSleepConfirmedToday();
      if (!mounted) return;
      setState(() {
        _adjustedHours = null;
        _savingSleep = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Đã lưu giấc ngủ ${hours.toStringAsFixed(1)} giờ hôm nay.',
            ),
          ),
        );
    } catch (_) {
      if (mounted) setState(() => _savingSleep = false);
    }
  }

  Future<void> _editSleepSchedule() async {
    final service = SmartHealthCadenceService.instance;
    final bed = await showTimePicker(
      context: context,
      helpText: 'Giờ đi ngủ quen thuộc',
      initialTime: TimeOfDay(hour: service.bedHour, minute: service.bedMinute),
    );
    if (bed == null || !mounted) return;
    final wake = await showTimePicker(
      context: context,
      helpText: 'Giờ thức dậy quen thuộc',
      initialTime: TimeOfDay(hour: service.wakeHour, minute: service.wakeMinute),
    );
    if (wake == null || !mounted) return;
    await service.setSleepSchedule(
      bedHour: bed.hour,
      bedMinute: bed.minute,
      wakeHour: wake.hour,
      wakeMinute: wake.minute,
    );
    setState(() => _adjustedHours = null);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final service = SmartHealthCadenceService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([app.health, service]),
      builder: (context, _) {
        final sleepEstimate = service.pendingSleepCheckin(app.health.metrics);
        final dueItems = service
            .evaluateCadence(app.health.metrics)
            .where((item) => item.isDue)
            .toList(growable: false);

        if (sleepEstimate == null && dueItems.isEmpty && widget.compact) {
          return const SizedBox.shrink();
        }

        final useLight = widget.lightSurfaceOnly;
        final bg = useLight ? Colors.white : AppTheme.surfaceOf(context);
        final elevated = useLight
            ? AppTheme.background
            : AppTheme.elevatedSurfaceOf(context);
        final textPrimary = useLight
            ? AppTheme.textPrimary
            : AppTheme.textPrimaryOf(context);
        final textSecondary = useLight
            ? AppTheme.textSecondary
            : AppTheme.textSecondaryOf(context);
        final border = useLight
            ? Colors.black.withValues(alpha: 0.06)
            : AppTheme.borderColorOf(context);

        final shownDue = widget.compact
            ? dueItems.take(1).toList(growable: false)
            : dueItems;

        return Container(
          padding: EdgeInsets.all(widget.compact ? 14 : 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
            boxShadow: AppTheme.softShadow(opacity: 0.04, blur: 12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.compact ? 'Nhắc nhanh hôm nay' : 'Lịch đo thông minh',
                      style: TextStyle(
                        fontSize: widget.compact ? 13.5 : 15,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (!widget.compact) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Chỉnh giờ ngủ mặc định',
                      onPressed: _editSleepSchedule,
                      icon: Icon(
                        Icons.bedtime_outlined,
                        size: 19,
                        color: textSecondary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: service.remindersEnabled
                          ? 'Tắt nhắc đo hằng ngày'
                          : 'Bật nhắc đo hằng ngày',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        service.setRemindersEnabled(!service.remindersEnabled);
                      },
                      icon: Icon(
                        service.remindersEnabled
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_outlined,
                        size: 19,
                        color: service.remindersEnabled
                            ? AppTheme.primary
                            : textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
              if (sleepEstimate != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: elevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.nightlight_round,
                            size: 17,
                            color: AppTheme.purple,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              sleepEstimate.fromLifecycle
                                  ? 'Đêm qua bạn ngủ khoảng ${(_adjustedHours ?? sleepEstimate.hours).toStringAsFixed(1)} giờ?'
                                  : 'Xác nhận giấc ngủ (${sleepEstimate.rangeText})',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _MiniStepButton(
                            icon: Icons.remove_rounded,
                            onTap: () {
                              final cur = _adjustedHours ?? sleepEstimate.hours;
                              setState(() {
                                _adjustedHours = (cur - 0.5).clamp(2.0, 14.0);
                              });
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '${(_adjustedHours ?? sleepEstimate.hours).toStringAsFixed(1)} giờ',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.purple,
                              ),
                            ),
                          ),
                          _MiniStepButton(
                            icon: Icons.add_rounded,
                            onTap: () {
                              final cur = _adjustedHours ?? sleepEstimate.hours;
                              setState(() {
                                _adjustedHours = (cur + 0.5).clamp(2.0, 14.0);
                              });
                            },
                          ),
                          const Spacer(),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: FilledButton(
                                key: const ValueKey('confirm_sleep_btn'),
                                onPressed: _savingSleep
                                    ? null
                                    : () => _confirmSleep(sleepEstimate),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  _savingSleep ? 'Đang lưu' : 'Xác nhận',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (shownDue.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (var i = 0; i < shownDue.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _DueCadenceRow(
                    item: shownDue[i],
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: widget.onLogMetric == null
                        ? null
                        : () => widget.onLogMetric!(shownDue[i].type),
                  ),
                ],
              ] else if (!widget.compact && sleepEstimate == null) ...[
                const SizedBox(height: 8),
                Text(
                  'Các chỉ số chính đều còn trong chu kỳ theo dõi. Bạn chưa cần đo thêm hôm nay.',
                  style: TextStyle(fontSize: 12.5, color: textSecondary),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  const _MiniStepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppTheme.purple.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: AppTheme.purple),
      ),
    );
  }
}

class _DueCadenceRow extends StatelessWidget {
  const _DueCadenceRow({
    required this.item,
    required this.textPrimary,
    required this.textSecondary,
    this.onTap,
  });

  final CadenceItem item;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = item.isElevated ? AppTheme.orange : AppTheme.blue;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.type.label} · ${item.statusLabel}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    'Gợi ý: ${item.bestTimeTip} (mỗi ${item.intervalDays} ngày)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Ghi',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
