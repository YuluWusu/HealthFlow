import 'package:flutter/material.dart';

import '../data/app_settings_store.dart';
import '../design_system/design_system.dart';
import '../theme/app_theme.dart';
import 'audio_service.dart';
import 'notification_service.dart';

/// Cấu hình nhắc nhở tập luyện hằng ngày của người dùng.
class WorkoutReminderConfig {
  final bool enabled;
  final int hour;
  final int minute;
  final String customNote;

  const WorkoutReminderConfig({
    this.enabled = false,
    this.hour = 17,
    this.minute = 30,
    this.customNote = 'Dành 20 phút vận động để đốt mỡ và nạp lại năng lượng nhé!',
  });

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  WorkoutReminderConfig copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    String? customNote,
  }) {
    return WorkoutReminderConfig(
      enabled: enabled ?? this.enabled,
      hour: (hour ?? this.hour).clamp(0, 23),
      minute: (minute ?? this.minute).clamp(0, 59),
      customNote: customNote ?? this.customNote,
    );
  }

  String encode() => '${enabled ? 1 : 0}|$hour|$minute|$customNote';

  static WorkoutReminderConfig decode(String? raw) {
    if (raw == null || raw.isEmpty) return const WorkoutReminderConfig();
    final parts = raw.split('|');
    if (parts.length < 3) return const WorkoutReminderConfig();
    final h = int.tryParse(parts[1]) ?? 17;
    final m = int.tryParse(parts[2]) ?? 30;
    final note = parts.length >= 4 && parts.sublist(3).join('|').trim().isNotEmpty
        ? parts.sublist(3).join('|').trim()
        : 'Dành 20 phút vận động để đốt mỡ và nạp lại năng lượng nhé!';
    return WorkoutReminderConfig(
      enabled: parts[0] == '1',
      hour: h.clamp(0, 23),
      minute: m.clamp(0, 59),
      customNote: note,
    );
  }
}

/// Quản lý lịch nhắc nhở tập luyện hằng ngày (lưu vào SQLite `app_settings`
/// và đặt lịch qua `NotificationService`).
class WorkoutReminderService extends ChangeNotifier {
  WorkoutReminderService._();

  static final WorkoutReminderService instance = WorkoutReminderService._();

  factory WorkoutReminderService() => instance;

  static const int notificationId = 2001;
  static const int testNotificationId = 2002;
  static const String settingKey = 'workout_reminder_v1';

  WorkoutReminderConfig _config = const WorkoutReminderConfig();

  WorkoutReminderConfig get config => _config;

  Future<WorkoutReminderConfig> load() async {
    final raw = await AppSettingsStore.instance.getString(settingKey);
    _config = WorkoutReminderConfig.decode(raw);
    notifyListeners();
    return _config;
  }

  Future<bool> ensurePermission() async {
    final service = NotificationService();
    await service.init();
    return service.requestPermission();
  }

  Future<void> save(WorkoutReminderConfig next) async {
    _config = next;
    await AppSettingsStore.instance.setString(settingKey, next.encode());
    notifyListeners();
    try {
      await _apply(next);
    } catch (e) {
      debugPrint('Không thể đặt lịch thông báo tập luyện: $e');
    }
  }

  Future<void> reschedule() async {
    final loaded = await load();
    if (!loaded.enabled) return;
    try {
      await _apply(loaded);
    } catch (e) {
      debugPrint('Không thể khôi phục lịch thông báo tập luyện: $e');
    }
  }

  Future<void> sendTestNotification() async {
    final service = NotificationService();
    await service.init();
    await service.showNotification(
      id: testNotificationId,
      title: 'Đến giờ tập luyện cùng HealthFlow! 💪',
      body: _config.customNote,
    );
  }

  Future<void> _apply(WorkoutReminderConfig cfg) async {
    final service = NotificationService();
    if (!cfg.enabled) {
      await service.cancel(notificationId);
      return;
    }
    await service.scheduleDaily(
      id: notificationId,
      title: 'Đến giờ tập luyện rồi! 🔥',
      body: cfg.customNote,
      hour: cfg.hour,
      minute: cfg.minute,
    );
  }
}

