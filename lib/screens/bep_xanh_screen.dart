import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../models/nutrition.dart';
import '../services/audio_service.dart';
import '../services/food_photo_service.dart';
import '../theme/app_theme.dart';

/// Công thức món ăn Bếp Xanh (tích hợp từ nhánh `feature/menu-suggestions`)
/// được bổ sung đầy đủ chỉ số Calo & Macro chuẩn để ghi thẳng vào Nhật ký Dinh dưỡng HealthFlow.
class BepXanhRecipe {
  final String id;
  final String name;
  final String emoji;
  final String device;
  final List<String> ingredients;
  final int price;
  final int minutes;
  final String steps;
  final String nutritionNote;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;

  const BepXanhRecipe({
    required this.id,
    required this.name,
    required this.emoji,
    required this.device,
    required this.ingredients,
    required this.price,
    required this.minutes,
    required this.steps,
    required this.nutritionNote,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  FoodItem toFoodItem() {
    return FoodItem(
      id: 'bepxanh-$id',
      name: name,
      category: FoodCategory.vietnamese,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      servingLabel: '1 phần tự nấu',
    );
  }
}

const List<BepXanhRecipe> kBepXanhRecipes = <BepXanhRecipe>[
  BepXanhRecipe(
    id: 'dau-hu-sot-ca-chua',
    name: 'Đậu hũ sốt cà chua',
    emoji: '🍅',
    device: 'Bếp',
    ingredients: ['Đậu hũ', 'Cà chua', 'Hành lá'],
    price: 25000,
    minutes: 20,
    steps:
        'Rửa nguyên liệu. Áp chảo đậu hũ vàng đều, nấu cà chua thành sốt sánh rồi cho đậu vào rim 5 phút. Nêm vừa ăn và rắc hành lá.',
    nutritionNote: 'Đạm thực vật, chất xơ, ít béo bão hòa',
    calories: 245,
    protein: 16.5,
    carbs: 14.0,
    fat: 13.5,
  ),
  BepXanhRecipe(
    id: 'com-thit-heo-rau-cu',
    name: 'Cơm thịt heo rau củ',
    emoji: '🍚',
    device: 'Bếp',
    ingredients: ['Gạo', 'Thịt heo', 'Cà rốt'],
    price: 40000,
    minutes: 30,
    steps:
        'Nấu cơm trắng vừa chín. Xào thịt heo nạc đến khi săn chín kỹ, thêm cà rốt thái lát vào đảo đều và nêm vừa ăn.',
    nutritionNote: 'Tinh bột, đạm hoàn chỉnh, chất xơ',
    calories: 485,
    protein: 28.0,
    carbs: 58.0,
    fat: 14.5,
  ),
  BepXanhRecipe(
    id: 'canh-bi-do-thit-bam',
    name: 'Canh bí đỏ thịt bằm',
    emoji: '🥣',
    device: 'Bếp',
    ingredients: ['Bí đỏ', 'Thịt heo', 'Hành lá'],
    price: 35000,
    minutes: 25,
    steps:
        'Gọt vỏ cắt bí đỏ miếng vừa ăn. Xào thơm thịt bằm rồi thêm nước sôi và bí đỏ. Nấu đến khi thịt chín kỹ và bí mềm bùi.',
    nutritionNote: 'Đạm, beta-carotene tốt cho mắt',
    calories: 230,
    protein: 15.0,
    carbs: 22.0,
    fat: 8.5,
  ),
  BepXanhRecipe(
    id: 'khoai-lang-nuong',
    name: 'Khoai lang nướng',
    emoji: '🍠',
    device: 'Nồi chiên không dầu',
    ingredients: ['Khoai lang'],
    price: 15000,
    minutes: 30,
    steps:
        'Rửa sạch vỏ khoai lang, cắt khúc vừa hoặc để nguyên củ, nướng ở 190°C trong 25–30 phút đến khi mật tươm mềm.',
    nutritionNote: 'Tinh bột hấp thu chậm, giàu chất xơ',
    calories: 180,
    protein: 3.2,
    carbs: 41.0,
    fat: 0.4,
  ),
  BepXanhRecipe(
    id: 'sinh-to-chuoi-xoai',
    name: 'Sinh tố chuối xoài',
    emoji: '🥭',
    device: 'Máy xay',
    ingredients: ['Chuối', 'Xoài', 'Sữa chua'],
    price: 25000,
    minutes: 5,
    steps:
        'Gọt vỏ chuối chín và xoài, cắt nhỏ rồi cho vào máy xay nhuyễn mịn cùng 1 hộp sữa chua ít đường.',
    nutritionNote: 'Vitamin C, lợi khuẩn tiêu hóa, năng lượng nhanh',
    calories: 215,
    protein: 6.5,
    carbs: 42.0,
    fat: 2.8,
  ),
  BepXanhRecipe(
    id: 'banh-mi-trung',
    name: 'Bánh mì trứng',
    emoji: '🥪',
    device: 'Bếp',
    ingredients: ['Bánh mì', 'Trứng', 'Dưa leo'],
    price: 20000,
    minutes: 10,
    steps:
        'Rửa sạch dưa leo cắt lát mỏng, ốp la hoặc chiên trứng chín trên chảo chống dính rồi kẹp vào bánh mì nóng giòn.',
    nutritionNote: 'Tinh bột, đạm trứng giàu axit amin',
    calories: 360,
    protein: 16.0,
    carbs: 44.0,
    fat: 12.5,
  ),
  BepXanhRecipe(
    id: 'bun-thit-xao',
    name: 'Bún thịt xào',
    emoji: '🍜',
    device: 'Bếp',
    ingredients: ['Bún', 'Thịt heo', 'Dưa leo'],
    price: 35000,
    minutes: 20,
    steps:
        'Xào thịt heo thái mỏng trên lửa lớn cho xém cạnh chín kỹ, ăn kèm bún tươi và dưa leo rửa sạch cắt sợi.',
    nutritionNote: 'Tinh bột vừa phải, giàu đạm',
    calories: 440,
    protein: 24.5,
    carbs: 54.0,
    fat: 13.0,
  ),
  BepXanhRecipe(
    id: 'salad-rau-cu',
    name: 'Salad rau củ',
    emoji: '🥗',
    device: 'Không cần thiết bị',
    ingredients: ['Cà chua', 'Dưa leo', 'Xà lách'],
    price: 22000,
    minutes: 10,
    steps:
        'Rửa sạch cà chua, dưa leo và xà lách qua nước muối loãng, để ráo, cắt miếng vừa ăn và trộn sốt dầu giấm nhẹ.',
    nutritionNote: 'Chất xơ dồi dào, vitamin, rất ít calo',
    calories: 110,
    protein: 3.0,
    carbs: 13.0,
    fat: 5.0,
  ),
  BepXanhRecipe(
    id: 'chao-yen-mach-chuoi',
    name: 'Cháo yến mạch chuối',
    emoji: '🥣',
    device: 'Bếp',
    ingredients: ['Yến mạch', 'Chuối'],
    price: 18000,
    minutes: 10,
    steps:
        'Đun sôi yến mạch cán dẹt với nước hoặc sữa tươi không đường 5 phút đến khi sánh mềm, cắt lát chuối chín lên trên.',
    nutritionNote: 'Beta-glucan tốt tim mạch, no lâu',
    calories: 255,
    protein: 8.0,
    carbs: 47.0,
    fat: 4.2,
  ),
  BepXanhRecipe(
    id: 'ca-hap-gung',
    name: 'Cá hấp gừng',
    emoji: '🐟',
    device: 'Bếp',
    ingredients: ['Cá', 'Gừng', 'Hành lá'],
    price: 45000,
    minutes: 25,
    steps:
        'Làm sạch cá, khứa nhẹ thân cá, xếp gừng thái sợi và gốc hành lá lên trên rồi hấp cách thủy 15–20 phút đến khi chín ngọt.',
    nutritionNote: 'Đạm nạc chất lượng cao, Omega-3',
    calories: 275,
    protein: 34.0,
    carbs: 4.0,
    fat: 13.0,
  ),
  BepXanhRecipe(
    id: 'uc-ga-ap-chao-lo-vi-song',
    name: 'Ức gà sốt tiêu & rau luộc',
    emoji: '🍗',
    device: 'Lò vi sóng',
    ingredients: ['Ức gà', 'Cà rốt', 'Dưa leo'],
    price: 38000,
    minutes: 15,
    steps:
        'Ướp ức gà với chút tiêu và muối trong 5 phút, làm chín trong lò vi sóng hoặc áp chảo không dầu, dùng kèm cà rốt hấp và dưa leo.',
    nutritionNote: 'Giàu Protein tăng cơ, ít mỡ cho gymer & calisthenics',
    calories: 310,
    protein: 42.0,
    carbs: 14.0,
    fat: 7.5,
  ),
  BepXanhRecipe(
    id: 'trung-hap-sua-chua-oven',
    name: 'Trứng chưng cà chua hành lá',
    emoji: '🍳',
    device: 'Lò vi sóng',
    ingredients: ['Trứng', 'Cà chua', 'Hành lá'],
    price: 18000,
    minutes: 8,
    steps:
        'Đánh tan 2 quả trứng cùng cà chua thái hạt lựu và hành lá, quay lò vi sóng 4–5 phút mức trung bình đến khi chín mềm.',
    nutritionNote: 'Nhanh gọn dưới 20k, giàu đạm',
    calories: 210,
    protein: 15.5,
    carbs: 6.0,
    fat: 13.5,
  ),
];

/// Kênh mua sắm offline dùng để ước tính hệ số giá nguyên liệu trong Bếp Xanh.
class BepXanhChannelTier {
  final String id;
  final String label;
  final String subtitle;
  final double priceMultiplier;
  final Color accentColor;
  final IconData icon;

  const BepXanhChannelTier({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.priceMultiplier,
    required this.accentColor,
    required this.icon,
  });
}

const List<BepXanhChannelTier> kBepXanhChannelTiers = <BepXanhChannelTier>[
  BepXanhChannelTier(
    id: 'traditional_market',
    label: 'Chợ truyền thống',
    subtitle: 'Giá gốc mềm nhất · 1.00x',
    priceMultiplier: 1.00,
    accentColor: Color(0xFF15803D),
    icon: Icons.storefront_rounded,
  ),
  BepXanhChannelTier(
    id: 'supermarket',
    label: 'Siêu thị lớn',
    subtitle: 'Niêm yết ổn định · 1.15x',
    priceMultiplier: 1.15,
    accentColor: Color(0xFF1D4ED8),
    icon: Icons.local_grocery_store_rounded,
  ),
  BepXanhChannelTier(
    id: 'convenience_store',
    label: 'Cửa hàng tiện lợi',
    subtitle: 'Mua nhanh gần nhà · 1.28x',
    priceMultiplier: 1.28,
    accentColor: Color(0xFFD97706),
    icon: Icons.shopping_bag_rounded,
  ),
  BepXanhChannelTier(
    id: 'organic_market',
    label: 'Chợ nông sản',
    subtitle: 'Thực phẩm sạch / hữu cơ · 1.35x',
    priceMultiplier: 1.35,
    accentColor: Color(0xFF047857),
    icon: Icons.eco_rounded,
  ),
];

const List<String> kBepXanhAppliances = <String>[
  'Bếp',
  'Nồi chiên không dầu',
  'Lò nướng',
  'Lò vi sóng',
  'Máy xay',
  'Nồi cơm điện',
];

const List<String> kBepXanhMeals = <String>['Sáng', 'Trưa', 'Tối', 'Bữa phụ'];

const List<MealSlot> _slotByMealIndex = <MealSlot>[
  MealSlot.breakfast,
  MealSlot.lunch,
  MealSlot.dinner,
  MealSlot.snack,
];

/// Thẻ mở nhanh **Bếp Xanh — Gợi ý thực đơn & Tủ lạnh** đặt trên tab Dinh dưỡng.
class BepXanhPromoCard extends StatelessWidget {
  const BepXanhPromoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        key: const ValueKey('open_bep_xanh_card'),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF14532D),
              Color(0xFF15803D),
              Color(0xFF65A30D),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF15803D).withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              AudioService().playTap();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const BepXanhScreen(),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text('🌿', style: TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Text(
                                'BẾP XANH',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                'Ngân sách · Tủ lạnh · Thiết bị bếp',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFDCFCE7),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Gợi ý món nấu & Đi chợ thông minh',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lên thực đơn 7 ngày theo số tiền, nguyên liệu sẵn có & ghi thẳng Calo vào bữa ăn.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn hình **Bếp Xanh — Gợi ý thực đơn, Tủ lạnh, Công thức & Đi chợ**
/// tích hợp hoàn chỉnh vào kiến trúc 4 tầng của HealthFlow.
class BepXanhScreen extends StatefulWidget {
  const BepXanhScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<BepXanhScreen> createState() => _BepXanhScreenState();
}

class _BepXanhScreenState extends State<BepXanhScreen> {
  static const String _legacyStorageKey = 'kitchen';

  late int _tab;
  int _day = 0;
  String _query = '';
  bool _ready = false;
  bool _onlyFavorites = false;

  /// Bộ lọc ngân sách tối đa cho mỗi món (VNĐ) — 0 nghĩa là không giới hạn.
  int _maxBudgetVnd = 0;

  Map<String, int> _plan = <String, int>{};
  Map<String, String> _pantry = <String, String>{};
  Set<String> _devices = <String>{'Bếp', 'Lò vi sóng', 'Nồi chiên không dầu'};
  Set<String> _channels = <String>{'traditional_market'};
  Set<String> _avoid = <String>{};
  Set<String> _checked = <String>{};
  Set<int> _favorites = <int>{};
  Map<String, List<int>> _collections = <String, List<int>>{};

  SharedPreferences? _prefs;
  String _storageKey = _legacyStorageKey;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 4);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      final userId = AuthScope.of(context, listen: false).currentUser?.id;
      _storageKey = (userId != null && userId.isNotEmpty)
          ? 'bep_xanh_kitchen_$userId'
          : _legacyStorageKey;
      _loadState();
    }
  }

  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final raw =
        prefs.getString(_storageKey) ?? prefs.getString(_legacyStorageKey);
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _plan = Map<String, int>.from(m['plan'] as Map? ?? const {});
        _pantry = Map<String, String>.from(m['pantry'] as Map? ?? const {});
        if (m['devices'] is Iterable) {
          _devices = Set<String>.from(m['devices'] as Iterable);
        }
        if (m['channels'] is Iterable) {
          final validIds = kBepXanhChannelTiers.map((c) => c.id).toSet();
          final loaded = Set<String>.from(m['channels'] as Iterable)
              .where(validIds.contains)
              .toSet();
          if (loaded.isNotEmpty) {
            _channels = loaded;
          }
        }
        if (m['avoid'] is Iterable) {
          _avoid = Set<String>.from(m['avoid'] as Iterable);
        }
        if (m['checked'] is Iterable) {
          _checked = Set<String>.from(m['checked'] as Iterable);
        }
        if (m['favorites'] is Iterable) {
          _favorites = Set<int>.from(m['favorites'] as Iterable);
        }
        if (m['maxBudgetVnd'] is int) {
          _maxBudgetVnd = m['maxBudgetVnd'] as int;
        }
        if (m['collections'] is Map) {
          _collections = (m['collections'] as Map).map(
            (k, v) => MapEntry(k.toString(), List<int>.from(v as Iterable)),
          );
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  void _update(VoidCallback fn) {
    setState(fn);
    _prefs?.setString(
      _storageKey,
      jsonEncode(<String, Object?>{
        'plan': _plan,
        'pantry': _pantry,
        'devices': _devices.toList(),
        'channels': _channels.toList(),
        'avoid': _avoid.toList(),
        'checked': _checked.toList(),
        'favorites': _favorites.toList(),
        'collections': _collections,
        'maxBudgetVnd': _maxBudgetVnd,
      }),
    );
  }

  double get _priceMultiplier {
    if (_channels.isEmpty) return 1.0;
    var sum = 0.0;
    var count = 0;
    for (final tier in kBepXanhChannelTiers) {
      if (_channels.contains(tier.id)) {
        sum += tier.priceMultiplier;
        count++;
      }
    }
    return count == 0 ? 1.0 : sum / count;
  }

  int _scaledPrice(int basePrice) => (basePrice * _priceMultiplier).round();

  void _toggleChannel(String channelId) {
    _update(() {
      if (_channels.contains(channelId)) {
        if (_channels.length > 1) {
          _channels.remove(channelId);
        }
      } else {
        _channels.add(channelId);
      }
    });
  }

  void _openSmartMealPlanner() {
    AudioService().playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MealPlannerWizardScreen(),
      ),
    );
  }

  String _formatMoney(int n) =>
      '${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ';

  bool _isAllowed(BepXanhRecipe r) {
    final deviceOk =
        r.device == 'Không cần thiết bị' || _devices.contains(r.device);
    final allergyOk = !r.ingredients.any(
      (ing) => _avoid.any(
        (bad) => ing.toLowerCase().contains(bad.toLowerCase()),
      ),
    );
    final budgetOk = _maxBudgetVnd <= 0 || _scaledPrice(r.price) <= _maxBudgetVnd;
    return deviceOk && allergyOk && budgetOk;
  }

  String _planKey(int day, int meal) => '$day-$meal';

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(text),
        ),
      );
  }

  Future<String?> _askInput(String title, {String initial = ''}) async {
    var value = initial;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nhập thông tin...',
            border: OutlineInputBorder(),
          ),
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Future<void> _logRecipeToHealthFlow(
    BepXanhRecipe recipe, {
    MealSlot? preferredSlot,
  }) async {
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final nutrition = AppScope.of(context, listen: false).nutrition;
    final slot = preferredSlot ?? _defaultSlotNow();

    await nutrition.addFood(
      userId: user.id,
      food: recipe.toFoodItem(),
      slot: slot,
      calorieGoal: nutrition.summary.calorieGoal,
    );
    await AudioService().playSuccess();
    _notice(
      'Đã ghi "${recipe.name}" (+${recipe.calories} kcal) vào ${slot.label} hôm nay!',
    );
  }

  MealSlot _defaultSlotNow() {
    final h = DateTime.now().hour;
    if (h < 10) return MealSlot.breakfast;
    if (h < 14) return MealSlot.lunch;
    if (h < 17) return MealSlot.snack;
    return MealSlot.dinner;
  }

  Future<void> _chooseRecipeForMeal(int mealIdx) async {
    final allowedIds = <int>[
      for (var i = 0; i < kBepXanhRecipes.length; i++)
        if (_isAllowed(kBepXanhRecipes[i])) i,
    ];
    final result = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: allowedIds.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Không có món phù hợp với thiết bị bếp / ngân sách hiện tại. Hãy nới bộ lọc ở mục Thiết lập hoặc Thực đơn.',
                  textAlign: TextAlign.center,
                ),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Text(
                      'Chọn món cho ${kBepXanhMeals[mealIdx]}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final i in allowedIds)
                    ListTile(
                      leading: Text(
                        kBepXanhRecipes[i].emoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                      title: Text(
                        kBepXanhRecipes[i].name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${kBepXanhRecipes[i].calories} kcal · ${_formatMoney(_scaledPrice(kBepXanhRecipes[i].price))} · ${kBepXanhRecipes[i].device}',
                      ),
                      onTap: () => Navigator.pop(ctx, i),
                    ),
                ],
              ),
      ),
    );
    if (result != null) {
      _update(() => _plan[_planKey(_day, mealIdx)] = result);
    }
  }

  void _generateWeekPlan() {
    final ids = <int>[
      for (var i = 0; i < kBepXanhRecipes.length; i++)
        if (_isAllowed(kBepXanhRecipes[i])) i,
    ];
    if (ids.isEmpty) {
      _notice('Không có món phù hợp. Vui lòng kiểm tra thiết bị bếp & ngân sách.');
      return;
    }
    // Ưu tiên các món tận dụng được nguyên liệu sẵn có trong tủ lạnh lên trước.
    ids.sort((a, b) {
      final matchA = kBepXanhRecipes[a].ingredients
          .where(_matchesPantry)
          .length;
      final matchB = kBepXanhRecipes[b].ingredients
          .where(_matchesPantry)
          .length;
      return matchB.compareTo(matchA);
    });

    _update(() {
      for (var d = 0; d < 7; d++) {
        for (var m = 0; m < 3; m++) {
          _plan[_planKey(d, m)] = ids[(d * 3 + m) % ids.length];
        }
      }
    });
    AudioService().playSuccess();
    _notice('Đã tự động lên thực đơn 7 ngày phù hợp ngân sách & tủ lạnh!');
  }

  bool _matchesPantry(String ingredient) {
    final target = ingredient.toLowerCase();
    return _pantry.keys.any(
      (k) =>
          k.toLowerCase().contains(target) || target.contains(k.toLowerCase()),
    );
  }

  void _showRecipeDetail(int index, {MealSlot? slotHint}) {
    final r = kBepXanhRecipes[index];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(r.emoji, style: const TextStyle(fontSize: 68)),
              ),
              const SizedBox(height: 8),
              Text(
                r.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${r.minutes} phút · ${_formatMoney(_scaledPrice(r.price))} (ước tính) · ${r.device}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MacroPill('🔥 ${r.calories} kcal', const Color(0xFFECFDF5)),
                  _MacroPill('Đạm ${r.protein}g', const Color(0xFFEFF6FF)),
                  _MacroPill('Carb ${r.carbs}g', const Color(0xFFFFF7ED)),
                  _MacroPill('Béo ${r.fat}g', const Color(0xFFFDF2F8)),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Nguyên liệu: ${r.ingredients.join(', ')}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text('Lợi ích dinh dưỡng: ${r.nutritionNote}'),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F7F4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  r.steps,
                  style: const TextStyle(height: 1.45),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _logRecipeToHealthFlow(r, preferredSlot: slotHint);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(
                    'Ghi vào Nhật ký hôm nay (+${r.calories} kcal)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _update(() {
                          if (_favorites.contains(index)) {
                            _favorites.remove(index);
                          } else {
                            _favorites.add(index);
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      icon: Icon(
                        _favorites.contains(index)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: Colors.redAccent,
                      ),
                      label: Text(
                        _favorites.contains(index)
                            ? 'Bỏ yêu thích'
                            : 'Lưu yêu thích',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final name = await _askInput('Tên bộ sưu tập sổ tay');
                        if (name != null && name.isNotEmpty) {
                          _update(
                            () => _collections
                                .putIfAbsent(name, () => <int>[])
                                .add(index),
                          );
                        }
                      },
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Thêm sổ tay'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _recipeTile(int index, {MealSlot? slotHint}) {
    final r = kBepXanhRecipes[index];
    final isFav = _favorites.contains(index);
    final pantryHits = r.ingredients.where(_matchesPantry).length;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(r.emoji, style: const TextStyle(fontSize: 26)),
        ),
        title: Text(
          r.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${r.calories} kcal · ${r.minutes} phút · ${_formatMoney(_scaledPrice(r.price))}'
          '${pantryHits > 0 ? ' · Có sẵn $pantryHits NL' : ''}',
          style: const TextStyle(fontSize: 12.5),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Ghi ngay vào bữa ăn hôm nay',
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                color: AppTheme.primary,
              ),
              onPressed: () =>
                  _logRecipeToHealthFlow(r, preferredSlot: slotHint),
            ),
            IconButton(
              tooltip: 'Yêu thích',
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? Colors.redAccent : Colors.grey,
              ),
              onPressed: () => _update(
                () => isFav ? _favorites.remove(index) : _favorites.add(index),
              ),
            ),
          ],
        ),
        onTap: () => _showRecipeDetail(index, slotHint: slotHint),
      ),
    );
  }

  Widget _buildSmartPlannerBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF104F35), Color(0xFF15803D)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Meal Planner 12 bước',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Lập thực đơn 63+ món theo khẩu phần, thiết bị & ngân sách',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFFDCFCE7),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openSmartMealPlanner,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF14532D),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text(
                'Mở Smart Meal Planner 12 bước',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab 0: Thực đơn tuần & Gợi ý theo ngân sách ────────────────────────────
  Widget _buildMealPlanTab() {
    const dayLabels = <String>['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    const budgets = <(int, String)>[
      (0, 'Mọi mức giá'),
      (20000, '≤ 20.000đ'),
      (30000, '≤ 30.000đ'),
      (45000, '≤ 45.000đ'),
    ];

    var dayCalories = 0;
    var dayCost = 0;
    for (var m = 0; m < 4; m++) {
      final idx = _plan[_planKey(_day, m)];
      if (idx != null && idx >= 0 && idx < kBepXanhRecipes.length) {
        dayCalories += kBepXanhRecipes[idx].calories;
        dayCost += _scaledPrice(kBepXanhRecipes[idx].price);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSmartPlannerBanner(),
        _sectionHeading(
          'Thực đơn 7 ngày',
          'Gợi ý thông minh theo ngân sách, thiết bị bếp & nguyên liệu sẵn có',
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (amount, label) in budgets)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _maxBudgetVnd == amount,
                    onSelected: (_) => _update(() => _maxBudgetVnd = amount),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(
              7,
              (i) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(dayLabels[i]),
                  selected: _day == i,
                  onSelected: (_) => setState(() => _day = i),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _generateWeekPlan,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text(
                  'Tự tạo thực đơn 7 ngày',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        if (dayCalories > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Tổng ${dayLabels[_day]}: $dayCalories kcal',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF065F46),
                  ),
                ),
                Text(
                  '~${_formatMoney(dayCost)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF15803D),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        for (var m = 0; m < 4; m++) _buildPlannedMealCard(m),
      ],
    );
  }

  Widget _buildPlannedMealCard(int mealIdx) {
    final k = _planKey(_day, mealIdx);
    final recipeIndex = _plan[k];
    final hasRecipe =
        recipeIndex != null &&
        recipeIndex >= 0 &&
        recipeIndex < kBepXanhRecipes.length;
    final recipe = hasRecipe ? kBepXanhRecipes[recipeIndex] : null;
    final slot = _slotByMealIndex[mealIdx];

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Text(
            recipe != null ? recipe.emoji : '＋',
            style: const TextStyle(fontSize: 24),
          ),
        ),
        title: Text(
          kBepXanhMeals[mealIdx],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          recipe != null
              ? '${recipe.name} · ${recipe.calories} kcal · ${_formatMoney(_scaledPrice(recipe.price))}'
              : 'Chạm để chọn món ăn phù hợp',
        ),
        onTap: () => hasRecipe
            ? _showRecipeDetail(recipeIndex, slotHint: slot)
            : _chooseRecipeForMeal(mealIdx),
        trailing: recipe != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Ghi vào ${slot.label} hôm nay',
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppTheme.primary,
                    ),
                    onPressed: () =>
                        _logRecipeToHealthFlow(recipe, preferredSlot: slot),
                  ),
                  IconButton(
                    tooltip: 'Đổi hoặc xóa món',
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => _update(() => _plan.remove(k)),
                  ),
                ],
              )
            : IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _chooseRecipeForMeal(mealIdx),
              ),
      ),
    );
  }

  // ── Tab 1: Tủ lạnh & Nhận diện nguyên liệu qua Camera ──────────────────────
  Future<void> _addIngredientManually({String initialName = ''}) async {
    final name = await _askInput('Tên nguyên liệu đang có', initial: initialName);
    if (!mounted || name == null || name.trim().isEmpty) return;

    final qty = await _askInput(
      'Số lượng / hạn sử dụng',
      initial: '1 phần',
    );
    if (!mounted || qty == null || qty.trim().isEmpty) return;

    _update(() {
      _pantry[name.trim()] = qty.trim();
    });
    _notice('Đã thêm "$name" vào tủ lạnh');
  }

  Future<void> _scanIngredientWithMlKit() async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
      );
      if (photo == null || !mounted) return;
      final guess = await guessFoodFromPhoto(photo.path);
      if (!mounted) return;
      if (guess != null && guess.keyword.trim().isNotEmpty) {
        _notice('AI nhận diện: "${guess.keyword}" — hãy xác nhận số lượng.');
        await _addIngredientManually(initialName: guess.keyword);
      } else {
        _notice('Đã chụp ảnh. Vui lòng nhập tên nguyên liệu để lưu vào tủ lạnh.');
        await _addIngredientManually();
      }
    } catch (_) {
      _notice('Không mở được camera. Bạn có thể nhập tay nguyên liệu.');
    }
  }

  Widget _buildFridgeTab() {
    final suggestedIndices = <int>[
      for (var i = 0; i < kBepXanhRecipes.length; i++)
        if (_isAllowed(kBepXanhRecipes[i]) &&
            kBepXanhRecipes[i].ingredients.any(_matchesPantry))
          i,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Tủ lạnh của tôi',
          'Nhập nguyên liệu nhà còn sẵn (trứng, thịt, đậu hũ...) để gợi ý món nấu ngay',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _scanIngredientWithMlKit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
              ),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Chụp ảnh nhận diện'),
            ),
            OutlinedButton.icon(
              onPressed: _addIngredientManually,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Thêm nguyên liệu'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final quick in const [
              'Trứng',
              'Thịt heo',
              'Ức gà',
              'Đậu hũ',
              'Cà chua',
              'Gạo',
              'Chuối',
              'Khoai lang',
            ])
              if (!_pantry.containsKey(quick))
                ActionChip(
                  label: Text('+ $quick', style: const TextStyle(fontSize: 12)),
                  onPressed: () => _update(() => _pantry[quick] = 'Sẵn có'),
                ),
          ],
        ),
        const SizedBox(height: 12),
        if (_pantry.isEmpty)
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Tủ lạnh đang trống. Hãy chạm các thẻ nguyên liệu gợi ý ở trên hoặc thêm nguyên liệu mới.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            ),
          ),
        for (final entry in _pantry.entries)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 8),
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: ListTile(
              leading: const Icon(
                Icons.kitchen_rounded,
                color: Color(0xFF15803D),
              ),
              title: Text(
                entry.key,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(entry.value),
              onTap: () async {
                final q = await _askInput(
                  'Số lượng / hạn sử dụng',
                  initial: entry.value,
                );
                if (q != null && q.isNotEmpty) {
                  _update(() => _pantry[entry.key] = q);
                }
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _update(() => _pantry.remove(entry.key)),
              ),
            ),
          ),
        const SizedBox(height: 12),
        _sectionHeading(
          'Món có thể nấu ngay (${suggestedIndices.length})',
          'Khớp nguyên liệu trong tủ lạnh, thiết bị bếp & ngân sách của bạn',
        ),
        if (suggestedIndices.isEmpty)
          const Text(
            'Chưa có món trùng khớp. Hãy thêm nguyên liệu (ví dụ: Trứng, Thịt heo, Cà chua).',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        for (final i in suggestedIndices) _recipeTile(i),
      ],
    );
  }

  // ── Tab 2: Kho công thức & Sổ tay bộ sưu tập ──────────────────────────────
  Widget _buildRecipeBookTab() {
    final q = _query.trim().toLowerCase();
    final filtered = <int>[
      for (var i = 0; i < kBepXanhRecipes.length; i++)
        if ((!_onlyFavorites || _favorites.contains(i)) &&
            (q.isEmpty ||
                '${kBepXanhRecipes[i].name} ${kBepXanhRecipes[i].ingredients.join(' ')} ${kBepXanhRecipes[i].device}'
                    .toLowerCase()
                    .contains(q)))
          i,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Kho công thức Việt',
          'Đầy đủ Calo, Đạm, Carb, Béo & chi phí ước tính',
        ),
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Tìm món, nguyên liệu hoặc thiết bị (lò vi sóng...)',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
          ),
          onChanged: (s) => setState(() => _query = s),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Chỉ hiện món yêu thích',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          value: _onlyFavorites,
          onChanged: (v) => setState(() => _onlyFavorites = v),
        ),
        for (final i in filtered) _recipeTile(i),
        if (_collections.isNotEmpty) ...[
          const SizedBox(height: 10),
          _sectionHeading('Sổ tay cá nhân', 'Bộ sưu tập món ăn của riêng bạn'),
          for (final entry in _collections.entries)
            Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Text(
                  entry.key,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                children: [
                  for (final idx in entry.value.toSet())
                    if (idx >= 0 && idx < kBepXanhRecipes.length)
                      _recipeTile(idx),
                ],
              ),
            ),
        ],
      ],
    );
  }

  // ── Tab 3: Danh sách đi chợ & Kênh mua sắm (ước tính offline) ────────────────
  Widget _buildGroceryTab() {
    final counts = <String, int>{};
    for (final idx in _plan.values) {
      if (idx < 0 || idx >= kBepXanhRecipes.length) continue;
      for (final ing in kBepXanhRecipes[idx].ingredients) {
        if (!_matchesPantry(ing)) {
          counts[ing] = (counts[ing] ?? 0) + 1;
        }
      }
    }

    final totalCost = _plan.values.fold<int>(
      0,
      (sum, idx) => (idx >= 0 && idx < kBepXanhRecipes.length)
          ? sum + _scaledPrice(kBepXanhRecipes[idx].price)
          : sum,
    );

    final selectedLabels = [
      for (final tier in kBepXanhChannelTiers)
        if (_channels.contains(tier.id)) tier.label,
    ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Danh sách đi chợ',
          'Tự động trừ các nguyên liệu đã có sẵn trong Tủ lạnh',
        ),
        Card(
          color: const Color(0xFFE8F5E9),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Color(0xFF15803D),
                  size: 36,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tổng chi phí thực đơn ước tính'),
                      Text(
                        _formatMoney(totalCost),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF15803D),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hệ số giá ${_priceMultiplier.toStringAsFixed(2)}x ($selectedLabels)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF065F46),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (counts.isEmpty)
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.shopping_basket_outlined,
                      size: 42,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Chưa có nguyên liệu cần mua thêm',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Hãy tạo thực đơn 7 ngày ở tab Thực đơn nhé.',
                      style: TextStyle(color: Colors.grey, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        for (final e in counts.entries)
          Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: CheckboxListTile(
              activeColor: const Color(0xFF15803D),
              value: _checked.contains(e.key),
              title: Text(
                e.key,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: _checked.contains(e.key)
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
              subtitle: Text('Cần cho ${e.value} bữa trong thực đơn'),
              onChanged: (v) {
                _update(() {
                  if (v == true) {
                    _checked.add(e.key);
                  } else {
                    _checked.remove(e.key);
                  }
                });
              },
            ),
          ),
        const SizedBox(height: 14),
        _sectionHeading(
          'Kênh mua sắm & Mức giá ước tính',
          'Chọn kênh mua sắm để quy đổi hệ số giá nguyên liệu offline',
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: kBepXanhChannelTiers.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.24,
          ),
          itemBuilder: (context, index) {
            final tier = kBepXanhChannelTiers[index];
            final selected = _channels.contains(tier.id);

            return Card(
              elevation: 0,
              color: selected ? const Color(0xFFF0FDF4) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: selected ? tier.accentColor : Colors.grey.shade200,
                  width: selected ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _toggleChannel(tier.id),
                child: Stack(
                  children: [
                    if (selected)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: tier.accentColor,
                          size: 20,
                        ),
                      ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(tier.icon, color: tier.accentColor, size: 32),
                            const SizedBox(height: 6),
                            Text(
                              tier.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: tier.accentColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tier.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const Text(
          'Chi phí ước tính offline theo kênh mua sắm. Giá thực tế có thể thay đổi theo khu vực.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  // ── Tab 4: Thiết bị bếp & Dị ứng / Nguyên liệu cần tránh ──────────────────
  Widget _buildKitchenSetupTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Thiết lập căn bếp',
          'Chọn dụng cụ bạn đang có (chảo/bếp, lò vi sóng, nồi chiên...) để lọc món nấu khả thi',
        ),
        const Text(
          'Thiết bị nhà bếp hiện có',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final d in kBepXanhAppliances)
              FilterChip(
                label: Text(d),
                selected: _devices.contains(d),
                onSelected: (v) =>
                    _update(() => v ? _devices.add(d) : _devices.remove(d)),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Kênh mua sắm ưu tiên (hệ số giá)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final tier in kBepXanhChannelTiers)
              FilterChip(
                label: Text('${tier.label} (${tier.priceMultiplier.toStringAsFixed(2)}x)'),
                selected: _channels.contains(tier.id),
                onSelected: (_) => _toggleChannel(tier.id),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Nguyên liệu cần tránh / dị ứng',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_avoid.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final a in _avoid)
                  InputChip(
                    label: Text(a),
                    onDeleted: () => _update(() => _avoid.remove(a)),
                  ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: () async {
            final a = await _askInput('Nguyên liệu dị ứng / cần tránh');
            if (a != null && a.isNotEmpty) {
              _update(() => _avoid.add(a));
            }
          },
          icon: const Icon(Icons.block_rounded, size: 18),
          label: const Text('Thêm nguyên liệu cần tránh'),
        ),
        const SizedBox(height: 14),
        const Text(
          'Lưu ý: Luôn kiểm tra kỹ thành phần thực tế nếu bạn có tiền sử dị ứng thực phẩm.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget Function()>[
      _buildMealPlanTab,
      _buildFridgeTab,
      _buildRecipeBookTab,
      _buildGroceryTab,
      _buildKitchenSetupTab,
    ];

    return Theme(
      data: AppTheme.lightTheme.copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF15803D),
          primary: const Color(0xFF15803D),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F9F6),
        appBar: AppBar(
          backgroundColor: const Color(0xFF15803D),
          foregroundColor: Colors.white,
          title: const Text(
            'Bếp Xanh — Gợi ý thực đơn 🌿',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17.5),
          ),
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      child: pages[_tab](),
                    ),
                  ),
                ),
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Thực đơn',
            ),
            NavigationDestination(
              icon: Icon(Icons.kitchen_outlined),
              selectedIcon: Icon(Icons.kitchen_rounded),
              label: 'Tủ lạnh',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Công thức',
            ),
            NavigationDestination(
              icon: Icon(Icons.shopping_cart_outlined),
              selectedIcon: Icon(Icons.shopping_cart_rounded),
              label: 'Đi chợ',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Căn bếp',
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill(this.text, this.bg);

  final String text;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }
}
