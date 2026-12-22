import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../design_system/design_system.dart';
import '../models/nutrition.dart';
import '../theme/app_theme.dart';
import 'food_groups_screen.dart';

/// Món vừa tạo; [addNow] = người dùng bấm "Lưu & thêm vào bữa".
class CreatedFood {
  const CreatedFood(this.food, this.addNow);

  final FoodItem food;
  final bool addNow;
}

/// Bảng "Tạo món mới": chọn đồ ăn hay đồ uống, nhập dinh dưỡng, chọn danh mục.
///
/// - Đồ uống: nhập dung tích (ml), mỗi lần thêm sẽ cộng ml đó vào nước uống.
/// - Đồ ăn: chọn một hoặc nhiều danh mục (Cơm, Phở...) để sau này lọc ra.
Future<CreatedFood?> showCreateFoodSheet(
  BuildContext context,
  NutritionRepository nutrition, {
  String initialName = '',
  MealSlot slot = MealSlot.breakfast,
}) {
  return showModalBottomSheet<CreatedFood>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CreateFoodSheet(nutrition: nutrition, initialName: initialName, slot: slot),
  );
}

/// Ước lượng calo thô theo cỡ phần và cách chế biến, làm tròn 10 kcal.
/// shortcut: số liệu tham khảo cho món chưa rõ calo, thay bằng bảng dinh dưỡng thật khi có.
int estimateKcal(int size, int cook) {
  const base = [200, 350, 550];
  const factor = [0.8, 1.0, 1.15, 1.35];
  return (base[size] * factor[cook] / 10).round() * 10;
}

class _CreateFoodSheet extends StatefulWidget {
  const _CreateFoodSheet({required this.nutrition, required this.initialName, required this.slot});

  final NutritionRepository nutrition;
  final String initialName;
  final MealSlot slot;

  @override
  State<_CreateFoodSheet> createState() => _CreateFoodSheetState();
}

class _CreateFoodSheetState extends State<_CreateFoodSheet> {
  static const _sizes = ['Nhỏ', 'Vừa', 'Lớn'];
  static const _cooks = ['Luộc/Nước', 'Thông thường', 'Xào/Kho', 'Chiên/Rán'];
  static const _kcalQuick = [0, 150, 350, 500, 650];
  static const _mlQuick = [200, 250, 330, 500];

  late final _name = TextEditingController(text: widget.initialName);
  final _serving = TextEditingController(text: '1 phần');
  final _ml = TextEditingController(text: '250');
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _sugar = TextEditingController();

