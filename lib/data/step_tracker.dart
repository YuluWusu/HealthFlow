import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/health_metric.dart';
import 'health_repository.dart';
import 'step_accumulator.dart';

enum StepTrackerStatus {
  /// Chưa khởi động.
  idle,

  /// Đang xin quyền hoặc chờ dữ liệu đầu tiên.
  starting,

  /// Đang đếm bước.
  tracking,

  /// Người dùng chủ động tắt đếm bước tự động.
  pausedByUser,

  /// Người dùng từ chối quyền vận động.
  permissionDenied,

  /// Thiết bị / máy ảo không có cảm biến bước chân.
  unsupported,
}

/// Đếm bước chân thực tế từ cảm biến của điện thoại và lưu theo ngày vào module
/// Sức khỏe (loại chỉ số `steps`), nên lịch sử, biểu đồ và đồng bộ Firestore
/// dùng lại toàn bộ hạ tầng sẵn có.
class StepTracker extends ChangeNotifier {
  StepTracker({this._prefs});

  static const int defaultGoal = 8000;

  final SharedPreferences? _prefs;

  StepTrackerStatus _status = StepTrackerStatus.idle;
  StepAccumulator _acc = StepAccumulator();
  int _goal = defaultGoal;
  bool _autoSensorEnabled = true;

  String? _userId;
  HealthRepository? _health;
  StreamSubscription<StepCount>? _sub;

  int _lastWrittenSteps = -1;
  DateTime _lastWriteAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;

  StepTrackerStatus get status => _status;
  int get todaySteps => _acc.today;
  int get goal => _goal;
  bool get autoSensorEnabled => _autoSensorEnabled;
  double get progress => (_acc.today / _goal).clamp(0.0, 1.0).toDouble();

  String _key(String name) => 'steps_${name}_$_userId';

  /// Bắt đầu đếm cho [userId]. Gọi lại với cùng người dùng thì bỏ qua.
  Future<void> start({
    required String userId,
    required HealthRepository health,
  }) async {
    if (_userId == userId &&
        (_sub != null || (!_autoSensorEnabled && _status == StepTrackerStatus.pausedByUser))) {
      return;
    }
    await stop();
    _userId = userId;
    _health = health;
    _restore();
    if (!_autoSensorEnabled) {
      _status = StepTrackerStatus.pausedByUser;
      _notify();
      return;
    }
    _status = StepTrackerStatus.starting;
    _notify();

    try {
      final permission =
          Platform.isAndroid ? Permission.activityRecognition : Permission.sensors;
      final granted = await permission.request();
      if (!granted.isGranted) {
        _status = StepTrackerStatus.permissionDenied;
        _notify();
        return;
      }
      _sub = Pedometer.stepCountStream.listen(
        _onStep,
        onError: (Object e) {
          debugPrint('StepTracker: không có cảm biến bước chân: $e');
          _status = StepTrackerStatus.unsupported;
          _notify();
        },
        cancelOnError: false,
      );
    } catch (e) {
      // Máy ảo / thiết bị không hỗ trợ / chạy test: không làm app lỗi.
      debugPrint('StepTracker.start lỗi: $e');
      _status = StepTrackerStatus.unsupported;
      _notify();
    }
  }

  void _restore() {
    final prefs = _prefs;
    if (prefs == null) {
      _acc = StepAccumulator();
    } else {
      _acc = StepAccumulator(
        dayKey: prefs.getString(_key('day')) ?? '',
        today: prefs.getInt(_key('today')) ?? 0,
        lastRaw: prefs.getInt(_key('raw')),
      );
      _goal = prefs.getInt(_key('goal')) ?? defaultGoal;
      _autoSensorEnabled = prefs.getBool(_key('auto_sensor')) ?? true;
    }
    // Sang ngày mới trong lúc app đóng: chốt ngày cũ, bắt đầu ngày mới.
    final nowKey = StepAccumulator.dayKeyOf(DateTime.now());
    if (_acc.dayKey.isNotEmpty && _acc.dayKey != nowKey) {
      unawaited(_writeDay(_acc.dayKey, _acc.today, closed: true));
      _acc.today = 0;
      _acc.dayKey = nowKey;
    }
  }

  void _onStep(StepCount event) {
    final now = DateTime.now();
    final closed = _acc.onRaw(event.steps, now);
    if (closed != null) {
      unawaited(_writeDay(closed.dayKey, closed.steps, closed: true));
      _lastWrittenSteps = -1;
    }
    _status = StepTrackerStatus.tracking;
    _persist();
    _maybeWrite(now);
    _notify();
  }

  void _persist() {
    final prefs = _prefs;
    if (prefs == null) return;
    unawaited(prefs.setString(_key('day'), _acc.dayKey));
    unawaited(prefs.setInt(_key('today'), _acc.today));
    final raw = _acc.lastRaw;
    if (raw != null) unawaited(prefs.setInt(_key('raw'), raw));
  }

  /// Ghi vào cơ sở dữ liệu theo nhịp (mỗi ≥25 bước hoặc ≥60 giây) để không ghi
  /// và không đồng bộ lên cloud sau từng bước.
  void _maybeWrite(DateTime now) {
    final steps = _acc.today;
    if (steps == _lastWrittenSteps) return;
    final enoughSteps = steps - _lastWrittenSteps >= 25;
    final enoughTime = now.difference(_lastWriteAt) >= const Duration(seconds: 60);
    if (!enoughSteps && !enoughTime) return;
    _lastWrittenSteps = steps;
    _lastWriteAt = now;
    unawaited(_writeDay(_acc.dayKey, steps, closed: false));
  }

