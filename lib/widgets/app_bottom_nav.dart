import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// Thanh điều hướng dưới cùng bo tròn hiện đại theo định hướng concept,
/// có hiệu ứng pill sáng xanh emerald đánh dấu tab đang chọn (Light & Dark Mode).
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
    final isDark = AppTheme.isDark(context);
    final navBg = isDark
        ? const Color(0xF0111B17)
        : const Color(0xFAFFFFFF);
    final unselectedColor = isDark
        ? const Color(0xFF8EA198)
        : const Color(0xFF6B7D75);
    const selectedColor = Color(0xFF10B981);

    const items = [
      _NavItem(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: 'Trang chủ',
      ),
      _NavItem(
        icon: Icons.favorite_border_rounded,
        selectedIcon: Icons.favorite_rounded,
        label: 'Sức khỏe',
      ),
      _NavItem(
        icon: Icons.fitness_center_outlined,
        selectedIcon: Icons.fitness_center_rounded,
        label: 'Tập luyện',
      ),
      _NavItem(
        icon: Icons.restaurant_outlined,
        selectedIcon: Icons.restaurant_rounded,
        label: 'Dinh dưỡng',
      ),
      _NavItem(
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: 'Cài đặt',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: navBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(
            color: isDark
                ? const Color(0xFF10B981).withValues(alpha: 0.16)
                : const Color(0xFF10B981).withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.42)
                : const Color(0xFF0D9488).withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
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
                  borderRadius: BorderRadius.circular(18),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.symmetric(
                          horizontal: isSelected ? 14 : 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? selectedColor.withValues(
                                  alpha: isDark ? 0.20 : 0.13,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: AnimatedScale(
                          scale: isSelected ? 1.12 : 1.0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            isSelected ? item.selectedIcon : item.icon,
                            size: 23,
                            color: isSelected ? selectedColor : unselectedColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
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
