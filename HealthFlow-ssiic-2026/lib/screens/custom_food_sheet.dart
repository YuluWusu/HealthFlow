import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../models/nutrition.dart';
import '../theme/app_theme.dart';

/// Mở form tạo/sửa món ăn tự do (hỗ trợ cả món 0 kcal như Coca Zero,
/// cơm sườn tự nấu, phở tự nấu... kèm công cụ ước lượng calo thông minh).
Future<FoodItem?> showCustomFoodSheet(
  BuildContext context, {
  String initialName = '',
  MealSlot? targetSlot,
  FoodItem? editingFood,
}) {
  return showModalBottomSheet<FoodItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CustomFoodSheet(
      initialName: initialName,
      targetSlot: targetSlot,
      editingFood: editingFood,
    ),
  );
}

class _CustomFoodSheet extends StatefulWidget {
  const _CustomFoodSheet({
    this.initialName = '',
    this.targetSlot,
    this.editingFood,
  });

  final String initialName;
  final MealSlot? targetSlot;
  final FoodItem? editingFood;

  @override
  State<_CustomFoodSheet> createState() => _CustomFoodSheetState();
}

class _CustomFoodSheetState extends State<_CustomFoodSheet> {
  late final TextEditingController _name;
  late final TextEditingController _serving;
  late final TextEditingController _calories;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late final TextEditingController _sugar;
  late final TextEditingController _fiber;
  late final TextEditingController _sodium;

