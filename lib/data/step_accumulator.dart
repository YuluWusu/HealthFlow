/// Cộng dồn số bước trong ngày từ bộ đếm bước của hệ điều hành.
///
/// Cảm biến bước chân (Android `TYPE_STEP_COUNTER`, iOS `CMPedometer`) trả về
/// tổng số bước tích lũy từ lần khởi động máy, không theo ngày. Lớp này đổi nó
/// thành "số bước hôm nay": lấy chênh lệch giữa hai lần đọc, tự xử lý khi máy
/// khởi động lại (bộ đếm về 0) và khi sang ngày mới.
///
/// Hàm thuần, không phụ thuộc plugin nên kiểm thử trực tiếp được.
class StepAccumulator {
  StepAccumulator({this.dayKey = '', this.today = 0, this.lastRaw});

  /// Ngày đang cộng dồn, dạng `yyyyMMdd`; rỗng nếu chưa có.
  String dayKey;

  /// Số bước đã đi trong ngày [dayKey].
  int today;

  /// Giá trị thô lần đọc trước của cảm biến.
  int? lastRaw;

  /// Nhận một lần đọc mới. Nếu vừa sang ngày mới thì trả về tổng số bước đã
  /// chốt của ngày cũ để lưu lại.
  ({String dayKey, int steps})? onRaw(int raw, DateTime now) {
    final key = dayKeyOf(now);
    ({String dayKey, int steps})? closed;
    if (dayKey.isNotEmpty && dayKey != key) {
      closed = (dayKey: dayKey, steps: today);
      today = 0;
    }
    dayKey = key;

    final last = lastRaw;
    final int delta;
    if (last == null) {
      delta = 0; // Lần đọc đầu tiên chỉ lấy mốc, không tính bước trước đó.
    } else if (raw >= last) {
      delta = raw - last;
    } else {
      delta = raw; // Máy khởi động lại: bộ đếm bắt đầu từ 0.
    }
    lastRaw = raw;
    today += delta;
    return closed;
  }

  static String dayKeyOf(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}$m$day';
  }

  static DateTime parseDayKey(String key) => DateTime(
        int.parse(key.substring(0, 4)),
        int.parse(key.substring(4, 6)),
        int.parse(key.substring(6, 8)),
      );
}

/// Quy đổi số bước sang quãng đường, năng lượng và thời gian vận động.
class StepStats {
  const StepStats({required this.heightCm, required this.weightKg});

  final double heightCm;
  final double weightKg;

  /// Sải chân ước tính ≈ 0,415 chiều cao.
  double get strideMeters => (heightCm > 0 ? heightCm : 165) * 0.415 / 100;

  double km(int steps) => steps * strideMeters / 1000;

  /// ≈ 0,57 kcal mỗi kg cân nặng mỗi km đi bộ.
  double kcal(int steps) => 0.57 * (weightKg > 0 ? weightKg : 60) * km(steps);

  /// Đi bộ bình thường ≈ 100 bước mỗi phút.
  int activeMinutes(int steps) => (steps / 100).round();
}
