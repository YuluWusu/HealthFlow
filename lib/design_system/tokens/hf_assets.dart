/// Quản lý tập trung đường dẫn tài nguyên hình ảnh trang trí của HealthFlow.
///
/// Quy tắc: Không hardcode đường dẫn ảnh nền rải rác trong widget;
/// ảnh bài tập gốc trong `assets/images/exercise/` luôn giữ nguyên mapping từ
/// catalog/database và tuyệt đối không ghi đè hay nhân bản.
class HFAssets {
  const HFAssets._();

  // Health & Wellness decorative backdrops
  static const String healthBackdrop =
      'assets/images/home/health_emerald_backdrop.jpg';

  static const List<String> healthTabBackdrops = [
    healthBackdrop,
    'assets/images/home/bg_health_calendar.jpg',
    'assets/images/home/bg_health_chart.jpg',
    'assets/images/home/bg_health_history.jpg',
  ];

  // Workout decorative hero backdrop
  static const String workoutHeroBackdrop =
      'assets/images/exercise/workout_emerald_hero.jpg';

  // Home 3D athletic body models (transparent RGBA)
  static const String bodyModelMale =
      'assets/images/home/body_model_male.png';
  static const String bodyModelFemale =
      'assets/images/home/body_model_female.png';

  static const String homeMistyBackdrop =
      'assets/images/home/home_misty_backdrop.jpg';
}