  bool _drink = false;
  FoodCategory _category = FoodCategory.vietnamese;
  final Set<String> _groupIds = {};
  int _size = 1;
  int _cook = 1;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _serving, _ml, _kcal, _protein, _carbs, _fat, _sugar]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  Future<void> _addGroup() async {
    final name = await askGroupName(context);
    if (name == null) return;
    final g = await widget.nutrition.addGroup(name);
    if (mounted) setState(() => _groupIds.add(g.id));
  }

  Future<void> _save(bool addNow) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    final name = _name.text.trim();
    final kcal = int.tryParse(_kcal.text.trim());
    final ml = int.tryParse(_ml.text.trim()) ?? 0;
    String? error;
    if (user == null) {
      error = 'Chưa đăng nhập.';
    } else if (name.isEmpty) {
      error = 'Nhập tên món.';
    } else if (kcal == null || kcal < 0 || kcal > NutritionRepository.maxCustomFoodKcal) {
      error = 'Năng lượng từ 0 đến ${NutritionRepository.maxCustomFoodKcal} kcal.';
    } else if (_drink && (ml < 1 || ml > 3000)) {
      error = 'Dung tích từ 1 đến 3000 ml.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final food = await widget.nutrition.saveCustomFood(
      userId: user!.id,
      name: name,
      isDrink: _drink,
      calories: kcal!,
      drinkMl: ml,
      servingLabel: _serving.text.trim().isEmpty ? '1 phần' : _serving.text.trim(),
      category: _category,
      protein: _num(_protein),
      carbs: _num(_carbs),
      fat: _num(_fat),
      sugar: _num(_sugar),
      groupIds: _groupIds,
    );
    if (mounted) Navigator.of(context).pop(CreatedFood(food, addNow));
  }

  Widget _field(TextEditingController c, String label, {bool digits = false, String? suffix}) {
    return TextField(
      controller: c,
      keyboardType: digits ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: digits ? [FilteringTextInputFormatter.digitsOnly] : null,
      decoration: InputDecoration(labelText: label, suffixText: suffix),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.nutrition.groups;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tạo món mới', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              'Lưu một lần, dùng mọi lúc. Chọn đồ ăn hay đồ uống trước.',
              style: TextStyle(
                fontSize: 12.5,
                color: HFColors.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Đồ ăn'),
                  avatar: const Icon(Icons.restaurant_rounded, size: 18),
                  selected: !_drink,
                  onSelected: (_) => setState(() => _drink = false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Đồ uống'),
                  avatar: const Icon(Icons.local_drink_rounded, size: 18),
                  selected: _drink,
                  onSelected: (_) => setState(() => _drink = true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _drink ? 'Tên đồ uống *' : 'Tên món ăn *',
              ),
            ),
            const SizedBox(height: 12),
            if (_drink) ...[
              _field(_ml, 'Dung tích 1 phần *', digits: true, suffix: 'ml'),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [
                for (final v in _mlQuick)
                  ActionChip(label: Text('$v ml'), onPressed: () => setState(() => _ml.text = '$v')),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Mỗi lần thêm 1 phần sẽ tự cộng đúng số ml này vào lượng nước uống trong ngày.',
                  style: TextStyle(
                    fontSize: 12,
                    color: HFColors.textSecondaryOf(context),
                  ),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<FoodCategory>(
                      value: _category,
                      decoration: const InputDecoration(labelText: 'Nhóm món'),
                      items: [
                        for (final c in FoodCategory.values)
                          if (c != FoodCategory.drink) DropdownMenuItem(value: c, child: Text(c.label)),
                      ],
                      onChanged: (v) => setState(() => _category = v ?? _category),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: _serving, decoration: const InputDecoration(labelText: 'Khẩu phần'))),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Danh mục (chọn nhiều)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final g in groups)
                  FilterChip(
                    label: Text(g.name),
                    selected: _groupIds.contains(g.id),
                    selectedColor: HFColors.isDark(context)
                        ? HFColors.primary.withValues(alpha: 0.28)
                        : AppTheme.lightGreen,
                    checkmarkColor: HFColors.primaryOf(context),
                    onSelected: (v) => setState(() => v ? _groupIds.add(g.id) : _groupIds.remove(g.id)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Danh mục mới'),
                  onPressed: _addGroup,
                ),
              ]),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HFColors.isDark(context)
                    ? HFColors.darkSurfaceElevated
                    : AppTheme.lightGreen,
                borderRadius: BorderRadius.circular(14),
                border: HFColors.isDark(context)
                    ? Border.all(color: HFColors.darkBorder)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chưa rõ calo? Ước lượng nhanh',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: HFColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, children: [
                    for (var i = 0; i < _sizes.length; i++)
                      ChoiceChip(label: Text(_sizes[i]), selected: _size == i, onSelected: (_) => setState(() => _size = i)),
                  ]),
                  Wrap(spacing: 6, children: [
                    for (var i = 0; i < _cooks.length; i++)
                      ChoiceChip(label: Text(_cooks[i]), selected: _cook == i, onSelected: (_) => setState(() => _cook = i)),
                  ]),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => _kcal.text = '${estimateKcal(_size, _cook)}'),
                      child: const Text('Ước lượng'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _field(_kcal, 'Năng lượng (kcal) *', digits: true, suffix: 'kcal'),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final v in _kcalQuick)
                ActionChip(label: Text('$v kcal'), onPressed: () => setState(() => _kcal.text = '$v')),
            ]),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              title: const Text('Nhập thêm Đạm / Carb / Béo / Đường (tùy chọn)', style: TextStyle(fontSize: 13)),
              children: [
                Row(children: [
                  Expanded(child: _field(_protein, 'Đạm (g)')),
                  const SizedBox(width: 8),
                  Expanded(child: _field(_carbs, 'Carb (g)')),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: _field(_fat, 'Béo (g)')),
                  const SizedBox(width: 8),
                  Expanded(child: _field(_sugar, 'Đường (g)')),
                ]),
                const SizedBox(height: 8),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 12.5)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => _save(false), child: const Text('Chỉ lưu món')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
                    onPressed: () => _save(true),
                    child: Text('Lưu & thêm vào ${widget.slot.label.toLowerCase()}'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
