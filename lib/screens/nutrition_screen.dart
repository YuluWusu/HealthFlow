import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../data/app_scope.dart';
import '../widgets/nutrition/nutrition_design_system.dart';
import '../widgets/nutrition/nutrition_food_sheet.dart';
import '../widgets/nutrition/nutrition_menu_tab.dart';
import '../widgets/nutrition/nutrition_stats_tab.dart';
import '../widgets/nutrition/nutrition_today_tab.dart';
import 'meal_reminder_sheet.dart';
import 'nutrition_cards.dart';

/// Màn hình Dinh dưỡng (Emerald Glassmorphism v2.4).
///
/// Gồm 3 tab: Hôm nay, Thực đơn và Thống kê, dùng chung thanh điều hướng dưới
/// (`AppBottomNav`) của `MainScreen`.
class NutritionScreen extends StatelessWidget {
  const NutritionScreen({super.key});

  static const _tabs = [
    Tab(text: 'Hôm nay'),
    Tab(text: 'Thực đơn'),
    Tab(text: 'Thống kê'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final isDark = NutritionPalette.isDark(context);
    final textPrimary = NutritionPalette.textPrimaryOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: NutritionPalette.backgroundOf(context),
        endDrawer: NutritionDrawer(nutrition: app.nutrition),
        floatingActionButton: isLandscape
            ? _LandscapeAddFoodFab(
                onPressed: () => chooseNutritionAddFood(context, app.nutrition),
              )
            : null,
        appBar: AppBar(
          toolbarHeight: isLandscape ? 48 : 56,
          titleSpacing: 16,
          centerTitle: false,
          backgroundColor: Colors.transparent,
          foregroundColor: textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle:
              isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          flexibleSpace: const _NutritionHeaderBackdrop(),
          title: isLandscape
              ? Row(
                  children: [
                    Text(
                      'Dinh dưỡng',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: const _SegmentedNutritionTabBar(
                            tabs: _tabs,
                            compact: true,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Text(
                  'Dinh dưỡng',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: textPrimary,
                  ),
                ),
          actions: [
            _HeaderIconButton(
              icon: Icons.notifications_active_outlined,
              tooltip: 'Nhắc giờ ăn',
              compact: isLandscape,
              onPressed: () => showMealReminderSheet(context),
            ),
            SizedBox(width: isLandscape ? 6 : 8),
            Builder(
              builder: (ctx) => _HeaderIconButton(
                icon: Icons.menu_rounded,
                tooltip: 'Chức năng',
                compact: isLandscape,
                onPressed: () => Scaffold.of(ctx).openEndDrawer(),
              ),
            ),
            const SizedBox(width: 16),
          ],
          bottom: isLandscape
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(58),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(16, 2, 16, 10),
                        child: _SegmentedNutritionTabBar(
                          tabs: _tabs,
                          compact: false,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        body: ListenableBuilder(
          listenable: app.nutrition,
          builder: (context, _) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: TabBarView(
                  children: [
                    NutritionTodayTab(nutrition: app.nutrition),
                    NutritionMenuTab(nutrition: app.nutrition),
                    NutritionStatsTab(nutrition: app.nutrition),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Dải nền Mint-Emerald sáng ở phần header, kèm ảnh món ăn mờ chuyển êm theo tab
/// và hòa hoàn toàn vào nền `#F1F7F4` phía dưới.
class _NutritionHeaderBackdrop extends StatelessWidget {
  const _NutritionHeaderBackdrop();

  static const _assets = [
    'assets/images/home/bg_today.jpg',
    'assets/images/home/bg_menu.jpg',
    'assets/images/home/bg_stats.jpg',
  ];

  static const _headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFDCEFE6),
      Color(0xFFEAF7F1),
      NutritionPalette.background,
    ],
    stops: [0.0, 0.62, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final isDark = NutritionPalette.isDark(context);
    final bg = NutritionPalette.backgroundOf(context);
    final animation = DefaultTabController.of(context).animation;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    Widget photoAccent(int index) {
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            Color(0xA6FFFFFF),
            Colors.transparent,
          ],
          stops: [0.0, 0.45, 1.0],
        ).createShader(bounds),
        child: Opacity(
          opacity: isDark ? 0.10 : 0.14,
          child: AnimatedSwitcher(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 350),
            child: SizedBox.expand(
              key: ValueKey(index),
              child: Image.asset(
                _assets[index],
                fit: BoxFit.cover,
                cacheWidth: 720,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF0E3024),
                  const Color(0xFF0E231C),
                  bg,
                ],
                stops: const [0.0, 0.62, 1.0],
              )
            : _headerGradient,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (animation != null)
            AnimatedBuilder(
              animation: animation,
              builder: (_, _) => photoAccent(
                animation.value.round().clamp(0, _assets.length - 1),
              ),
            )
          else
            photoAccent(0),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        const Color(0x280E3024),
                        const Color(0x4D0E231C),
                        bg,
                      ]
                    : const [
                        Color(0x28DCEFE6),
                        Color(0x4DEAF7F1),
                        NutritionPalette.background,
                      ],
                stops: const [0.0, 0.68, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thanh chuyển 3 tab dạng segmented pill kính mờ với indicator Emerald gradient.
class _SegmentedNutritionTabBar extends StatelessWidget {
  const _SegmentedNutritionTabBar({
    required this.tabs,
    required this.compact,
  });

  final List<Widget> tabs;
  final bool compact;

  static const _unselectedText = Color(0xFF4E635B);
  static const _indicatorGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF10B981),
      Color(0xFF23865B),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final isDark = NutritionPalette.isDark(context);
    final outerRadius = BorderRadius.circular(compact ? 16 : 18);
    final innerRadius = BorderRadius.circular(compact ? 13 : 14);

    return ClipRRect(
      borderRadius: outerRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          height: compact ? 38 : 46,
          padding: EdgeInsets.all(compact ? 3 : 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xB8F5FBF8),
            borderRadius: outerRadius,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.9),
              width: 1.1,
            ),
            boxShadow: isDark
                ? const [
                    BoxShadow(
                      color: Color(0x36000000),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x140D9488),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ],
          ),
          child: TabBar(
            tabs: tabs,
            dividerColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorPadding: EdgeInsets.zero,
            indicator: BoxDecoration(
              gradient: _indicatorGradient,
              borderRadius: innerRadius,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3810B981),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            labelColor: Colors.white,
            unselectedLabelColor: isDark
                ? NutritionPalette.textSecondaryOf(context)
                : _unselectedText,
            labelPadding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8),
            labelStyle: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
            ),
            unselectedLabelStyle: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút icon kính mờ đồng bộ với header Home v2.4.0.
class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = NutritionPalette.isDark(context);
    final size = compact ? 34.0 : 40.0;
    final iconSize = compact ? 19.0 : 21.0;

    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.78),
            shape: CircleBorder(
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.94),
                width: 1.1,
              ),
            ),
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              splashColor: NutritionPalette.emerald.withValues(alpha: 0.14),
              highlightColor: NutritionPalette.mintSurfaceOf(context),
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  size: iconSize,
                  color: NutritionPalette.textPrimaryOf(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút nổi thêm món ở chế độ xoay ngang — chỉ hiện trên tab "Hôm nay".
class _LandscapeAddFoodFab extends StatelessWidget {
  const _LandscapeAddFoodFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: tabs.animation!,
      builder: (_, _) => tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: onPressed,
              backgroundColor: NutritionPalette.emeraldDeep,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Thêm món',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
