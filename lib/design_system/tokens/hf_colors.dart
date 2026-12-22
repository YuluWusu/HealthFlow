import 'package:flutter/material.dart';

/// Hệ thống Color Tokens dùng chung cho toàn bộ ứng dụng HealthFlow.
///
/// Phong cách chủ đạo: **Premium Health & Fitness – Emerald Glassmorphism**.
/// Quy tắc bắt buộc: mỗi chỉ số (Calo, Đạm, Bột, Béo, Nước, Sức khỏe, Vận động,
/// Thư giãn) dùng một màu nhận diện duy nhất xuyên suốt 5 module.
class HFColors {
  const HFColors._();

  // ---------------------------------------------------------------------------
  // 1. Brand Emerald & Mint Palette
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF16865B);
  static const Color deepEmerald = Color(0xFF075A40);
  static const Color emeraldBright = Color(0xFF10B981);
  static const Color emeraldDarkAccent = Color(0xFF34D399);
  static const Color mint = Color(0xFFDDF5E9);
  static const Color softMint = Color(0xFFEFF9F3);
  static const Color teal = Color(0xFF38A995);
  static const Color tealDeep = Color(0xFF0D9488);

  // ---------------------------------------------------------------------------
  // 2. Functional / Metric Semantic Colors (nhất quán toàn app)
  // ---------------------------------------------------------------------------
  /// Calo nạp / đốt cháy – Orange.
  static const Color calorie = Color(0xFFF97316);
  static const Color calorieLight = Color(0xFFFB923C);
  static const Color calorieTint = Color(0xFFFFF3E6);

  /// Protein (Đạm) – Emerald Green.
  static const Color protein = Color(0xFF16865B);
  static const Color proteinBright = Color(0xFF10B981);
  static const Color proteinTint = Color(0xFFE6F7EF);

  /// Carbohydrate (Tinh bột) – Blue.
  static const Color carb = Color(0xFF0EA5E9);
  static const Color carbTint = Color(0xFFE6F4FE);

  /// Fat (Chất béo) – Amber.
  static const Color fat = Color(0xFFF59E0B);
  static const Color fatTint = Color(0xFFFEF3E2);

  /// Hydration (Nước uống) – Sky Blue.
  static const Color hydration = Color(0xFF0EA5E9);
  static const Color hydrationDeep = Color(0xFF0284C7);
  static const Color hydrationTint = Color(0xFFE6F4FE);

  /// Health (Sức khỏe & Chỉ số cơ thể) – Green.
  static const Color health = Color(0xFF16865B);
  static const Color healthTint = Color(0xFFDDF5E9);

  /// Activity (Hoạt động & Tập luyện) – Teal.
  static const Color activity = Color(0xFF38A995);
  static const Color activityTint = Color(0xFFE3F6F2);

  /// Relaxation (Thư giãn & Hơi thở / Đường huyết) – Purple.
  static const Color relaxation = Color(0xFF8B5CF6);
  static const Color relaxationTint = Color(0xFFF1ECFA);

  /// Heart / Blood pressure accent – Coral Pink.
  static const Color heart = Color(0xFFE75A7C);
  static const Color heartTint = Color(0xFFFFEDF1);

  // ---------------------------------------------------------------------------
  // 3. Status Colors
  // ---------------------------------------------------------------------------
  static const Color success = Color(0xFF10B981);
  static const Color successTint = Color(0xFFDDF5E9);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningTint = Color(0xFFFEF3E2);
  static const Color danger = Color(0xFFE05252);
  static const Color dangerTint = Color(0xFFFEE2E2);

  // ---------------------------------------------------------------------------
  // 4. Neutral Palette (Light & True Dark)
  // ---------------------------------------------------------------------------
  static const Color background = Color(0xFFF5F9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF19352B);
  static const Color textSecondary = Color(0xFF78877F);
  static const Color border = Color(0xFFE4EDE7);

  static const Color darkBackground = Color(0xFF0B110E);
  static const Color darkSurface = Color(0xFF141E1A);
  static const Color darkSurfaceElevated = Color(0xFF1C2924);
  static const Color darkTextPrimary = Color(0xFFF2F7F4);
  static const Color darkTextSecondary = Color(0xFF9FB2A9);
  static const Color darkBorder = Color(0x1FFFFFFF);

  // ---------------------------------------------------------------------------
  // 5. Shared Gradients
  // ---------------------------------------------------------------------------
  static const LinearGradient emeraldHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepEmerald, primary, teal],
  );

  static const LinearGradient emeraldButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepEmerald, primary],
  );

  static const LinearGradient calorieGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFB923C), Color(0xFFEA580C)],
  );

  static const LinearGradient hydrationGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
  );

  static const LinearGradient activityGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF14B8A6), Color(0xFF075A40)],
  );

  static const LinearGradient relaxationGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFA78BFA), Color(0xFF7C3AED)],
  );

  // ---------------------------------------------------------------------------
  // 6. Context-Aware Helpers (Light & Dark Mode)
  // ---------------------------------------------------------------------------
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color primaryOf(BuildContext context) =>
      isDark(context) ? emeraldDarkAccent : primary;

  static Color backgroundOf(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color elevatedSurfaceOf(BuildContext context) =>
      isDark(context) ? darkSurfaceElevated : surface;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color tintOf(BuildContext context, Color lightTint, Color accent) =>
      isDark(context) ? accent.withValues(alpha: 0.16) : lightTint;

  static List<Color> glassGradientColorsOf(BuildContext context) =>
      isDark(context)
          ? const [Color(0xDC16241E), Color(0xCC111C17)]
          : const [Color(0xF0FFFFFF), Color(0xE0EFF9F3)];

  static Color glassBorderOf(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.11)
      : Colors.white.withValues(alpha: 0.90);

  static List<Color> backdropColorsOf(BuildContext context) => isDark(context)
      ? const [
          Color(0xFF0A1410),
          Color(0xFF0E1B16),
          Color(0xFF0B110E),
        ]
      : const [
          Color(0xFFE5F6EE),
          Color(0xFFF0F9F4),
          Color(0xFFF5F9F6),
        ];
}
