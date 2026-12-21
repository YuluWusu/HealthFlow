import 'dart:math' as math;

import '../data/nutrition_repository.dart';
import '../models/nutrition_goals.dart';
import '../models/user.dart';
import '../utils/health_assessor.dart';

/// Kế hoạch mục tiêu liên thông tự động tính từ Thể trạng (BMI, TDEE, tuổi,
/// giới tính, vận động) × Nhu cầu cá nhân × Ràng buộc sức khỏe.
class AdaptivePlan {
  const AdaptivePlan({
    required this.userGoal,
    required this.weightKg,
    required this.bmi,
    required this.bmiLabel,
    required this.bmr,
    required this.tdee,
    required this.recommendedCalorieGoal,
    required this.energyDeltaKcal,
    required this.dietMode,
    required this.macros,
    required this.baseWaterMl,
    required this.recommendedWorkoutMinutesPerDay,
    required this.recommendedDailyBurnKcal,
    required this.recommendedSessionsPerWeek,
    required this.workoutFocus,
    required this.adaptiveExplanation,
  });

  final String userGoal;
  final double weightKg;
  final double bmi;
  final String bmiLabel;
  final int bmr;
  final int tdee;
  final int recommendedCalorieGoal;
  final int energyDeltaKcal;
  final DietMode dietMode;
  final MacroTargets macros;
  final int baseWaterMl;
  final int recommendedWorkoutMinutesPerDay;
  final int recommendedDailyBurnKcal;
  final int recommendedSessionsPerWeek;
  final String workoutFocus;
  final String adaptiveExplanation;

  bool get isDeficit => energyDeltaKcal < -50;
  bool get isSurplus => energyDeltaKcal > 50;
}

/// Bộ tính mục tiêu tuần hoàn thích ứng: khi người dùng đổi cân nặng, chiều cao,
/// mức độ vận động hoặc nhu cầu tập luyện, toàn bộ Calo – Macro – Nước – Bài tập
/// được cập nhật đồng bộ mà không cần chỉnh tay từng module.
class AdaptiveGoalEngine {
  const AdaptiveGoalEngine._();

  static const List<String> supportedGoals = [
    'Giảm cân',
    'Giữ dáng',
    'Tăng cơ',
    'Tăng cân',
    'Sống khỏe',
  ];

