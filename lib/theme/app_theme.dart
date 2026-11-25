import 'package:flutter/material.dart';

import '../services/theme_service.dart';

/// Bọc riêng các màn hình thuộc phạm vi Nhóm trưởng (Welcome, Đăng nhập,
/// Đăng ký, Quên mật khẩu, Onboarding, Trang chủ, Cài đặt, Hồ sơ cá nhân,
/// Mục tiêu sức khỏe, Thanh điều hướng dưới cùng) để áp dụng Giao diện Tối
/// mà hoàn toàn không ảnh hưởng hay gây xung đột màu với 3 module Sức khỏe,
/// Tập luyện, Dinh dưỡng.
class LeaderThemeScope extends StatelessWidget {
  const LeaderThemeScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final mode = ThemeService.instance.mode;
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        final useDark = mode == ThemeMode.dark ||
            (mode == ThemeMode.system &&
                platformBrightness == Brightness.dark);
        return Theme(
          data: useDark ? AppTheme.darkTheme : AppTheme.lightTheme,
          child: child,
        );
      },
    );
  }
}

/// Bảng màu và cấu hình giao diện dùng chung của HealthFlow (hỗ trợ cả Light & True Dark Mode).
class AppTheme {
  const AppTheme._();

  /// Font chữ chung (Be Vietnam Pro): dấu tiếng Việt cân đối, nét mềm hơn Roboto.
  static const String fontFamily = 'BeVietnamPro';

  static const Color primary = Color(0xFF23865B);
  static const Color primaryDark = Color(0xFF176B46);
  static const Color background = Color(0xFFF5F8F6);
  static const Color surface = Color(0xFFFFFFFF);

  /// Bảng màu Tối (True Dark) có độ tương phản cao, dịu mắt ban đêm.
  static const Color darkBackground = Color(0xFF0B100E);
  static const Color darkSurface = Color(0xFF151E1A);
  static const Color darkSurfaceElevated = Color(0xFF1E2A24);
  static const Color darkTextPrimary = Color(0xFFF2F7F4);
  static const Color darkTextSecondary = Color(0xFFA4B5AC);

  static const Color textPrimary = Color(0xFF1D2B24);
  static const Color textSecondary = Color(0xFF77847C);
  static const Color danger = Color(0xFFE05252);

  static const Color lightGreen = Color(0xFFE5F3EA);
  static const Color blue = Color(0xFF5C9ED6);
  static const Color lightBlue = Color(0xFFEAF3FC);
  static const Color orange = Color(0xFFEAA54B);
  static const Color lightOrange = Color(0xFFFFF3E2);
  static const Color pink = Color(0xFFE77D98);
  static const Color lightPink = Color(0xFFFFEDF1);
  static const Color purple = Color(0xFF8E7CC3);
  static const Color lightPurple = Color(0xFFF1ECFA);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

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

  static Color borderColorOf(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.11)
      : Colors.black.withValues(alpha: 0.08);

  /// Nền nhấn dịu: ở giao diện Sáng giữ nguyên màu pastel, ở giao diện Tối
  /// chuyển sang lớp phủ bán trong suốt theo màu nhấn để không bị chói trắng.
  static Color tintOf(BuildContext context, Color lightTint, Color accent) =>
      isDark(context) ? accent.withValues(alpha: 0.16) : lightTint;

  /// Gradien nền của màn hình chào mừng.
  static const List<Color> heroGradient = [
    Color(0xFFBFDCEF),
    Color(0xFFD7E9DA),
    Color(0xFFF1E3C8),
    Color(0xFFFDF8F1),
    Color(0xFFFFFFFF),
  ];

  static const List<double> heroStops = [0.0, 0.34, 0.55, 0.78, 1.0];

  /// Bóng đổ nhẹ dùng cho thẻ nội dung và thanh điều hướng.
  static List<BoxShadow> softShadow({double opacity = 0.05, double blur = 16}) {
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: opacity),
        blurRadius: blur,
        offset: const Offset(0, 6),
      ),
    ];
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      cardColor: surface,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        surface: surface,
        error: danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(
        color: Colors.black.withValues(alpha: 0.07),
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textPrimary,
        contentTextStyle: const TextStyle(fontSize: 13.5, color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: textSecondary,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    const darkAccent = Color(0xFF34B37A);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: darkBackground,
      cardColor: darkSurface,
      canvasColor: darkSurface,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: darkAccent,
        onPrimary: Colors.white,
        surface: darkSurface,
        onSurface: darkTextPrimary,
        error: danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: darkTextPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: darkTextPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: darkTextPrimary,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          color: darkTextSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkSurface,
        modalBackgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: darkSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.08),
        thickness: 1,
      ),
      listTileTheme: const ListTileThemeData(
        textColor: darkTextPrimary,
        iconColor: darkTextSecondary,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurfaceElevated,
        selectedColor: darkAccent,
        labelStyle: const TextStyle(color: darkTextPrimary, fontSize: 12.5),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceElevated,
        labelStyle: const TextStyle(color: darkTextSecondary),
        hintStyle: TextStyle(color: darkTextSecondary.withValues(alpha: 0.75)),
        prefixIconColor: darkTextSecondary,
        suffixIconColor: darkTextSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkAccent, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: darkSurfaceElevated,
        contentTextStyle: const TextStyle(
          fontSize: 13.5,
          color: darkTextPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: darkTextPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: darkTextPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          color: darkTextPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: darkTextSecondary,
        ),
      ),
    );
  }
}
