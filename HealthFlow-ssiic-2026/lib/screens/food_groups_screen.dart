import 'package:flutter/material.dart';

import '../data/nutrition_repository.dart';
import '../models/food_group.dart';
import '../theme/app_theme.dart';
import 'add_food_screen.dart';

/// Hỏi tên danh mục mới. Trả `null` nếu hủy hoặc để trống.
Future<String?> askGroupName(BuildContext context) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const _AskGroupNameDialog(),
  );
  final clean = name?.trim() ?? '';
  return clean.isEmpty ? null : clean;
}

class _AskGroupNameDialog extends StatefulWidget {
  const _AskGroupNameDialog();

  @override
  State<_AskGroupNameDialog> createState() => _AskGroupNameDialogState();
}

class _AskGroupNameDialogState extends State<_AskGroupNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Danh mục mới'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Ví dụ: Cơm, Phở, Món nước...',
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Thêm'),
        ),
      ],
    );
  }
}

/// Xem toàn bộ danh mục món và thêm danh mục mới.
class FoodGroupsScreen extends StatelessWidget {
  const FoodGroupsScreen({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh mục món', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Danh mục mới'),
        onPressed: () async {
          final name = await askGroupName(context);
          if (name != null) await nutrition.addGroup(name);
        },
      ),
      body: ListenableBuilder(
        listenable: nutrition,
        builder: (context, _) {
          final groups = nutrition.groups;
          if (groups.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Chưa có danh mục nào. Bấm "Danh mục mới" để tạo (Cơm, Phở, Món nước...).',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final g = groups[i];
              return Material(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.lightGreen,
                    child: Icon(Icons.category_rounded, color: AppTheme.primary, size: 20),
                  ),
                  title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${g.foodIds.length} món'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FoodGroupDetailScreen(nutrition: nutrition, group: g),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Các món trong một danh mục: xem, thêm món vào danh mục, bớt món, xóa danh mục.
class FoodGroupDetailScreen extends StatelessWidget {
  const FoodGroupDetailScreen({super.key, required this.nutrition, required this.group});

  final NutritionRepository nutrition;
  final FoodGroup group;

  Future<void> _addFoods(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _PickFoodsSheet(nutrition: nutrition, group: group),
      );

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa danh mục "${group.name}"?'),
        content: const Text('Chỉ xóa danh mục, các món vẫn còn trong danh sách món.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    await nutrition.deleteGroup(group.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Xóa danh mục',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm món'),
        onPressed: () => _addFoods(context),
      ),
      body: ListenableBuilder(
        listenable: nutrition,
        builder: (context, _) {
          final foods = nutrition.foodsInGroup(group);
          if (foods.isEmpty) {
            return const Center(
              child: Text('Chưa có món nào trong danh mục này.',
                  style: TextStyle(color: AppTheme.textSecondary)),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
            itemCount: foods.length,
            itemBuilder: (context, i) {
              final f = foods[i];
              return ListTile(
                title: Text(f.name),
                subtitle: Text('${f.calories} kcal · ${f.servingLabel}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => FoodDetailScreen(food: f)),
                ),
                trailing: IconButton(
                  tooltip: 'Bỏ khỏi danh mục',
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  onPressed: () => nutrition.setFoodInGroup(f.id, group, false),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Tìm món và tick để thêm vào danh mục.
class _PickFoodsSheet extends StatefulWidget {
  const _PickFoodsSheet({required this.nutrition, required this.group});

  final NutritionRepository nutrition;
  final FoodGroup group;

  @override
  State<_PickFoodsSheet> createState() => _PickFoodsSheetState();
}

class _PickFoodsSheetState extends State<_PickFoodsSheet> {
  String _keyword = '';

  @override
  Widget build(BuildContext context) {
    // Chỉ hiện 60 kết quả đầu: danh mục có hơn 1000 món, muốn thấy món khác thì gõ tìm.
    final foods = widget.nutrition.search(keyword: _keyword).take(60).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Tìm món để thêm vào "${widget.group.name}"',
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (v) => setState(() => _keyword = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: foods.length,
              itemBuilder: (context, i) {
                final f = foods[i];
                final inGroup = widget.group.foodIds.contains(f.id);
                return CheckboxListTile(
                  value: inGroup,
                  activeColor: AppTheme.primary,
                  title: Text(f.name),
                  subtitle: Text('${f.calories} kcal · ${f.servingLabel}'),
                  onChanged: (v) async {
                    await widget.nutrition.setFoodInGroup(f.id, widget.group, v ?? false);
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
