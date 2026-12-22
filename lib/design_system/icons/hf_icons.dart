import 'package:flutter/material.dart';

import '../tokens/hf_colors.dart';

/// Hệ thống Icon thống nhất (100% Material Rounded style) cho toàn bộ HealthFlow.
///
/// Đảm bảo đồng nhất kích thước, nét vẽ và màu nhận diện cho cùng một chỉ số
/// trên cả 5 module: Trang chủ · Sức khỏe · Tập luyện · Dinh dưỡng · Cài đặt.
class HFIcons {
  const HFIcons._();

  // Bottom Navigation (active & inactive pairs)
  static const IconData navHome = Icons.home_outlined;
  static const IconData navHomeActive = Icons.home_rounded;

  static const IconData navHealth = Icons.favorite_border_rounded;
  static const IconData navHealthActive = Icons.favorite_rounded;

  static const IconData navWorkout = Icons.fitness_center_outlined;
  static const IconData navWorkoutActive = Icons.fitness_center_rounded;

  static const IconData navNutrition = Icons.restaurant_outlined;
  static const IconData navNutritionActive = Icons.restaurant_rounded;

  static const IconData navSettings = Icons.settings_outlined;
  static const IconData navSettingsActive = Icons.settings_rounded;

  // Core Health & Fitness Metrics
  static const IconData calories = Icons.local_fire_department_rounded;
  static const IconData protein = Icons.egg_alt_rounded;
  static const IconData carbs = Icons.grain_rounded;
  static const IconData fat = Icons.water_drop_rounded;
  static const IconData hydration = Icons.water_drop_rounded;
  static const IconData weight = Icons.monitor_weight_rounded;
  static const IconData bodyFat = Icons.accessibility_new_rounded;
  static const IconData muscle = Icons.fitness_center_rounded;
  static const IconData bmi = Icons.straighten_rounded;
  static const IconData heartRate = Icons.favorite_rounded;
  static const IconData bloodPressure = Icons.monitor_heart_rounded;
  static const IconData bloodGlucose = Icons.bloodtype_rounded;
  static const IconData sleep = Icons.bedtime_rounded;
  static const IconData steps = Icons.directions_walk_rounded;
  static const IconData health = Icons.health_and_safety_rounded;
  static const IconData activity = Icons.directions_run_rounded;
  static const IconData relaxation = Icons.self_improvement_rounded;
  static const IconData coach = Icons.auto_awesome_rounded;
  static const IconData mealJournal = Icons.restaurant_menu_rounded;
  static const IconData camera = Icons.photo_camera_rounded;
  static const IconData calendar = Icons.calendar_today_rounded;
  static const IconData trend = Icons.insights_rounded;
  static const IconData chevronRight = Icons.chevron_right_rounded;

  // Standard Icon Sizes
  static const double sizeSm = 16;
  static const double sizeMd = 20;
  static const double sizeLg = 24;
  static const double sizeXl = 28;
}

/// Nhóm chỉ số chuẩn giúp tra cứu đồng bộ Icon + Màu nhấn + Màu nền dịu.
enum HFMetricKind {
  calories,
  protein,
  carbs,
  fat,
  hydration,
  health,
  activity,
  relaxation,
  heart,
}

extension HFMetricKindStyle on HFMetricKind {
  Color get color {
    switch (this) {
      case HFMetricKind.calories:
        return HFColors.calorie;
      case HFMetricKind.protein:
        return HFColors.protein;
      case HFMetricKind.carbs:
        return HFColors.carb;
      case HFMetricKind.fat:
        return HFColors.fat;
      case HFMetricKind.hydration:
        return HFColors.hydration;
      case HFMetricKind.health:
        return HFColors.health;
      case HFMetricKind.activity:
        return HFColors.activity;
      case HFMetricKind.relaxation:
        return HFColors.relaxation;
      case HFMetricKind.heart:
        return HFColors.heart;
    }
  }

  Color get lightTint {
    switch (this) {
      case HFMetricKind.calories:
        return HFColors.calorieTint;
      case HFMetricKind.protein:
        return HFColors.proteinTint;
      case HFMetricKind.carbs:
        return HFColors.carbTint;
      case HFMetricKind.fat:
        return HFColors.fatTint;
      case HFMetricKind.hydration:
        return HFColors.hydrationTint;
      case HFMetricKind.health:
        return HFColors.healthTint;
      case HFMetricKind.activity:
        return HFColors.activityTint;
      case HFMetricKind.relaxation:
        return HFColors.relaxationTint;
      case HFMetricKind.heart:
        return HFColors.heartTint;
    }
  }

  IconData get icon {
    switch (this) {
      case HFMetricKind.calories:
        return HFIcons.calories;
      case HFMetricKind.protein:
        return HFIcons.protein;
      case HFMetricKind.carbs:
        return HFIcons.carbs;
      case HFMetricKind.fat:
        return HFIcons.fat;
      case HFMetricKind.hydration:
        return HFIcons.hydration;
      case HFMetricKind.health:
        return HFIcons.health;
      case HFMetricKind.activity:
        return HFIcons.activity;
      case HFMetricKind.relaxation:
        return HFIcons.relaxation;
      case HFMetricKind.heart:
        return HFIcons.heartRate;
    }
  }

  Color tintOf(BuildContext context) => HFColors.tintOf(context, lightTint, color);
}
