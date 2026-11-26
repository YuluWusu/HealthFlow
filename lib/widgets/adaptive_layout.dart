import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// Mô tả một mục điều hướng chính của ứng dụng (dùng chung cho cả dọc và ngang).
class MainNavDestination {
  const MainNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// 5 tab chính của HealthFlow.
const List<MainNavDestination> kMainNavDestinations = [
  MainNavDestination(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: 'Trang chủ',
  ),
  MainNavDestination(
    icon: Icons.favorite_border_rounded,
    selectedIcon: Icons.favorite_rounded,
    label: 'Sức khỏe',
  ),
  MainNavDestination(
    icon: Icons.fitness_center_outlined,
    selectedIcon: Icons.fitness_center_rounded,
    label: 'Tập luyện',
  ),
  MainNavDestination(
    icon: Icons.restaurant_outlined,
    selectedIcon: Icons.restaurant_rounded,
    label: 'Dinh dưỡng',
  ),
  MainNavDestination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
    label: 'Cài đặt',
  ),
];

/// Tiện ích nhận diện và bố cục giao diện nằm ngang (Landscape) dùng chung cho
/// toàn bộ nhóm phát triển HealthFlow.
class AdaptiveLayout {
  const AdaptiveLayout._();

  static const double minLandscapeWidth = 560;
  static const double twoColumnGap = 20;
  static const EdgeInsets landscapePadding =
      EdgeInsets.fromLTRB(20, 12, 20, 20);

  /// `true` khi thiết bị đang xoay nằm ngang và đủ rộng để chia bố cục ngang.
  static bool isLandscape(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height && size.width >= minLandscapeWidth;
  }
}

/// Bố cục 2 cột độc lập khi điện thoại nằm ngang (mỗi bên tự cuộn riêng nên
/// không bao giờ bị tràn chiều dọc trên màn hình thấp 360–412 px).
class AdaptiveTwoPane extends StatelessWidget {
  const AdaptiveTwoPane({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 5,
    this.rightFlex = 6,
    this.gap = AdaptiveLayout.twoColumnGap,
    this.padding = AdaptiveLayout.landscapePadding,
    this.centerLeftVertically = false,
  });

  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  final EdgeInsetsGeometry padding;
  final bool centerLeftVertically;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: leftFlex,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          centerLeftVertically ? constraints.maxHeight : 0,
                    ),
                    child: centerLeftVertically
                        ? Center(child: left)
                        : left,
                  ),
                );
              },
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            flex: rightFlex,
            child: SingleChildScrollView(
              child: right,
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung bọc mặc định cho 3 module thành viên trong `lib/screens/landscape/`
/// khi các thành viên chưa viết xong bố cục 2 cột riêng.
class TeammateLandscapeSlot extends StatelessWidget {
  const TeammateLandscapeSlot({
    super.key,
    required this.moduleName,
    required this.child,
  });

  final String moduleName;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTheme.background,
      child: SafeArea(
        left: false,
        right: false,
        top: false,
        child: child,
      ),
    );
  }
}

/// Thanh điều hướng dọc bên trái hoặc bên phải khi xoay ngang điện thoại.
/// Có thể đổi bên (trái ↔ phải) hoặc thu gọn thành nút nổi [CompactNavButton].
class AdaptiveSideNav extends StatelessWidget {
  const AdaptiveSideNav({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    required this.onToggleSide,
    required this.onCollapse,
    required this.isRightSide,
  });

