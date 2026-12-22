import 'package:flutter/material.dart';

import 'hf_colors.dart';

/// Hệ thống Typography thống nhất dùng font **Be Vietnam Pro** (tối ưu dấu tiếng Việt).
///
/// Phân cấp rõ ràng: Display → Heading → Subheading → Body → Caption → Numeric.
class HFTypography {
  const HFTypography._();

  static const String fontFamily = 'BeVietnamPro';

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  // ---------------------------------------------------------------------------
  // Display & Headings
  // ---------------------------------------------------------------------------
  static TextStyle display(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.4,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle displaySmall(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.3,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle heading(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.2,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle subheading(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  // ---------------------------------------------------------------------------
  // Body & Captions
  // ---------------------------------------------------------------------------
  static TextStyle body(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle bodyMedium(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle caption(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: color ?? HFColors.textSecondaryOf(context),
      );

  static TextStyle overline(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: 0.7,
        color: color ?? HFColors.textSecondaryOf(context),
      );

  // ---------------------------------------------------------------------------
  // Numeric Styles (dùng tabular figures để số mượt khi animate)
  // ---------------------------------------------------------------------------
  static TextStyle numericHero(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 32,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: -0.6,
        fontFeatures: _tabular,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle numericLarge(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.1,
        letterSpacing: -0.3,
        fontFeatures: _tabular,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle numericMedium(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.15,
        fontFeatures: _tabular,
        color: color ?? HFColors.textPrimaryOf(context),
      );

  static TextStyle numericSmall(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.2,
        fontFeatures: _tabular,
        color: color ?? HFColors.textPrimaryOf(context),
      );
}
