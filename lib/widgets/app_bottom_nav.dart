import 'package:flutter/material.dart';

import '../design_system/design_system.dart';
import '../services/audio_service.dart';

/// Thanh điều hướng dưới cùng dạng Floating Bottom Navigation dùng chung cho
/// toàn bộ 5 module (Trang chủ, Sức khỏe, Tập luyện, Dinh dưỡng, Cài đặt).
///
/// - Nền kính mờ / trắng sạch bo tròn lớn (`28px`), đổ bóng mềm nổi.
/// - Tab đang chọn nổi bật bằng nền Mint dịu và icon Emerald.
/// - Hỗ trợ SafeArea trên Android/iOS, Reduced Motion và Dark Mode.
class AppBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;
  final List<GlobalKey>? tabKeys;

  const AppBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    this.tabKeys,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final navBg = isDark
        ? const Color(0xF2121D18)
        : const Color(0xF7FFFFFF);
    final unselectedColor = HFColors.textSecondaryOf(context);
    final selectedColor = HFColors.primaryOf(context);
    final activePillBg = isDark
        ? HFColors.primary.withValues(alpha: 0.22)
        : HFColors.mint;

    const items = [
      _NavItem(
        icon: HFIcons.navHome,
        selectedIcon: HFIcons.navHomeActive,
        label: 'Trang chủ',
      ),
      _NavItem(
        icon: HFIcons.navHealth,
        selectedIcon: HFIcons.navHealthActive,
        label: 'Sức khỏe',
      ),
      _NavItem(
        icon: HFIcons.navWorkout,
        selectedIcon: HFIcons.navWorkoutActive,
        label: 'Tập luyện',
      ),
      _NavItem(
        icon: HFIcons.navNutrition,
        selectedIcon: HFIcons.navNutritionActive,
        label: 'Dinh dưỡng',
      ),
      _NavItem(
        icon: HFIcons.navSettings,
        selectedIcon: HFIcons.navSettingsActive,
        label: 'Cài đặt',
      ),
    ];

    final animDuration = HFMotion.of(context, HFMotion.fast);

    return ColoredBox(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: navBg,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : HFColors.primary.withValues(alpha: 0.14),
                width: 1,
              ),
              boxShadow: HFShadows.floating(isDark: isDark),
            ),
            child: Row(
              children: List.generate(items.length, (index) {
                final isSelected = selectedIndex == index;
                final item = items[index];

                return Expanded(
                  key: (tabKeys != null && index < tabKeys!.length)
                      ? tabKeys![index]
                      : null,
                  child: InkWell(
                    onTap: () {
                      AudioService().playTap();
                      onItemTapped(index);
                    },
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: animDuration,
                          curve: HFMotion.standard,
                          padding: EdgeInsets.symmetric(
                            horizontal: isSelected ? 14 : 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? activePillBg
                                : Colors.transparent,
                            borderRadius: HFRadius.full,
                          ),
                          child: AnimatedScale(
                            scale: isSelected ? 1.08 : 1.0,
                            duration: animDuration,
                            curve: HFMotion.emphasized,
                            child: Icon(
                              isSelected ? item.selectedIcon : item.icon,
                              size: 22,
                              color: isSelected ? selectedColor : unselectedColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: HFTypography.fontFamily,
                            fontSize: 10.5,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected ? selectedColor : unselectedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