/// Mở bảng cài đặt giờ nhắc tập luyện hằng ngày.
Future<void> showWorkoutReminderSheet(BuildContext context) async {
  await WorkoutReminderService.instance.load();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _WorkoutReminderSheet(),
  );
}

class _WorkoutReminderSheet extends StatefulWidget {
  const _WorkoutReminderSheet();

  @override
  State<_WorkoutReminderSheet> createState() => _WorkoutReminderSheetState();
}

class _WorkoutReminderSheetState extends State<_WorkoutReminderSheet> {
  late bool _enabled;
  late int _hour;
  late int _minute;
  late final TextEditingController _noteController;
  bool _saving = false;

  static const _presets = [
    (label: 'Sáng 06:30', hour: 6, minute: 30),
    (label: 'Chiều 17:30', hour: 17, minute: 30),
    (label: 'Tối 19:30', hour: 19, minute: 30),
  ];

  @override
  void initState() {
    super.initState();
    final cfg = WorkoutReminderService.instance.config;
    _enabled = cfg.enabled;
    _hour = cfg.hour;
    _minute = cfg.minute;
    _noteController = TextEditingController(text: cfg.customNote);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
        _enabled = true;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (_enabled) {
        await WorkoutReminderService.instance.ensurePermission();
      }
      final next = WorkoutReminderConfig(
        enabled: _enabled,
        hour: _hour,
        minute: _minute,
        customNote: _noteController.text.trim().isEmpty
            ? 'Dành 20 phút vận động để đốt mỡ và nạp lại năng lượng nhé!'
            : _noteController.text.trim(),
      );
      await WorkoutReminderService.instance.save(next);
      await AudioService().playDing();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            content: Text(
              next.enabled
                  ? 'Đã bật nhắc tập luyện lúc ${next.timeLabel} hằng ngày.'
                  : 'Đã tắt lời nhắc tập luyện hằng ngày.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isDark = HFColors.isDark(context);
    final surface = HFColors.surfaceOf(context);
    final elevated = HFColors.elevatedSurfaceOf(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    final border = HFColors.borderOf(context);
    final timeStr =
        '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: HFColors.primary.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.notifications_active_rounded,
                    color: HFColors.primaryOf(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nhắc nhở tập luyện',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Giữ thói quen vận động đều đặn mỗi ngày',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _enabled,
                  activeThumbColor: HFColors.primaryOf(context),
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
            const SizedBox(height: 20),
            InkWell(
              onTap: _pickTime,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: elevated,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _enabled
                        ? HFColors.primaryOf(context).withValues(alpha: 0.45)
                        : border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.access_time_filled_rounded,
                      color: HFColors.primaryOf(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Khung giờ nhắc hằng ngày',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: HFColors.primaryOf(context),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _presets)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: _hour == p.hour && _minute == p.minute,
                    selectedColor: HFColors.primary
                        .withValues(alpha: isDark ? 0.30 : 0.16),
                    backgroundColor: elevated,
                    side: BorderSide(
                      color: (_hour == p.hour && _minute == p.minute)
                          ? HFColors.primaryOf(context)
                          : border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: (_hour == p.hour && _minute == p.minute)
                          ? HFColors.primaryOf(context)
                          : textSecondary,
                    ),
                    onSelected: (_) => setState(() {
                      _hour = p.hour;
                      _minute = p.minute;
                      _enabled = true;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Lời nhắn tạo động lực',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              maxLines: 2,
              style: TextStyle(color: textPrimary),
              decoration: InputDecoration(
                hintText: 'Nhập lời nhắc của riêng bạn...',
                hintStyle: TextStyle(color: textSecondary),
                filled: true,
                fillColor: elevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: HFColors.primaryOf(context),
                    width: 1.4,
                  ),
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await WorkoutReminderService.instance.ensurePermission();
                    await WorkoutReminderService.instance.sendTestNotification();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text('Đã gửi thông báo thử nghiệm!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                  },
                  icon: const Icon(Icons.notifications_none_rounded, size: 18),
                  label: const Text('Thử thông báo'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: BorderSide(
                      color: AppTheme.primary.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Lưu lịch nhắc',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