  final int selectedIndex;
  final ValueChanged<int> onItemTapped;
  final VoidCallback onToggleSide;
  final VoidCallback onCollapse;
  final bool isRightSide;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final navBg = AppTheme.surfaceOf(context);
    final unselectedColor = AppTheme.textSecondaryOf(context);
    final selectedColor = Theme.of(context).colorScheme.primary;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);

    return Container(
      width: 86,
      decoration: BoxDecoration(
        color: navBg,
        border: Border(
          right: isRightSide
              ? BorderSide.none
              : BorderSide(color: borderColor),
          left: isRightSide
              ? BorderSide(color: borderColor)
              : BorderSide.none,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 14,
                  offset: Offset(isRightSide ? -4 : 4, 0),
                ),
              ]
            : AppTheme.softShadow(opacity: 0.06, blur: 16),
      ),
      child: SafeArea(
        right: isRightSide,
        left: !isRightSide,
        child: Column(
          children: [
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Đổi bên thanh điều hướng',
                  onPressed: () {
                    AudioService().playTap();
                    onToggleSide();
                  },
                  icon: Icon(
                    Icons.swap_horiz_rounded,
                    size: 18,
                    color: unselectedColor,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Thu gọn thành nút nổi',
                  onPressed: () {
                    AudioService().playTap();
                    onCollapse();
                  },
                  icon: Icon(
                    Icons.close_fullscreen_rounded,
                    size: 17,
                    color: unselectedColor,
                  ),
                ),
              ],
            ),
            const Divider(height: 6, indent: 12, endIndent: 12),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: List.generate(kMainNavDestinations.length, (index) {
                    final isSelected = selectedIndex == index;
                    final item = kMainNavDestinations[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: InkWell(
                        onTap: () {
                          AudioService().playTap();
                          onItemTapped(index);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.tintOf(
                                    context,
                                    AppTheme.lightGreen,
                                    AppTheme.primary,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSelected ? item.selectedIcon : item.icon,
                                size: 22,
                                color: isSelected
                                    ? selectedColor
                                    : unselectedColor,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? selectedColor
                                      : unselectedColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút điều hướng thu nhỏ nổi trên góc màn hình khi người dùng ẩn thanh bên.
/// Bấm vào sẽ bung bảng chọn nhanh 5 mục điều hướng + nút ghim lại thanh bên.
class CompactNavButton extends StatelessWidget {
  const CompactNavButton({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    required this.onExpandRail,
    required this.isRightSide,
  });

  final int selectedIndex;
  final ValueChanged<int> onItemTapped;
  final VoidCallback onExpandRail;
  final bool isRightSide;

  Future<void> _openQuickNavMenu(BuildContext context) async {
    AudioService().playTap();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return LeaderThemeScope(
          child: Builder(
            builder: (innerContext) {
              final textPrimary = AppTheme.textPrimaryOf(innerContext);
              final textSecondary = AppTheme.textSecondaryOf(innerContext);
              return Dialog(
                backgroundColor: AppTheme.surfaceOf(innerContext),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.explore_rounded,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Điều hướng nhanh',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(dialogContext).pop();
                                onExpandRail();
                              },
                              icon: const Icon(
                                Icons.view_sidebar_outlined,
                                size: 17,
                              ),
                              label: const Text('Ghim thanh bên'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: List.generate(
                            kMainNavDestinations.length,
                            (index) {
                              final item = kMainNavDestinations[index];
                              final selected = index == selectedIndex;
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  AudioService().playTap();
                                  Navigator.of(dialogContext).pop();
                                  onItemTapped(index);
                                },
                                child: Container(
                                  width: 128,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppTheme.tintOf(
                                            innerContext,
                                            AppTheme.lightGreen,
                                            AppTheme.primary,
                                          )
                                        : AppTheme.backgroundOf(innerContext),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? AppTheme.primary
                                          : AppTheme.borderColorOf(
                                              innerContext,
                                            ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selected
                                            ? item.selectedIcon
                                            : item.icon,
                                        size: 20,
                                        color: selected
                                            ? AppTheme.primary
                                            : textSecondary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: selected
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            color: selected
                                                ? AppTheme.primary
                                                : textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = kMainNavDestinations[selectedIndex];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Material(
          color: AppTheme.primary,
          elevation: 6,
          shadowColor: AppTheme.primary.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            key: const ValueKey('compact_nav_button'),
            borderRadius: BorderRadius.circular(24),
            onTap: () => _openQuickNavMenu(context),
            child: Tooltip(
              message: 'Mở menu điều hướng',
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.widgets_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      current.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
