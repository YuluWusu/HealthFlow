import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../data/nutrition_repository.dart';
import '../models/nutrition.dart';
import '../services/food_photo_service.dart';
import '../services/meal_photo_library.dart';
import '../services/permission_prompt_service.dart';
import '../services/vietnamese_food_classifier.dart';
import '../theme/app_theme.dart';
import '../theme/food_images.dart';

typedef PhotoChoice = ({FoodItem food, String path});

class MealPhotoScreen extends StatefulWidget {
  const MealPhotoScreen({
    super.key,
    required this.nutrition,
    required this.userId,
  });
  final NutritionRepository nutrition;
  final String userId;

  @override
  State<MealPhotoScreen> createState() => _MealPhotoScreenState();
}

class _MealPhotoScreenState extends State<MealPhotoScreen> {
  final _search = TextEditingController();
  final _mobile = Platform.isAndroid || Platform.isIOS;
  String? _path;
  String? _hint;
  bool _busy = false;
  List<String> _similar = [];
  List<DishCandidate> _predictions = const [];
  bool _modelFailed = false;
  List<MealEntry> _history = [];
  List<FoodItem> get _catalog => widget.nutrition.catalog;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final now = DateTime.now();
    try {
      final entries = await widget.nutrition.entriesInRange(
        widget.userId,
        now.subtract(const Duration(days: 90)),
        now,
      );
      if (mounted) {
        setState(
          () => _history = entries.reversed
              .where((e) => e.userId == widget.userId && e.photoPath != null)
              .take(12)
              .toList(),
        );
      }
    } catch (_) {
      /* The catalog is still available offline. */
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_mobile) {
        final allowed = await PermissionPromptService.ensureExplained(
          context,
          source == ImageSource.camera
              ? AppPermissionKind.camera
              : AppPermissionKind.photos,
        );
        if (!mounted || !allowed) return;
      }
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      if (await file.length() > 24 * 1024 * 1024) throw const FormatException();
      if (!mounted) return;
      setState(() {
        _path = file.path;
        _search.clear();
        _hint = null;
        _similar = [];
        _predictions = const [];
        _modelFailed = false;
      });
      FoodGuess? guess;
      var predictions = const <DishCandidate>[];
      var modelFailed = false;
      if (_mobile) {
        try {
          predictions = await VietnameseFoodClassifier.predict(file.path);
        } catch (_) {
          modelFailed = true;
        }
        if (!mounted) return;
      }
      final clear = VietnameseFoodClassifier.hasClearLead(predictions);
      if (_mobile && !clear) {
        try {
          guess = await guessFoodFromPhoto(file.path);
        } catch (_) {
          /* Use local suggestions below. */
        }
      }
      final fromName = !clear && guess == null
          ? matchFoodText(p.basenameWithoutExtension(file.name))
          : null;
      final ids = clear
          ? const <String>[]
          : await MealPhotoLibrary.similar(file.path, _history);
      if (!mounted) return;
      setState(() {
        _similar = ids;
        _predictions = predictions;
        _modelFailed = modelFailed;
        _search.text = clear
            ? predictions.first.searchTerm
            : guess?.keyword ?? fromName?.keyword ?? '';
        _hint = clear
            ? 'Chọn món đúng trong danh mục'
            : guess != null
            ? 'Gợi ý bổ sung từ ảnh'
            : fromName != null
            ? 'Gợi ý từ tên tệp'
            : null;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không mở được ảnh. Hãy chọn ảnh JPG hoặc PNG dưới 24 MB.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _preview(String path) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Image.file(
      File(path),
      width: double.infinity,
      height: 190,
      fit: BoxFit.cover,
      cacheWidth: 850,
      errorBuilder: (_, error, stack) =>
          const Center(child: Text('Không thể hiển thị ảnh.')),
    ),
  );

  Widget _choices(String path) {
    final query = _search.text.trim();
    final matches = photoFoodChoices(_catalog, query);
    final similar = [
      if (query.isEmpty || _hint != null)
        for (final id in _similar)
          widget.nutrition.foodFromEntry(
            _history.firstWhere((e) => e.foodId == id),
          ),
    ];
    final foods = {
      for (final food in [...similar, ...matches]) food.id: food,
    }.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 10),
          const Text('Đang phân tích ảnh trên thiết bị…'),
        ] else ...[
          if (_predictions.isNotEmpty) ...[
            DishSuggestions(
              candidates: _predictions,
              selected: query,
              onSelected: (candidate) => setState(() {
                _search.text = candidate.searchTerm;
                _hint = null;
                _similar = [];
              }),
            ),
            const SizedBox(height: 16),
          ] else if (_modelFailed)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Chưa chạy được mô hình món Việt. Bạn có thể chọn món bằng tên.',
              ),
            ),
          Text(
            _hint ??
                (query.isNotEmpty
                    ? 'Chọn món đúng trong danh mục'
                    : similar.isNotEmpty
                    ? 'Ảnh gần giống trong nhật ký'
                    : 'Món trong ảnh là gì?'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() => _hint = null),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Tìm hoặc sửa tên món',
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tên món',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() {
                        _search.clear();
                        _hint = null;
                      }),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          if (foods.isEmpty && query.isNotEmpty)
            const Text('Chưa tìm thấy món. Thử tên ngắn hơn.'),
          if (query.isEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final word in [
                  'Phở',
                  'Bún',
                  'Cơm',
                  'Bánh mì',
                  'Gỏi',
                  'Cháo',
                ])
                  ActionChip(
                    label: Text(word),
                    onPressed: () => setState(() {
                      _search.text = word;
                      _hint = null;
                    }),
                  ),
              ],
            ),
          for (final food in foods.take(12))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: FoodThumb(
                food: food,
                size: 48,
                radius: 12,
                background: AppTheme.surfaceOf(context),
                fallback: const Icon(Icons.restaurant),
              ),
              title: Text(food.name),
              subtitle: Text(
                '${_similar.contains(food.id) ? "Ảnh tương tự · " : ""}${food.servingLabel}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, (food: food, path: path)),
            ),
          if (foods.length > 12)
            const Text('Nhập thêm tên món để thu hẹp kết quả.'),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    return Scaffold(
      appBar: AppBar(title: const Text('Món ăn từ ảnh')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (path == null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/images/food/meal_lunch.jpg',
                      height: 160,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  _preview(path),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_mobile) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Chụp ảnh'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(path == null ? 'Chọn ảnh' : 'Đổi ảnh'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (path != null)
                  _choices(path)
                else ...[
                  if (_busy) const LinearProgressIndicator(),
                  Text(
                    _mobile
                        ? 'Chụp rõ một món chính. AI nhận diện 30 món Việt ngay trên điện thoại. Bạn chọn món và khẩu phần trước khi lưu.'
                        : 'Máy tính gợi ý theo tên tệp và ảnh đã lưu trong nhật ký. Bạn cũng có thể tự tìm tên món.',
                  ),
                  const SizedBox(height: 20),
                  if (_history.isNotEmpty) ...[
                    Text(
                      'Ảnh bữa trước',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final entry in _history)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(entry.photoPath!),
                            width: 52,
                            height: 52,
                            cacheWidth: 120,
                            fit: BoxFit.cover,
                            errorBuilder: (_, error, stack) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                        title: Text(entry.foodName),
                        subtitle: Text(
                          '${entry.slot.label} · ${entry.eatenAt.day}/${entry.eatenAt.month}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                _path = entry.photoPath;
                                _search.text = entry.foodName;
                                _hint = 'Từ nhật ký';
                                _similar = [entry.foodId];
                              }),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DishSuggestions extends StatelessWidget {
  const DishSuggestions({
    super.key,
    required this.candidates,
    required this.selected,
    required this.onSelected,
  });

  final List<DishCandidate> candidates;
  final String selected;
  final ValueChanged<DishCandidate> onSelected;

  @override
  Widget build(BuildContext context) {
    final clear = VietnameseFoodClassifier.hasClearLead(candidates);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          clear ? 'Gợi ý món Việt' : 'AI chưa chắc chắn. Bạn chọn món nhé.',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final candidate in candidates)
              ChoiceChip(
                label: Text(candidate.name),
                selected: selected == candidate.searchTerm,
                showCheckmark: true,
                onSelected: (_) => onSelected(candidate),
              ),
          ],
        ),
      ],
    );
  }
}