  static AdaptivePlan compute(
    User user, {
    String? overrideGoal,
    double? overrideWeightKg,
    double? overrideHeightCm,
    String? overrideActivityLevel,
    HealthStatus? bloodPressureStatus,
    HealthStatus? bloodGlucoseStatus,
  }) {
    final goal = (overrideGoal ?? user.healthGoal).trim().isEmpty
        ? 'Giữ dáng'
        : (overrideGoal ?? user.healthGoal).trim();
    final weight = (overrideWeightKg ?? user.weightKg).clamp(25.0, 250.0);
    final height = (overrideHeightCm ?? user.heightCm).clamp(110.0, 230.0);
    final activity = ActivityLevel.fromStoreName(
      overrideActivityLevel ?? user.activityLevel,
    );
    final age = user.age.clamp(10, 110);

    final bmi = HealthAssessor.calculateBmi(weight, height) ?? 21.0;
    final bmiStatus = HealthAssessor.bmi(bmi);
    final bmiRounded = (bmi * 10).round() / 10;

    final base = 10 * weight + 6.25 * height - 5 * age;
    final bmr = math.max(
      900,
      (user.gender == 'female' ? base - 161 : base + 5).round(),
    );
    final tdee = estimateMaintenanceKcal(
      weightKg: weight,
      heightCm: height,
      gender: user.gender,
      age: age,
      activityMultiplier: activity.multiplier,
    );

    final isOverweight = bmiRounded >= 23.0;
    final isObese = bmiRounded >= 25.0;
    final isUnderweight = bmiRounded < 18.5;

    final int rawDelta;
    final DietMode dietMode;
    final int minutes;
    final int sessions;
    final int burnKcal;
    final String focus;
    final String explanation;

    if (goal == 'Giảm cân') {
      if (isUnderweight) {
        rawDelta = 0;
        dietMode = DietMode.maintain;
        minutes = 25;
        sessions = 3;
        burnKcal = 150;
        focus = 'Vận động nhẹ & giữ sức bền';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} đang thiếu cân nên hệ thống giữ nguyên mức duy trì ($tdee kcal) thay vì cắt calo sâu, đảm bảo an toàn sức khỏe.';
      } else if (isObese) {
        rawDelta = -450;
        dietMode = DietMode.loseWeight;
        minutes = 45;
        sessions = 5;
        burnKcal = 360;
        focus = 'Đốt mỡ + kháng lực giữ cơ';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} kèm mục tiêu Giảm cân: thâm hụt ~450 kcal/ngày, ưu tiên đạm cao no lâu và tập phối hợp đi bộ nhanh + kháng lực.';
      } else if (isOverweight) {
        rawDelta = -350;
        dietMode = DietMode.loseWeight;
        minutes = 40;
        sessions = 5;
        burnKcal = 320;
        focus = 'Cardio vừa + toàn thân';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} kèm mục tiêu Giảm cân: giảm nhẹ ~350 kcal/ngày để hạ mỡ ổn định, kết hợp 5 buổi vận động vừa mỗi tuần.';
      } else {
        rawDelta = -250;
        dietMode = DietMode.loseWeight;
        minutes = 35;
        sessions = 4;
        burnKcal = 260;
        focus = 'Siết mỡ nhẹ & săn chắc';
        explanation =
            'Cân nặng hiện ở mức cân đối (BMI ${bmiRounded.toStringAsFixed(1)}): chỉ cần thâm hụt ~250 kcal/ngày và tập đều 4 buổi/tuần để siết dáng an toàn.';
      }
    } else if (goal == 'Tăng cơ') {
      if (isOverweight) {
        rawDelta = isObese ? -250 : -150;
        dietMode = DietMode.loseWeight;
        minutes = 45;
        sessions = 5;
        burnKcal = 310;
        focus = 'Tái cấu trúc cơ thể (Giảm mỡ · Giữ cơ)';
        explanation =
            'Bạn muốn Tăng cơ ở BMI ${bmiRounded.toStringAsFixed(1)}: hệ thống áp dụng tái cấu trúc (thâm hụt nhẹ ${rawDelta.abs()} kcal, đạm 30%) để vừa giảm mỡ vừa phát triển cơ bắp.';
      } else if (isUnderweight) {
        rawDelta = 300;
        dietMode = DietMode.gainMuscle;
        minutes = 35;
        sessions = 4;
        burnKcal = 190;
        focus = 'Kháng lực nền tảng · Hạn chế cardio dài';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} muốn Tăng cơ: ưu tiên dư +300 kcal giàu đạm và tinh bột, tập kháng lực trọng lượng cơ thể vừa phải để cơ phát triển tối ưu.';
      } else {
        rawDelta = 200;
        dietMode = DietMode.gainMuscle;
        minutes = 45;
        sessions = 4;
        burnKcal = 250;
        focus = 'Kháng lực tiến triển & Kỹ năng';
        explanation =
            'Thể trạng cân đối (BMI ${bmiRounded.toStringAsFixed(1)}) phù hợp dư nhẹ +200 kcal với 30% đạm để tăng cơ nạc, hạn chế tích mỡ.';
      }
    } else if (goal == 'Tăng cân') {
      if (isOverweight) {
        rawDelta = 0;
        dietMode = DietMode.maintain;
        minutes = 35;
        sessions = 4;
        burnKcal = 230;
        focus = 'Tăng thể lực & cân bằng vóc dáng';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} đã trên ngưỡng chuẩn nên hệ thống giữ ở mức duy trì ($tdee kcal) và ưu tiên tăng sức mạnh cơ bắp lành mạnh.';
      } else {
        rawDelta = isUnderweight ? 350 : 250;
        dietMode = DietMode.gainWeight;
        minutes = 30;
        sessions = 3;
        burnKcal = 170;
        focus = 'Sức mạnh nhẹ & kích thích ăn ngon';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} với mục tiêu Tăng cân: bổ sung +$rawDelta kcal/ngày giàu tinh bột tốt & đạm, tập vừa sức để không tiêu hao quá nhiều calo.';
      }
    } else if (goal == 'Sống khỏe') {
      if (isOverweight) {
        rawDelta = -150;
        dietMode = DietMode.eatClean;
        minutes = 30;
        sessions = 4;
        burnKcal = 230;
        focus = 'Đi bộ nhanh, giãn cơ & ăn sạch';
        explanation =
            'Mục tiêu Sống khỏe ở BMI ${bmiRounded.toStringAsFixed(1)}: ưu tiên Eat Clean, giảm nhẹ 150 kcal/ngày và vận động đều đặn bảo vệ tim mạch.';
      } else if (isUnderweight) {
        rawDelta = 200;
        dietMode = DietMode.maintain;
        minutes = 25;
        sessions = 3;
        burnKcal = 150;
        focus = 'Dẻo dai, hít thở & phục hồi';
        explanation =
            'Mục tiêu Sống khỏe ở BMI ${bmiRounded.toStringAsFixed(1)}: tăng nhẹ +200 kcal đủ chất để cải thiện đề kháng và giấc ngủ.';
      } else {
        rawDelta = 0;
        dietMode = DietMode.eatClean;
        minutes = 30;
        sessions = 4;
        burnKcal = 210;
        focus = 'Sức bền nhẹ & cân bằng mỗi ngày';
        explanation =
            'Thể trạng tốt (BMI ${bmiRounded.toStringAsFixed(1)}): duy trì mức calo $tdee kcal theo chế độ cân bằng ít đường, ít mặn và vận động đều 30 phút/ngày.';
      }
    } else {
      // Giữ dáng (mặc định)
      if (isOverweight) {
        rawDelta = -150;
        dietMode = DietMode.eatClean;
        minutes = 35;
        sessions = 4;
        burnKcal = 240;
        focus = 'Vận động đều & ổn định vóc dáng';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)}: điều chỉnh nhẹ -150 kcal/ngày kết hợp vận động đều để đưa cân nặng về vùng cân đối tự nhiên.';
      } else if (isUnderweight) {
        rawDelta = 150;
        dietMode = DietMode.maintain;
        minutes = 30;
        sessions = 3;
        burnKcal = 160;
        focus = 'Duy trì linh hoạt & đủ năng lượng';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)}: bổ sung nhẹ +150 kcal/ngày để giữ thể trạng dẻo dai và năng lượng ổn định.';
      } else {
        rawDelta = 0;
        dietMode = DietMode.maintain;
        minutes = 30;
        sessions = 4;
        burnKcal = 220;
        focus = 'Cân bằng sức bền & vóc dáng';
        explanation =
            'BMI ${bmiRounded.toStringAsFixed(1)} ở ngưỡng chuẩn: nạp đúng mức duy trì ($tdee kcal) và vận động đều 4 buổi/tuần.';
      }
    }

    final clampedGoal = (((tdee + rawDelta) / 50).round() * 50)
        .clamp(1200, 4500)
        .toInt();
    final actualDelta = clampedGoal - tdee;
    final macros = resolveMacroTargets(
      calorieGoal: clampedGoal,
      mode: dietMode,
    );
    final waterMl = NutritionRepository.waterGoalFor(weight);

    final effectiveFocus = (bloodPressureStatus != null &&
            (bloodPressureStatus.level == HealthLevel.caution ||
                bloodPressureStatus.level == HealthLevel.alert))
        ? 'Cường độ vừa, đều nhịp (an toàn huyết áp)'
        : focus;

    final healthNote = (bloodGlucoseStatus != null &&
            (bloodGlucoseStatus.level == HealthLevel.caution ||
                bloodGlucoseStatus.level == HealthLevel.alert))
        ? ' Đồng thời ưu tiên thực phẩm ít đường, giàu chất xơ.'
        : '';

    return AdaptivePlan(
      userGoal: goal,
      weightKg: weight,
      bmi: bmiRounded,
      bmiLabel: bmiStatus.label,
      bmr: bmr,
      tdee: tdee,
      recommendedCalorieGoal: clampedGoal,
      energyDeltaKcal: actualDelta,
      dietMode: dietMode,
      macros: macros,
      baseWaterMl: waterMl,
      recommendedWorkoutMinutesPerDay: minutes,
      recommendedDailyBurnKcal: burnKcal,
      recommendedSessionsPerWeek: sessions,
      workoutFocus: effectiveFocus,
      adaptiveExplanation: '$explanation$healthNote',
    );
  }
}
