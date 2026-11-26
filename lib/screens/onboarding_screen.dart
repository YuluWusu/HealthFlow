import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../models/nutrition_goals.dart';
import '../models/user.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../utils/health_assessor.dart';
import '../widgets/adaptive_layout.dart';

/// Màn hình thiết lập thông tin ban đầu cho người dùng mới sau khi đăng nhập lần đầu.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  bool _isSaving = false;

  final _heightController = TextEditingController(text: '165');
  final _weightController = TextEditingController(text: '55');
  final _calorieController = TextEditingController(text: '2000');

  DateTime _birthDate = DateTime(2002, 1, 1);
  String _selectedGoal = 'Giữ dáng';
  String _selectedGender = 'male';
  String _selectedActivity = 'light';
  bool _calorieTouched = false;
  String? _stepError;

  final List<String> _goals = [
    'Giảm cân',
    'Giữ dáng',
    'Tăng cơ',
    'Tăng cân',
    'Sống khỏe',
  ];

  static const int _totalSteps = 6;

  @override
  void dispose() {
    _pageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _calorieController.dispose();
    super.dispose();
  }

  int get _calculatedAge {
    final now = DateTime.now();
    var years = now.year - _birthDate.year;
    if (now.month < _birthDate.month ||
        (now.month == _birthDate.month && now.day < _birthDate.day)) {
      years--;
    }
    return years.clamp(10, 110);
  }

  String get _birthDateLabel {
    final d = _birthDate.day.toString().padLeft(2, '0');
    final m = _birthDate.month.toString().padLeft(2, '0');
    return '$d/$m/${_birthDate.year}';
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(now.year - 105, 1, 1),
      lastDate: DateTime(now.year - 10, 12, 31),
      helpText: 'Chọn ngày tháng năm sinh',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      AudioService().playTap();
      setState(() => _birthDate = picked);
    }
  }

  int _computeRecommendedCalories([String? goalOverride]) {
    final height = double.tryParse(_heightController.text.trim()) ?? 165;
    final weight = double.tryParse(_weightController.text.trim()) ?? 55;
    final activity = ActivityLevel.fromStoreName(_selectedActivity);
    final mode = DietMode.fromHealthGoal(goalOverride ?? _selectedGoal);
    return suggestedCalorieGoal(
      mode: mode,
      weightKg: weight,
      heightCm: height,
      gender: _selectedGender,
      age: _calculatedAge,
      activityMultiplier: activity.multiplier,
    );
  }

  String? _validateBodyMetrics() {
    final height = double.tryParse(_heightController.text.trim());
    final weight = double.tryParse(_weightController.text.trim());
    if (height == null || height < 100 || height > 250) {
      return 'Chiều cao phải nằm trong khoảng 100 – 250 cm.';
    }
    if (weight == null || weight < 20 || weight > 300) {
      return 'Cân nặng phải nằm trong khoảng 20 – 300 kg.';
    }
    return null;
  }

  String? _validateCalorieGoal() {
    final calorie = int.tryParse(_calorieController.text.trim());
    if (calorie == null || calorie < 800 || calorie > 6000) {
      return 'Lượng calo mục tiêu mỗi ngày phải nằm trong khoảng 800 – 6.000 kcal (không được quá thấp hoặc quá cao).';
    }
    return null;
  }

  void _nextStep() {
    setState(() => _stepError = null);

    if (_currentStep == 1) {
      final err = _validateBodyMetrics();
      if (err != null) {
        setState(() => _stepError = err);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
        return;
      }
    }

    if (_currentStep == 3) {
      final err = _validateCalorieGoal();
      if (err != null) {
        setState(() => _stepError = err);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
        return;
      }
    }

    if (_currentStep == 2 && !_calorieTouched) {
      _calorieController.text = '${_computeRecommendedCalories()}';
    }
    if (_currentStep == 3) {
      AudioService().playSuccess();
    } else {
      AudioService().playSlide();
    }

    if (_currentStep < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _saveAndContinue();
    }
  }

  void _prevStep() {
    AudioService().playSlide();
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _saveAndContinue() async {
    if (_isSaving) return;
    final bodyErr = _validateBodyMetrics();
    final calErr = _validateCalorieGoal();
    if (bodyErr != null || calErr != null) {
      final msg = bodyErr ?? calErr!;
      setState(() => _stepError = msg);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return;
    }

    setState(() => _isSaving = true);

    final auth = AuthScope.of(context, listen: false);
    final height = double.parse(_heightController.text.trim());
    final weight = double.parse(_weightController.text.trim());
    final calorie =
        (int.tryParse(_calorieController.text.trim()) ?? _computeRecommendedCalories())
            .clamp(800, 6000);

    try {
      await auth.updateProfile(
        heightCm: height,
        weightKg: weight,
        age: _calculatedAge,
        birthDate: _birthDate,
        activityLevel: _selectedActivity,
        dailyCalorieGoal: calorie,
        healthGoal: _selectedGoal,
        gender: _selectedGender,
        recordWeightMetric: true,
      );
      if (mounted) {
        AudioService().playSuccess();
        auth.completeOnboarding();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Có lỗi xảy ra: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = AdaptiveLayout.isLandscape(context);

    final progressHeader = _currentStep < 4
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (_currentStep > 0)
                    IconButton(
                      onPressed: _prevStep,
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    )
                  else
                    const SizedBox(width: 32),
                  Expanded(
                    child: Text(
                      'Bước ${_currentStep + 1} / 4',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 32),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_currentStep + 1) / 4,
                  minHeight: 6,
                  backgroundColor: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.primary,
                  ),
                ),
              ),
            ],
          )
        : null;

    final nextButton = SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _nextStep,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                _currentStep < 4
                    ? 'Tiếp tục'
                    : _currentStep == 4
                        ? 'Bắt đầu sử dụng'
                        : 'Tôi đã hiểu',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );

    final pagesView = PageView(
      controller: _pageController,
      onPageChanged: (index) => setState(() => _currentStep = index),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildWelcomePage(context),
        _buildHeightWeightPage(context),
        _buildGoalPage(context),
        _buildCaloriePage(context),
        _buildFinalWelcomePage(context),
        _buildTutorialPage(context),
      ],
    );

    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      body: SafeArea(
        child: isLandscape
            ? Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ?progressHeader,
                          const Spacer(),
                          Text(
                            'Thiết lập hồ sơ cá nhân',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Hoàn thành từng bước ở khung bên phải rồi bấm nút bên dưới.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                          const Spacer(),
                          nextButton,
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(child: pagesView),
                  ],
                ),
              )
            : Column(
                children: [
                  if (progressHeader != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                      child: progressHeader,
                    ),
                  Expanded(child: pagesView),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: nextButton,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildWelcomePage(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          Text(
            'Chào mừng bạn đến\nvới HealthFlow! 🎉',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryOf(context),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Bạn là ai?\nHãy chọn giới tính để HealthFlow\ncá nhân hóa gợi ý cho bạn nhé.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondaryOf(context),
              height: 1.6,
            ),
          ),
          const SizedBox(height: 40),
          Row(
            children: [
              Expanded(
                child: _buildGenderCard(
                  context: context,
                  gender: 'male',
                  label: 'Nam',
                  imagePath: 'assets/images/auth/male.jpg',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildGenderCard(
                  context: context,
                  gender: 'female',
                  label: 'Nữ',
                  imagePath: 'assets/images/auth/female.jpg',
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildGenderCard({
    required BuildContext context,
    required String gender,
    required String label,
    required String imagePath,
  }) {
    final isSelected = _selectedGender == gender;
    return GestureDetector(
      onTap: () {
        AudioService().playTap();
        setState(() => _selectedGender = gender);
      },
      child: AnimatedScale(
        scale: isSelected ? 1.05 : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected
                  ? AppTheme.primary
                  : AppTheme.borderColorOf(context),
              width: isSelected ? 3 : 1,
            ),
            boxShadow: [
              if (isSelected)
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
            ],
          ),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 110,
                height: 110,
                child: ClipOval(
                  child: Image.asset(imagePath, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.textPrimaryOf(context),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.primary,
                  size: 28,
                )
              else
                const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeightWeightPage(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/auth/step_body.jpg',
                width: 110,
                height: 110,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    color: AppTheme.tintOf(
                      context,
                      AppTheme.lightBlue,
                      AppTheme.blue,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.straighten_rounded,
                    size: 48,
                    color: AppTheme.blue,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'Thông số cơ thể',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Giúp chúng tôi tính toán chỉ số BMI, độ tuổi\nvà năng lượng phù hợp nhất với bạn',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: textSecondary,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 28),
          _buildBirthDateCard(context),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildInputCard(
                  context: context,
                  icon: Icons.height_rounded,
                  label: 'Chiều cao',
                  controller: _heightController,
                  hint: '165',
                  suffix: 'cm',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInputCard(
                  context: context,
                  icon: Icons.monitor_weight_outlined,
                  label: 'Cân nặng',
                  controller: _weightController,
                  hint: '55',
                  suffix: 'kg',
                  allowDecimal: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceOf(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderColorOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.directions_run_rounded,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Mức độ vận động hằng ngày',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedActivity,
                  isExpanded: true,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  items: ActivityLevel.values
                      .map(
                        (lv) => DropdownMenuItem(
                          value: lv.storeName,
                          child: Text(
                            '${lv.label} — ${lv.subtitle}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedActivity = val);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Builder(
            builder: (context) {
              final height =
                  double.tryParse(_heightController.text.trim()) ?? 0;
              final weight =
                  double.tryParse(_weightController.text.trim()) ?? 0;
              final bmi = HealthAssessor.calculateBmi(weight, height);
              if (bmi != null) {
                final status = HealthAssessor.bmi(bmi);
                Color bmiColor;
                switch (status.level) {
                  case HealthLevel.normal:
                    bmiColor = AppTheme.primary;
                  case HealthLevel.caution:
                    bmiColor = bmi < 18.5 ? AppTheme.blue : AppTheme.orange;
                  case HealthLevel.alert:
                    bmiColor = AppTheme.danger;
                  case HealthLevel.unknown:
                    bmiColor = textSecondary;
                }
                return Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: bmiColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: bmiColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          color: bmiColor, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'BMI: ${bmi.toStringAsFixed(1)} — ${status.label} (chuẩn WHO Châu Á)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: bmiColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildBirthDateCard(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Material(
      color: AppTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _pickBirthDate,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderColorOf(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.cake_outlined,
                  color: AppTheme.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ngày tháng năm sinh',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_birthDateLabel  ·  $_calculatedAge tuổi',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.calendar_month_rounded,
                color: AppTheme.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoalPage(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 40),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/auth/step_goal.jpg',
                width: 120,
                height: 120,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppTheme.tintOf(
                      context,
                      AppTheme.lightGreen,
                      AppTheme.primary,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.flag_rounded,
                    size: 50,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Mục tiêu của bạn',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Chọn mục tiêu sức khỏe mà bạn\nmuốn đạt được',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: textSecondary,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 28),
          ...List.generate(_goals.length, (index) {
            final goal = _goals[index];
            final isSelected = _selectedGoal == goal;
            final icons = [
              Icons.trending_down_rounded,
              Icons.balance_rounded,
              Icons.fitness_center_rounded,
              Icons.trending_up_rounded,
              Icons.favorite_rounded,
            ];
            final colors = [
              AppTheme.blue,
              AppTheme.primary,
              AppTheme.orange,
              AppTheme.pink,
              AppTheme.purple,
            ];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: isSelected
                    ? AppTheme.primary.withValues(alpha: 0.14)
                    : AppTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: () {
                    AudioService().playTap();
                    setState(() => _selectedGoal = goal);
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppTheme.primary
                            : AppTheme.borderColorOf(context),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: colors[index].withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            icons[index],
                            color: colors[index],
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            goal,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color:
                                  isSelected ? AppTheme.primary : textPrimary,
                            ),
                          ),
                        ),
                        if (isSelected)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.primary,
                            size: 22,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCaloriePage(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 40),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/auth/step_calorie.jpg',
                width: 120,
                height: 120,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppTheme.tintOf(
                      context,
                      AppTheme.lightOrange,
                      AppTheme.orange,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    size: 50,
                    color: AppTheme.orange,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Mục tiêu calo',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Đặt mức calo mục tiêu hàng ngày\nphù hợp với lối sống của bạn',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: textSecondary,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 36),
          _buildInputCard(
            context: context,
            icon: Icons.local_fire_department_rounded,
            label: 'Lượng calo mục tiêu mỗi ngày (800 – 6.000 kcal)',
            controller: _calorieController,
            hint: 'VD: 2000',
            suffix: 'kcal',
            maxDigits: 4,
          ),
          if (_stepError != null && _currentStep == 3) ...[
            const SizedBox(height: 10),
            Text(
              _stepError!,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.danger,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Gợi ý theo chỉ số cơ thể của bạn:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _CalorieSuggestion(
            label: 'Giảm cân',
            value: '${_computeRecommendedCalories('Giảm cân')}',
            icon: Icons.trending_down_rounded,
            color: AppTheme.blue,
            onTap: () {
              AudioService().playTap();
              _calorieTouched = true;
              setState(
                () => _calorieController.text =
                    '${_computeRecommendedCalories('Giảm cân')}',
              );
            },
          ),
          const SizedBox(height: 8),
          _CalorieSuggestion(
            label: 'Giữ dáng',
            value: '${_computeRecommendedCalories('Giữ dáng')}',
            icon: Icons.balance_rounded,
            color: AppTheme.primary,
            onTap: () {
              AudioService().playTap();
              _calorieTouched = true;
              setState(
                () => _calorieController.text =
                    '${_computeRecommendedCalories('Giữ dáng')}',
              );
            },
          ),
          const SizedBox(height: 8),
          _CalorieSuggestion(
            label: 'Tăng cân / Tăng cơ',
            value: '${_computeRecommendedCalories('Tăng cân')}',
            icon: Icons.trending_up_rounded,
            color: AppTheme.orange,
            onTap: () {
              AudioService().playTap();
              _calorieTouched = true;
              setState(
                () => _calorieController.text =
                    '${_computeRecommendedCalories('Tăng cân')}',
              );
            },
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.tintOf(
                context,
                AppTheme.lightGreen,
                AppTheme.primary,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: AppTheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bạn có thể thay đổi mục tiêu bất cứ lúc nào trong phần Cài đặt.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinalWelcomePage(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Image.asset(
              'assets/images/auth/step_welcome_final.jpg',
              width: 180,
              height: 180,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: const Icon(
                  Icons.celebration_rounded,
                  size: 80,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
          Text(
            'Hồ sơ đã hoàn tất!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Cảm ơn bạn đã cung cấp thông tin.\nHealthFlow đã sẵn sàng đồng hành cùng bạn trên con đường chinh phục sức khỏe.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              color: AppTheme.textSecondaryOf(context),
              height: 1.6,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildTutorialPage(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          Text(
            'Hướng dẫn cơ bản',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 32),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset(
              'assets/images/auth/step_tutorial.jpg',
              width: double.infinity,
              height: 240,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: double.infinity,
                height: 240,
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightBlue,
                    AppTheme.blue,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.explore_rounded,
                  size: 80,
                  color: AppTheme.blue,
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Text(
            '• Trang Chủ: Xem tổng quan calo và hoạt động.\n'
            '• Sức Khỏe: Theo dõi cân nặng & các chỉ số.\n'
            '• Dinh Dưỡng: Quản lý bữa ăn trong ngày.\n'
            '• Tập Luyện: Các bài tập rèn luyện thể chất.',
            style: TextStyle(
              fontSize: 14.5,
              color: AppTheme.textSecondaryOf(context),
              height: 1.8,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildInputCard({
    required BuildContext context,
    required IconData icon,
    required String label,
    required TextEditingController controller,
    required String hint,
    required String suffix,
    bool allowDecimal = false,
    int maxDigits = 5,
  }) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            keyboardType:
                TextInputType.numberWithOptions(decimal: allowDecimal),
            inputFormatters: [
              LengthLimitingTextInputFormatter(maxDigits),
              if (!allowDecimal)
                FilteringTextInputFormatter.digitsOnly
              else
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
            ],
            onChanged: (_) => setState(() => _stepError = null),
            decoration: InputDecoration(
              hintText: hint,
              suffixText: suffix,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppTheme.borderColorOf(context)),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalorieSuggestion extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CalorieSuggestion({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
              Text(
                '$value kcal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
