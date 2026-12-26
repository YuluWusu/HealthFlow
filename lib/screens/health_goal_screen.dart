// ignore_for_file: deprecated_member_use, unused_import

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../models/nutrition_goals.dart';
import '../models/user.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';

class HealthGoalScreen extends StatefulWidget {
  const HealthGoalScreen({super.key});

  @override
  State<HealthGoalScreen> createState() => _HealthGoalScreenState();
}

class _HealthGoalScreenState extends State<HealthGoalScreen> {
  bool _isEditing = false;

  late TextEditingController _heightController;
  late TextEditingController _weightController;
  late TextEditingController _goalController;
  String _selectedGoal = '';
  String _selectedActivity = 'light';

  late String _originalHeight;
  late String _originalWeight;
  late String _originalGoal;
  late String _originalSelectedGoal;
  late String _originalActivity;

  final List<String> _goals = ['Giảm cân', 'Giữ dáng', 'Tăng cân', 'Tăng cơ', 'Sống khỏe'];

  @override
  void initState() {
    super.initState();
    _heightController = TextEditingController();
    _weightController = TextEditingController();
    _goalController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isEditing) {
      final user = AuthScope.of(context).currentUser;
      if (user != null) {
        _originalHeight = user.heightCm.toStringAsFixed(0);
        _originalWeight = user.weightKg.toStringAsFixed(1);
        _originalGoal = user.dailyCalorieGoal.toString();
        _originalSelectedGoal = user.healthGoal;
        _originalActivity = user.activityLevel;

        _heightController.text = _originalHeight;
        _weightController.text = _originalWeight;
        _goalController.text = _originalGoal;
        _selectedGoal = _originalSelectedGoal;
        _selectedActivity = _originalActivity;
      }
    }
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _goalController.dispose();
    super.dispose();
  }

  void _applyRecommendedCalorie(User user) {
    final h = double.tryParse(_heightController.text.trim()) ?? user.heightCm;
    final w = double.tryParse(_weightController.text.trim()) ?? user.weightKg;
    final act = ActivityLevel.fromStoreName(_selectedActivity);
    final goal = _selectedGoal.isNotEmpty ? _selectedGoal : user.healthGoal;
    final recommended = suggestedCalorieGoal(
      mode: DietMode.fromHealthGoal(goal),
      weightKg: w,
      heightCm: h,
      gender: user.gender,
      age: user.age,
      activityMultiplier: act.multiplier,
    );
    setState(() => _goalController.text = '$recommended');
    _showMessage('Đã gợi ý $recommended kcal/ngày theo BMR & mức vận động.');
  }

  Future<void> _save() async {
    final height = double.tryParse(_heightController.text.trim());
    final weight = double.tryParse(_weightController.text.trim());
    final goal = int.tryParse(_goalController.text.trim());

    if (height == null || height < 100 || height > 250) {
      _showMessage('Chiều cao phải từ 100 đến 250 cm.');
      return;
    }
    if (weight == null || weight < 20 || weight > 300) {
      _showMessage('Cân nặng phải từ 20 đến 300 kg.');
      return;
    }
    if (goal == null || goal < 800 || goal > 6000) {
      _showMessage('Mục tiêu năng lượng hằng ngày phải từ 800 đến 6.000 kcal.');
      return;
    }

    final auth = AuthScope.of(context, listen: false);
    final app = AppScope.of(context);
    final prevUser = auth.currentUser;
    final bodyChanged = prevUser == null ||
        prevUser.heightCm != height ||
        prevUser.weightKg != weight;

    await auth.updateProfile(
      heightCm: height,
      weightKg: weight,
      dailyCalorieGoal: goal,
      healthGoal: _selectedGoal,
      activityLevel: _selectedActivity,
    );

    final updatedUser = auth.currentUser;
    if (bodyChanged && updatedUser != null) {
      await app.health.recalculateAllBmi(updatedUser.id, heightCm: height);
      await app.health.load(updatedUser.id, heightCm: height);
    }

    if (!mounted) return;
    setState(() {
      _isEditing = false;
      _originalHeight = _heightController.text.trim();
      _originalWeight = _weightController.text.trim();
      _originalGoal = _goalController.text.trim();
      _originalSelectedGoal = _selectedGoal;
      _originalActivity = _selectedActivity;
    });
    _showMessage('Đã cập nhật mục tiêu sức khỏe.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return LeaderThemeScope(
      child: Builder(
        builder: (context) => _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = AuthScope.of(context).currentUser;
    if (user == null) return const SizedBox();

    return PopScope(
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;

        final hasChanges = _isEditing &&
            (_heightController.text.trim() != _originalHeight ||
                _weightController.text.trim() != _originalWeight ||
                _goalController.text.trim() != _originalGoal ||
                _selectedGoal != _originalSelectedGoal ||
                _selectedActivity != _originalActivity);

        if (hasChanges) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Chưa lưu thay đổi'),
              content: const Text(
                'Bạn có những thay đổi chưa được lưu. Bạn có chắc chắn muốn thoát?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Ở lại'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Thoát'),
                ),
              ],
            ),
          );
          if (confirm == true) {
            setState(() {
              _isEditing = false;
              _heightController.text = _originalHeight;
              _weightController.text = _originalWeight;
              _goalController.text = _originalGoal;
              _selectedGoal = _originalSelectedGoal;
              _selectedActivity = _originalActivity;
            });
            if (context.mounted) Navigator.of(context).pop();
          }
        } else {
          setState(() => _isEditing = false);
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AdaptiveLayout.isLandscape(context)
            ? null
            : AppBar(
                title: const Text('Mục tiêu sức khỏe', style: TextStyle(fontWeight: FontWeight.bold)),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
        body: Builder(
          builder: (context) {
            final isLandscape = AdaptiveLayout.isLandscape(context);

            final formCard = AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    value: _goals.contains(_selectedGoal)
                        ? _selectedGoal
                        : _goals.first,
                    decoration: const InputDecoration(
                      labelText: 'Mục tiêu',
                      prefixIcon: Icon(Icons.flag_outlined, size: 20),
                    ),
                    items: _goals
                        .map(
                          (goal) => DropdownMenuItem(
                            value: goal,
                            child: Text(goal),
                          ),
                        )
                        .toList(),
                    onChanged: _isEditing
                        ? (value) {
                            if (value != null) {
                              setState(() => _selectedGoal = value);
                            }
                          }
                        : null,
                    disabledHint: Text(user.healthGoal),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedActivity,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Mức độ vận động',
                      prefixIcon: Icon(Icons.directions_run_rounded, size: 20),
                    ),
                    items: ActivityLevel.values
                        .map(
                          (lv) => DropdownMenuItem(
                            value: lv.storeName,
                            child: Text(lv.label),
                          ),
                        )
                        .toList(),
                    onChanged: _isEditing
                        ? (value) {
                            if (value != null) {
                              setState(() => _selectedActivity = value);
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _heightController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Chiều cao (cm)',
                      prefixIcon: Icon(Icons.height_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _weightController,
                    enabled: _isEditing,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Cân nặng (kg)',
                      prefixIcon: Icon(Icons.monitor_weight_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _goalController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Mục tiêu năng lượng (kcal/ngày)',
                      helperText: 'Giới hạn hợp lý: 800 – 6.000 kcal/ngày',
                      prefixIcon: Icon(
                        Icons.local_fire_department_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _applyRecommendedCalorie(user),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                        label: const Text('Gợi ý calo theo tuổi & vận động'),
                      ),
                    ),
                  ],
                ],
              ),
            );

            final actionButtons = _isEditing
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _isEditing = false;
                              _heightController.text =
                                  user.heightCm.toStringAsFixed(0);
                              _weightController.text =
                                  user.weightKg.toStringAsFixed(1);
                              _goalController.text =
                                  user.dailyCalorieGoal.toString();
                              _selectedGoal = user.healthGoal;
                              _selectedActivity = user.activityLevel;
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _save,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Lưu thay đổi'),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => setState(() => _isEditing = true),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Chỉnh sửa mục tiêu'),
                    ),
                  );

            if (isLandscape) {
              return SafeArea(
                child: AdaptiveTwoPane(
                  leftFlex: 4,
                  rightFlex: 7,
                  centerLeftVertically: false,
                  left: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const InlineLandscapeHeader(title: 'Mục tiêu sức khỏe'),
                      const SizedBox(height: 6),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.healthGoal,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${user.dailyCalorieGoal} kcal/ngày · BMI ${user.bmi.toStringAsFixed(1)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      actionButtons,
                    ],
                  ),
                  right: formCard,
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                formCard,
                const SizedBox(height: 24),
                actionButtons,
              ],
            );
          },
        ),
      ),
    );
  }
}
