import 'package:flutter/material.dart';

import '../design_system/design_system.dart';
import '../theme/app_theme.dart';

/// Khung thẻ bo tròn dùng chung cho mọi khối nội dung trong ứng dụng (tự thích ứng Light/Dark Mode).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final effectiveColor = color ?? HFColors.surfaceOf(context);
    final br = HFRadius.medium;
    final content = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveColor,
        borderRadius: br,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : HFColors.border,
          width: 1,
        ),
        boxShadow: HFShadows.soft(isDark: isDark),
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: content,
      ),
    );
  }
}

/// Một dòng trong danh sách cài đặt: biểu tượng, tiêu đề, mô tả phụ và mũi tên chỉ báo.
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color iconColor;
  final String? trailingText;
  final Widget? trailing;
  final bool isDestructive;
  final bool showChevron;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor = AppTheme.primary,
    this.trailingText,
    this.trailing,
    this.isDestructive = false,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor =
        isDestructive ? AppTheme.danger : AppTheme.textPrimaryOf(context);
    final subtitleColor = AppTheme.textSecondaryOf(context);
    final effectiveIconColor = isDestructive ? AppTheme.danger : iconColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: effectiveIconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: effectiveIconColor),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText != null)
                Text(
                  trailingText!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subtitleColor,
                  ),
                ),
              if (trailing != null)
                trailing!
              else if (onTap != null && showChevron)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: subtitleColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