  /// Ghi ngay số bước hiện tại (ví dụ khi người dùng mở màn hình chi tiết).
  Future<void> flush() => _writeDay(_acc.dayKey, _acc.today, closed: false);

  Future<void> _writeDay(String dayKey, int steps, {required bool closed}) async {
    final userId = _userId;
    final health = _health;
    if (userId == null || health == null || dayKey.isEmpty || steps <= 0) return;
    final day = StepAccumulator.parseDayKey(dayKey);
    try {
      await health.upsertQuiet(HealthMetric(
        id: 'steps_${dayKey}_$userId',
        userId: userId,
        type: HealthMetricType.steps,
        value: steps.toDouble(),
        // Ngày đã qua: cuối ngày. Hôm nay: bây giờ (để không nằm ở "tương lai").
        recordedAt: closed ? DateTime(day.year, day.month, day.day, 23, 59) : DateTime.now(),
        note: 'Cảm biến bước chân',
      ));
    } catch (e) {
      debugPrint('StepTracker: lưu số bước thất bại: $e');
    }
  }

  Future<void> setGoal(int goal) async {
    _goal = goal.clamp(1000, 50000).toInt();
    final prefs = _prefs;
    if (prefs != null && _userId != null) {
      await prefs.setInt(_key('goal'), _goal);
    }
    _notify();
  }

  /// Cộng thêm [delta] bước chủ động (từ nút cộng nhanh hoặc phiên bấm giờ đi bộ)
  /// và lưu ngay xuống SQLite + đồng bộ Cloud Firestore qua [HealthRepository].
  Future<void> addManualSteps(
    int delta, {
    String? userId,
    HealthRepository? health,
  }) async {
    if (delta <= 0) return;
    if (userId != null && _userId == null) {
      _userId = userId;
      _restore();
    }
    if (health != null && _health == null) {
      _health = health;
    }
    final now = DateTime.now();
    final todayKey = StepAccumulator.dayKeyOf(now);
    if (_acc.dayKey.isEmpty) {
      _acc.dayKey = todayKey;
    } else if (_acc.dayKey != todayKey) {
      await _writeDay(_acc.dayKey, _acc.today, closed: true);
      _acc.today = 0;
      _acc.dayKey = todayKey;
    }
    _acc.today = (_acc.today + delta).clamp(0, 150000);
    _persist();
    _lastWrittenSteps = _acc.today;
    _lastWriteAt = now;
    await _writeDay(_acc.dayKey, _acc.today, closed: false);
    _notify();
  }

  Future<void> setAutoSensorEnabled(bool enabled) async {
    _autoSensorEnabled = enabled;
    final prefs = _prefs;
    if (prefs != null && _userId != null) {
      await prefs.setBool(_key('auto_sensor'), enabled);
    }
    if (!enabled) {
      await _sub?.cancel();
      _sub = null;
      // Xóa mốc raw cảm biến để không cộng dồn ngược các bước đi lúc đang tắt.
      _acc.lastRaw = null;
      if (prefs != null && _userId != null) {
        await prefs.remove(_key('raw'));
      }
      _status = StepTrackerStatus.pausedByUser;
      _notify();
      return;
    }
    // Bật lại: khởi động cảm biến với mốc raw mới = null để đếm từ thời điểm bật.
    _acc.lastRaw = null;
    if (prefs != null && _userId != null) {
      await prefs.remove(_key('raw'));
    }
    final userId = _userId;
    final health = _health;
    if (userId != null && health != null) {
      await _sub?.cancel();
      _sub = null;
      _status = StepTrackerStatus.starting;
      _notify();
      try {
        final permission = Platform.isAndroid
            ? Permission.activityRecognition
            : Permission.sensors;
        final granted = await permission.request();
        if (!granted.isGranted) {
          _status = StepTrackerStatus.permissionDenied;
          _notify();
          return;
        }
        _sub = Pedometer.stepCountStream.listen(
          _onStep,
          onError: (Object e) {
            debugPrint('StepTracker: không có cảm biến bước chân: $e');
            _status = StepTrackerStatus.unsupported;
            _notify();
          },
          cancelOnError: false,
        );
      } catch (e) {
        debugPrint('StepTracker.setAutoSensorEnabled lỗi: $e');
        _status = StepTrackerStatus.unsupported;
        _notify();
      }
    } else {
      _status = StepTrackerStatus.idle;
      _notify();
    }
  }

  /// Thử xin lại quyền (nút trên thẻ khi đã bị từ chối).
  Future<void> retry() async {
    final userId = _userId;
    final health = _health;
    if (userId == null || health == null) return;
    _autoSensorEnabled = true;
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setBool(_key('auto_sensor'), true);
    }
    await stop(keepUser: false);
    await start(userId: userId, health: health);
  }

  /// Mở màn hình cài đặt hệ thống để cấp quyền thủ công.
  Future<void> openSystemSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      debugPrint('StepTracker: không mở được cài đặt: $e');
    }
  }

  Future<void> stop({bool keepUser = false}) async {
    await _sub?.cancel();
    _sub = null;
    if (!keepUser) {
      _userId = null;
      _health = null;
    }
    _acc = StepAccumulator();
    _lastWrittenSteps = -1;
    _status = StepTrackerStatus.idle;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
