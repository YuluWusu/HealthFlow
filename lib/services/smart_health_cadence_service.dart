import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/health_metric.dart';
import '../utils/health_assessor.dart';
import 'notification_service.dart';

/// Quy tắc tần suất đo thích ứng cho từng loại chỉ số sức khỏe.
@immutable
class CadenceItem {
  const CadenceItem({
    required this.type,
    required this.intervalDays,
    required this.daysSinceLast,
    required this.bestTimeTip,
    required this.isElevated,
  });

  final HealthMetricType type;
  final int intervalDays;

  /// `null` nếu chưa từng có bản ghi nào.
  final int? daysSinceLast;
  final String bestTimeTip;
  final bool isElevated;

  bool get isDue => daysSinceLast == null || daysSinceLast! >= intervalDays;
  bool get isNeverMeasured => daysSinceLast == null;

  String get statusLabel {
    if (daysSinceLast == null) return 'Chưa có số liệu';
    if (daysSinceLast == 0) return 'Đã đo hôm nay';
    return '$daysSinceLast ngày trước';
  }
}

/// Ước lượng giấc ngủ buổi sáng dựa trên khoảng nghỉ màn hình ban đêm
/// (hoàn toàn trên máy, không cần nhập tay từng đêm).
@immutable
class SleepEstimate {
  const SleepEstimate({
    required this.dayKey,
    required this.hours,
    required this.bedHour,
    required this.bedMinute,
    required this.wakeHour,
    required this.wakeMinute,
    required this.fromLifecycle,
  });

  final String dayKey;
  final double hours;
  final int bedHour;
  final int bedMinute;
  final int wakeHour;
  final int wakeMinute;
  final bool fromLifecycle;

  String get rangeText {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(bedHour)}:${two(bedMinute)} – ${two(wakeHour)}:${two(wakeMinute)}';
  }
}

/// Quản lý tần suất đo thông minh (huyết áp, đường huyết, cân nặng, nhịp tim),
/// ước lượng giấc ngủ thụ động và nhắc hẹn hằng ngày theo khung giờ vàng.
class SmartHealthCadenceService extends ChangeNotifier {
  SmartHealthCadenceService._();

  static final SmartHealthCadenceService instance =
      SmartHealthCadenceService._();

  static const int morningReminderId = 4101;
  static const int eveningReminderId = 4102;

  static const String _kPausedAtMs = 'smart_cadence_paused_at_ms';
  static const String _kConfirmedSleepDay = 'smart_cadence_sleep_confirmed_day';
  static const String _kAutoSleepDay = 'smart_cadence_sleep_auto_day';
  static const String _kAutoSleepHours = 'smart_cadence_sleep_auto_hours';
  static const String _kBedHour = 'smart_cadence_bed_hour';
  static const String _kBedMinute = 'smart_cadence_bed_minute';
  static const String _kWakeHour = 'smart_cadence_wake_hour';
  static const String _kWakeMinute = 'smart_cadence_wake_minute';
  static const String _kReminderEnabled = 'smart_cadence_reminder_enabled';

  SharedPreferences? _prefs;
  bool _loaded = false;
  String? _userId;

  String _scopedKey(String base) {
    final uid = _userId?.trim();
    if (uid == null || uid.isEmpty) return base;
    return '${base}_$uid';
  }

  /// Đọc khóa theo tài khoản; nếu chưa từng lưu thì fallback đọc khóa cũ 1 lần
  /// để giữ nguyên cài đặt đang có khi nâng cấp.
  int? _getInt(SharedPreferences p, String base) {
    final scoped = _scopedKey(base);
    if (p.containsKey(scoped)) return p.getInt(scoped);
    return scoped == base ? null : p.getInt(base);
  }

  bool? _getBool(SharedPreferences p, String base) {
    final scoped = _scopedKey(base);
    if (p.containsKey(scoped)) return p.getBool(scoped);
    return scoped == base ? null : p.getBool(base);
  }

  String? _getString(SharedPreferences p, String base) {
    final scoped = _scopedKey(base);
    if (p.containsKey(scoped)) return p.getString(scoped);
    return scoped == base ? null : p.getString(base);
  }

  double? _getDouble(SharedPreferences p, String base) {
    final scoped = _scopedKey(base);
    if (p.containsKey(scoped)) return p.getDouble(scoped);
    return scoped == base ? null : p.getDouble(base);
  }

  void _reloadFromPrefs(SharedPreferences p) {
    _bedHour = _getInt(p, _kBedHour) ?? 23;
    _bedMinute = _getInt(p, _kBedMinute) ?? 0;
    _wakeHour = _getInt(p, _kWakeHour) ?? 6;
    _wakeMinute = _getInt(p, _kWakeMinute) ?? 30;
    _remindersEnabled = _getBool(p, _kReminderEnabled) ?? false;
    _confirmedSleepDay = _getString(p, _kConfirmedSleepDay);
    _autoSleepDay = _getString(p, _kAutoSleepDay);
    _autoSleepHours = _getDouble(p, _kAutoSleepHours);
  }

