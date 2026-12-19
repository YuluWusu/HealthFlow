import 'package:flutter/material.dart';

import '../../../data/auth_scope.dart';
import '../../../data/nutrition_repository.dart';
import '../../../services/audio_service.dart';
import '../../../theme/app_theme.dart';
import '../models/meal_planner_constants.dart';
import '../screens/meal_plan_result_screen.dart';
import '../screens/meal_planner_wizard_screen.dart';

/// Thẻ nổi bật giới thiệu **Smart Meal Planner 12 bước** trên màn hình Dinh dưỡng.
class SmartMealPlannerPromoCard extends StatelessWidget {
  const SmartMealPlannerPromoCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final userId = context
        .dependOnInheritedWidgetOfExactType<AuthScope>()
        ?.notifier
        ?.currentUser
        ?.id;

    return ListenableBuilder(
      listenable: nutrition,
      builder: (context, _) {
        final savedProfile = nutrition.loadMealPlannerProfile(userId: userId);
        final hasSavedProfile = savedProfile != null;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            key: const ValueKey('smart_meal_planner_promo_card'),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF104F35),
                  AppTheme.primaryDark,
                  AppTheme.primary,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryDark.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned(
                    right: -26,
                    top: -28,
                    child: Container(
                      width: 128,
                      height: 128,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -34,
                    bottom: -44,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.2,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'THỰC ĐƠN THÔNG MINH',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '12 bước cá nhân hóa',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white.withValues(
                                            alpha: 0.88,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Thực đơn chuẩn gu & đi chợ gọn nhẹ',
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tự động xếp bữa theo thiết bị bếp, chế độ ăn, dị ứng, nguyên liệu sẵn có trong tủ lạnh và ngân sách tuần.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _PromoFeaturePill(
                              icon: Icons.kitchen_rounded,
                              label: 'Tận dụng tủ lạnh',
                            ),
                            _PromoFeaturePill(
                              icon: Icons.verified_user_rounded,
                              label: 'Lọc dị ứng 100%',
                            ),
                            _PromoFeaturePill(
                              icon: Icons.shopping_basket_rounded,
                              label: 'Bảng đi chợ VND',
                            ),
                          ],
                        ),
                        if (hasSavedProfile) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.bookmark_added_rounded,
                                  size: 16,
                                  color: Color(0xFFA7F3D0),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Hồ sơ hiện tại: ${savedProfile.adults} người lớn'
                                    '${savedProfile.children > 0 ? ', ${savedProfile.children} trẻ em' : ''}'
                                    ' · ${dietLabel(savedProfile.diet)}'
                                    ' · ${formatVnd(savedProfile.budgetVnd)}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFECFDF5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const ValueKey('smart_meal_planner_cta'),
                            onPressed: () {
                              AudioService().playTap();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => MealPlannerWizardScreen(
                                    initialProfile: savedProfile,
                                  ),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.primaryDark,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(
                              Icons.restaurant_menu_rounded,
                              size: 18,
                            ),
                            label: const Text('Lập thực đơn thông minh'),
                          ),
                        ),
                        if (hasSavedProfile) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                AudioService().playTap();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => MealPlanResultScreen(
                                      initialProfile: savedProfile,
                                    ),
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.12,
                                ),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              icon: const Icon(
                                Icons.calendar_view_week_rounded,
                                size: 17,
                              ),
                              label: const Text('Xem thực đơn hiện tại'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PromoFeaturePill extends StatelessWidget {
  const _PromoFeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFD1FAE5)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