  late FoodCategory _category;
  String _cookingStyle = 'normal';
  String _portionSize = 'medium';
  String? _estimateReason;
  String? _error;
  bool _showDetails = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editingFood;
    _name = TextEditingController(text: e?.name ?? widget.initialName);
    _serving = TextEditingController(text: e?.servingLabel ?? '1 phần');
    _calories = TextEditingController(text: e != null ? '${e.calories}' : '');
    _protein = TextEditingController(
      text: e != null && e.protein > 0 ? e.protein.toStringAsFixed(1) : '',
    );
    _carbs = TextEditingController(
      text: e != null && e.carbs > 0 ? e.carbs.toStringAsFixed(1) : '',
    );
    _fat = TextEditingController(
      text: e != null && e.fat > 0 ? e.fat.toStringAsFixed(1) : '',
    );
    _sugar = TextEditingController(
      text: e != null && e.sugar > 0 ? e.sugar.toStringAsFixed(1) : '',
    );
    _fiber = TextEditingController(
      text: e != null && e.fiber > 0 ? e.fiber.toStringAsFixed(1) : '',
    );
    _sodium = TextEditingController(
      text: e != null && e.sodium > 0 ? e.sodium.toStringAsFixed(0) : '',
    );
    _category = e?.category ?? FoodCategory.vietnamese;
  }

  @override
  void dispose() {
    _name.dispose();
    _serving.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _sugar.dispose();
    _fiber.dispose();
    _sodium.dispose();
    super.dispose();
  }

  double _d(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  void _runEstimate() {
    final nutrition = AppScope.of(context, listen: false).nutrition;
    final est = nutrition.estimateCustomFood(
      name: _name.text.trim().isEmpty ? _category.label : _name.text.trim(),
      category: _category,
      cookingStyle: _cookingStyle,
      portionSize: _portionSize,
    );
    setState(() {
      _calories.text = '${est.calories}';
      _protein.text = est.protein > 0 ? est.protein.toStringAsFixed(1) : '0';
      _carbs.text = est.carbs > 0 ? est.carbs.toStringAsFixed(1) : '0';
      _fat.text = est.fat > 0 ? est.fat.toStringAsFixed(1) : '0';
      _estimateReason = est.reason;
      _error = null;
    });
  }

  Future<void> _save({required bool alsoLogToMeal}) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Vui lòng nhập tên món ăn hoặc đồ uống.');
      return;
    }
    final kcalText = _calories.text.trim();
    final kcal = int.tryParse(kcalText);
    if (kcal == null || kcal < 0) {
      setState(() => _error = 'Nhập số calo hợp lệ (từ 0 kcal trở lên).');
      return;
    }
    if (_category != FoodCategory.drink && kcal < 15) {
      setState(
        () => _error =
            'Món ăn phải có ít nhất 15 kcal/khẩu phần (chỉ đồ uống không đường mới có 0 kcal).',
      );
      return;
    }
    if (kcal > 5000) {
      setState(
        () => _error =
            'Lượng calo của 1 khẩu phần không được vượt quá 5.000 kcal.',
      );
      return;
    }

    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final nutrition = AppScope.of(context, listen: false).nutrition;

    setState(() {
      _saving = true;
      _error = null;
    });

    final food = await nutrition.saveCustomFood(
      userId: user.id,
      name: name,
      category: _category,
      calories: kcal,
      servingLabel: _serving.text,
      protein: _d(_protein),
      carbs: _d(_carbs),
      fat: _d(_fat),
      sugar: _d(_sugar),
      fiber: _d(_fiber),
      sodium: _d(_sodium),
      id: widget.editingFood?.id,
    );

    if (alsoLogToMeal && widget.targetSlot != null) {
      await nutrition.addFood(
        userId: user.id,
        food: food,
        slot: widget.targetSlot!,
        calorieGoal: user.dailyCalorieGoal,
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop(food);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.editingFood != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isEditing ? 'Chỉnh sửa món của tôi' : 'Tự tạo món ăn / đồ uống',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tự thêm món chưa có trong dữ liệu (VD: Cơm sườn tự nấu, Coca Zero 0 kcal...). Lưu 1 lần, dùng mọi lúc.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Tên món ăn / đồ uống *',
                  hintText: 'VD: Cơm sườn tự nấu, Coca Zero...',
                  prefixIcon: Icon(Icons.restaurant_menu_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<FoodCategory>(
                      value: _category,
                      decoration: const InputDecoration(
                        labelText: 'Nhóm món',
                        isDense: true,
                      ),
                      items: FoodCategory.values
                          .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _serving,
                      decoration: const InputDecoration(
                        labelText: 'Khẩu phần',
                        hintText: '1 đĩa / 1 lon',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Công cụ ước lượng thông minh khi người dùng không biết calo
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.lightGreen.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            size: 18, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Chưa rõ số calo? Ước lượng nhanh',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: _runEstimate,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Ước lượng'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _MiniChoice(
                          label: 'Nhỏ',
                          selected: _portionSize == 'small',
                          onTap: () => setState(() => _portionSize = 'small'),
                        ),
                        _MiniChoice(
                          label: 'Vừa',
                          selected: _portionSize == 'medium',
                          onTap: () => setState(() => _portionSize = 'medium'),
                        ),
                        _MiniChoice(
                          label: 'Lớn',
                          selected: _portionSize == 'large',
                          onTap: () => setState(() => _portionSize = 'large'),
                        ),
                        const SizedBox(width: 4),
                        _MiniChoice(
                          label: 'Luộc/Nước',
                          selected: _cookingStyle == 'light',
                          onTap: () => setState(() => _cookingStyle = 'light'),
                        ),
                        _MiniChoice(
                          label: 'Thông thường',
                          selected: _cookingStyle == 'normal',
                          onTap: () => setState(() => _cookingStyle = 'normal'),
                        ),
                        _MiniChoice(
                          label: 'Xào/Kho',
                          selected: _cookingStyle == 'stir_fry',
                          onTap: () => setState(() => _cookingStyle = 'stir_fry'),
                        ),
                        _MiniChoice(
                          label: 'Chiên/Rán',
                          selected: _cookingStyle == 'fried',
                          onTap: () => setState(() => _cookingStyle = 'fried'),
                        ),
                      ],
                    ),
                    if (_estimateReason != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _estimateReason!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _calories,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(
                  labelText: 'Năng lượng (kcal) *',
                  hintText: 'Món ăn: 15 – 5.000 kcal (Đồ uống 0 đường: 0 kcal)',
                  suffixText: 'kcal',
                  prefixIcon: Icon(Icons.local_fire_department_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final v in [0, 150, 350, 500, 650])
                    ActionChip(
                      label: Text('$v kcal'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _calories.text = '$v';
                        _error = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => setState(() => _showDetails = !_showDetails),
                icon: Icon(
                  _showDetails
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                ),
                label: Text(
                  _showDetails
                      ? 'Ẩn chi tiết dinh dưỡng'
                      : 'Nhập thêm Đạm / Carb / Béo / Đường (tùy chọn)',
                ),
              ),
              if (_showDetails) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _numField('Đạm (g)', _protein)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField('Carb (g)', _carbs)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField('Béo (g)', _fat)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _numField('Đường (g)', _sugar)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField('Xơ (g)', _fiber)),
                    const SizedBox(width: 8),
                    Expanded(child: _numField('Natri (mg)', _sodium)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Nếu bỏ trống Đạm/Carb/Béo, hệ thống tự ước lượng cân đối theo số calo.',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.danger, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 16),
              if (widget.targetSlot != null && !isEditing)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => _save(alsoLogToMeal: false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Chỉ lưu món'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _saving ? null : () => _save(alsoLogToMeal: true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text('Lưu & Thêm vào ${widget.targetSlot!.label}'),
                      ),
                    ),
                  ],
                )
              else
                ElevatedButton(
                  onPressed: _saving ? null : () => _save(alsoLogToMeal: false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(isEditing ? 'Cập nhật món' : 'Lưu vào Món của tôi'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField(String label, TextEditingController ctrl) => TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(labelText: label, isDense: true),
      );
}

class _MiniChoice extends StatelessWidget {
  const _MiniChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : Colors.black.withValues(alpha: 0.1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