  /// Chuyển phạm vi lưu trữ theo tài khoản đang đăng nhập (`null` khi đăng xuất).
  Future<void> setUser(String? userId) async {
    final normalized = (userId == null || userId.trim().isEmpty)
        ? null
        : userId.trim();
    if (_userId == normalized && _loaded) return;
    _userId = normalized;
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    _reloadFromPrefs(p);
    _loaded = true;
    notifyListeners();
  }

  int _bedHour = 23;
  int _bedMinute = 0;
  int _wakeHour = 6;
  int _wakeMinute = 30;
  bool _remindersEnabled = false;
  String? _confirmedSleepDay;
  String? _autoSleepDay;
  double? _autoSleepHours;

  int get bedHour => _bedHour;
  int get bedMinute => _bedMinute;
  int get wakeHour => _wakeHour;
  int get wakeMinute => _wakeMinute;
  bool get remindersEnabled => _remindersEnabled;

  String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> init([SharedPreferences? prefs, String? userId]) async {
    _prefs = prefs ?? await SharedPreferences.getInstance();
    if (userId != null) {
      _userId = userId.trim().isEmpty ? null : userId.trim();
    }
    _reloadFromPrefs(_prefs!);
    _loaded = true;
    notifyListeners();
  }

  /// Ghi lại thời điểm người dùng rời ứng dụng để suy luận giấc ngủ ban đêm.
  Future<void> recordAppBackgrounded([DateTime? now]) async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    final t = now ?? DateTime.now();
    // Chỉ lưu mốc nghỉ tối/đêm (19:00 → 04:00) để không ghi đè khi chuyển app ban ngày.
    if (t.hour >= 19 || t.hour <= 4) {
      await p.setInt(_scopedKey(_kPausedAtMs), t.millisecondsSinceEpoch);
    }
  }

  /// Khi mở lại app buổi sáng (04:30 → 12:00), nếu đã nghỉ liền 3–13 giờ thì
  /// tạo ước lượng giấc ngủ 1 chạm để người dùng chỉ cần xác nhận thay vì tự nhớ nhập.
  Future<void> recordAppResumed([DateTime? now]) async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    if (!_loaded) await init(p);

    final t = now ?? DateTime.now();
    final pausedKey = _scopedKey(_kPausedAtMs);
    final pausedMs = _getInt(p, _kPausedAtMs);
    if (pausedMs == null) return;

    final pausedAt = DateTime.fromMillisecondsSinceEpoch(pausedMs);
    final diffMinutes = t.difference(pausedAt).inMinutes;
    final isMorning = t.hour >= 4 && t.hour <= 12;

    if (isMorning && diffMinutes >= 180 && diffMinutes <= 780) {
      final roundedHalfHours =
          ((diffMinutes / 60.0) * 2).round() / 2.0;
      final today = _dayKey(t);
      _autoSleepDay = today;
      _autoSleepHours = roundedHalfHours.clamp(3.0, 12.0);
      _bedHour = pausedAt.hour;
      _bedMinute = pausedAt.minute;
      _wakeHour = t.hour;
      _wakeMinute = t.minute;
      await p.setString(_scopedKey(_kAutoSleepDay), today);
      await p.setDouble(_scopedKey(_kAutoSleepHours), _autoSleepHours!);
      await p.remove(pausedKey);
      notifyListeners();
    }
  }

  double get defaultScheduleHours {
    final startMin = _bedHour * 60 + _bedMinute;
    var endMin = _wakeHour * 60 + _wakeMinute;
    if (endMin <= startMin) endMin += 24 * 60;
    final hours = ((endMin - startMin) / 60.0 * 2).round() / 2.0;
    return hours.clamp(3.0, 12.0);
  }

  /// Trả về ước lượng giấc ngủ hôm nay nếu người dùng chưa ghi/xác nhận.
  SleepEstimate? pendingSleepCheckin(
    List<HealthMetric> metrics, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final today = _dayKey(t);
    if (_confirmedSleepDay == today) return null;

    final hasSleepToday = metrics.any(
      (m) =>
          m.type == HealthMetricType.sleep &&
          m.recordedAt.year == t.year &&
          m.recordedAt.month == t.month &&
          m.recordedAt.day == t.day,
    );
    if (hasSleepToday) return null;

    final fromLifecycle = _autoSleepDay == today && _autoSleepHours != null;
    final hours = fromLifecycle ? _autoSleepHours! : defaultScheduleHours;

    return SleepEstimate(
      dayKey: today,
      hours: hours,
      bedHour: _bedHour,
      bedMinute: _bedMinute,
      wakeHour: _wakeHour,
      wakeMinute: _wakeMinute,
      fromLifecycle: fromLifecycle,
    );
  }

  Future<void> markSleepConfirmedToday([DateTime? now]) async {
    final t = now ?? DateTime.now();
    final today = _dayKey(t);
    _confirmedSleepDay = today;
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    await p.setString(_scopedKey(_kConfirmedSleepDay), today);
    notifyListeners();
  }

  Future<void> setSleepSchedule({
    required int bedHour,
    required int bedMinute,
    required int wakeHour,
    required int wakeMinute,
  }) async {
    _bedHour = bedHour;
    _bedMinute = bedMinute;
    _wakeHour = wakeHour;
    _wakeMinute = wakeMinute;
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    await p.setInt(_scopedKey(_kBedHour), bedHour);
    await p.setInt(_scopedKey(_kBedMinute), bedMinute);
    await p.setInt(_scopedKey(_kWakeHour), wakeHour);
    await p.setInt(_scopedKey(_kWakeMinute), wakeMinute);
    if (_remindersEnabled) {
      await _applyReminders();
    }
    notifyListeners();
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    _remindersEnabled = enabled;
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    await p.setBool(_scopedKey(_kReminderEnabled), enabled);
    if (enabled) {
      await NotificationService().requestPermission();
      await _applyReminders();
    } else {
      await NotificationService().cancel(morningReminderId);
      await NotificationService().cancel(eveningReminderId);
    }
    notifyListeners();
  }

  Future<void> _applyReminders() async {
    // Nhắc sáng sau giờ thức dậy 15 phút: xác nhận giấc ngủ + cân sáng / đo chỉ số nếu đến lịch.
    final morningTotal = (_wakeHour * 60 + _wakeMinute + 15) % (24 * 60);
    await NotificationService().scheduleDaily(
      id: morningReminderId,
      title: 'Chào buổi sáng',
      body: 'Xác nhận giấc ngủ đêm qua và kiểm tra nhanh chỉ số nếu đến lịch.',
      hour: morningTotal ~/ 60,
      minute: morningTotal % 60,
    );

    // Nhắc tối trước giờ đi ngủ 30 phút.
    final eveningTotal =
        (_bedHour * 60 + _bedMinute - 30 + 24 * 60) % (24 * 60);
    await NotificationService().scheduleDaily(
      id: eveningReminderId,
      title: 'Chuẩn bị nghỉ ngơi',
      body: 'Thư giãn nhẹ và đi ngủ đúng giờ để hồi phục thể lực ngày mai.',
      hour: eveningTotal ~/ 60,
      minute: eveningTotal % 60,
    );
  }

  /// Tính danh sách các chỉ số đến hạn đo theo tần suất thích ứng:
  /// - Cân nặng: 7 ngày (sáng sớm, bụng đói)
  /// - Nhịp tim nghỉ: 3 ngày (ngồi nghỉ 5 phút)
  /// - Huyết áp: 14 ngày bình thường, rút còn 3 ngày nếu lần gần nhất cao
  /// - Đường huyết: 30 ngày bình thường, rút còn 7 ngày nếu lần gần nhất cao
  List<CadenceItem> evaluateCadence(
    List<HealthMetric> metrics, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);

    HealthMetric? latestOf(HealthMetricType type) {
      HealthMetric? latest;
      for (final m in metrics) {
        if (m.type != type || m.recordedAt.isAfter(t)) continue;
        if (latest == null || m.recordedAt.isAfter(latest.recordedAt)) {
          latest = m;
        }
      }
      return latest;
    }

    int? daysSince(HealthMetric? m) {
      if (m == null) return null;
      final d = DateTime(m.recordedAt.year, m.recordedAt.month, m.recordedAt.day);
      return today.difference(d).inDays.clamp(0, 9999);
    }

    final latestWeight = latestOf(HealthMetricType.weight);
    final latestHr = latestOf(HealthMetricType.heartRate);
    final latestBp = latestOf(HealthMetricType.bloodPressure);
    final latestGlucose = latestOf(HealthMetricType.bloodGlucose);

    final bpHigh = latestBp != null &&
        (HealthAssessor.assess(latestBp).level == HealthLevel.caution ||
            HealthAssessor.assess(latestBp).level == HealthLevel.alert);
    final glucoseHigh = latestGlucose != null && latestGlucose.value >= 100;

    return [
      CadenceItem(
        type: HealthMetricType.weight,
        intervalDays: 7,
        daysSinceLast: daysSince(latestWeight),
        bestTimeTip: 'Sáng sớm sau khi vệ sinh, trước ăn sáng',
        isElevated: false,
      ),
      CadenceItem(
        type: HealthMetricType.heartRate,
        intervalDays: 3,
        daysSinceLast: daysSince(latestHr),
        bestTimeTip: 'Ngồi nghỉ yên 5 phút, tránh đo ngay sau tập',
        isElevated: false,
      ),
      CadenceItem(
        type: HealthMetricType.bloodPressure,
        intervalDays: bpHigh ? 3 : 14,
        daysSinceLast: daysSince(latestBp),
        bestTimeTip: 'Buổi sáng nghỉ ngơi, trước khi uống cà phê',
        isElevated: bpHigh,
      ),
      CadenceItem(
        type: HealthMetricType.bloodGlucose,
        intervalDays: glucoseHigh ? 7 : 30,
        daysSinceLast: daysSince(latestGlucose),
        bestTimeTip: 'Lúc đói sáng (nhịn ăn ≥8 giờ) hoặc sau ăn 2 giờ',
        isElevated: glucoseHigh,
      ),
    ];
  }
}
