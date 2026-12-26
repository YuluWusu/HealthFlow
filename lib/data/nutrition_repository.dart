import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/nutrition_store.dart';
import '../features/meal_planner/models/meal_planner_profile.dart';
import '../models/ingredient.dart';
import '../models/food_group.dart';
import '../models/meal_combo.dart';
import '../models/nutrition.dart';
import '../models/nutrition_goals.dart';
import '../models/recipe.dart';
import '../models/user.dart';
import '../utils/achievements.dart';
import '../utils/meal_suggester.dart';
import 'ingredient_source.dart';
import 'sqflite_nutrition_store.dart';
import 'usda_food_service.dart';
import 'vietnam_food_source.dart';

/// Tổng calo ăn vào của một ngày (dùng cho biểu đồ nhiều ngày).
class DayCalories {
  const DayCalories(this.day, this.calories);

  final DateTime day;
  final int calories;
}

/// Lượng nước (ml) uống trong một ngày, dùng cho biểu đồ thống kê.
class DayWater {
  const DayWater(this.day, this.ml);

  final DateTime day;
  final int ml;
}

/// Đường (g), natri (mg) và chất xơ (g) của một khẩu phần đã ăn.
class NutrientAmounts {
  const NutrientAmounts(this.sugar, this.sodium, this.fiber);

  static const NutrientAmounts zero = NutrientAmounts(0, 0, 0);

  final double sugar;
  final double sodium;
  final double fiber;
}

/// Tổng dinh dưỡng của một ngày, dùng cho thống kê nhiều ngày.
class DayNutrition {
  const DayNutrition(
    this.day, {
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.sugar = 0,
    this.sodium = 0,
    this.fiber = 0,
    this.fruitGrams = 0,
    this.veggieGrams = 0,
    this.entries = 0,
  });

  final DateTime day;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final double sugar;
  final double sodium;
  final double fiber;

  /// Số gram trái cây / rau củ ăn theo định lượng trong ngày.
  final double fruitGrams;
  final double veggieGrams;

  /// Số dòng nhật ký; 0 nghĩa là ngày không ghi gì.
  final int entries;

  bool get hasData => entries > 0;

  /// Muối quy đổi từ natri (g).
  double get salt => saltGramsOf(sodium);
}

/// Một món góp nhiều nhất vào đường/muối/béo trong khoảng thời gian.
class FoodContribution {
  const FoodContribution(this.name, this.amount);

  final String name;
  final double amount;
}

/// Báo cáo dinh dưỡng nhiều ngày: từng ngày + các món đóng góp nhiều nhất.
class NutritionReport {
  const NutritionReport({
    required this.days,
    this.topSugar = const [],
    this.topSodium = const [],
    this.topFat = const [],
  });

  static const NutritionReport empty = NutritionReport(days: []);

  final List<DayNutrition> days;
  final List<FoodContribution> topSugar;
  final List<FoodContribution> topSodium;
  final List<FoodContribution> topFat;

  /// Chỉ các ngày có ghi nhật ký.
  List<DayNutrition> get loggedDays =>
      days.where((d) => d.hasData && d.calories > 0).toList();
}

class _DayAcc {
  int calories = 0;
  double protein = 0, carbs = 0, fat = 0, sugar = 0, sodium = 0, fiber = 0;
  double fruit = 0, veggie = 0;
  int entries = 0;
}

/// Truy vấn danh mục món ăn và nhật ký ăn uống.
///
/// Danh mục gồm:
///  - Món Việt Nam: đọc từ file Excel (assets/data/vn_foods.json).
///  - Món quốc tế: tra cứu USDA FoodData Central khi người dùng tìm kiếm,
///    kèm vài món có sẵn trong [NutritionStore] để dùng khi offline.
class NutritionRepository extends ChangeNotifier {
  NutritionRepository({
    NutritionStore? store,
    VietnamFoodSource? vietnam,
    UsdaFoodService? usda,
    IngredientSource? ingredientSource,
    SharedPreferences? prefs,
    KvStore? kv,
  })  : _prefs = prefs, // ignore: prefer_initializing_formals
        _kv = kv, // ignore: prefer_initializing_formals
        _store = store ?? InMemoryNutritionStore(),
        _ingredientSource = ingredientSource ?? IngredientSource(),
        _vietnam = vietnam ?? VietnamFoodSource(),
        _usda = usda ?? UsdaFoodService();

  final NutritionStore _store;
  final SharedPreferences? _prefs;
  final KvStore? _kv;
  final VietnamFoodSource _vietnam;
  final UsdaFoodService _usda;
  final IngredientSource _ingredientSource;

  // Nguyên liệu để ăn theo định lượng (gram), tách riêng khỏi danh mục món.
  List<Ingredient> _ingredients = const [];
  Map<String, Ingredient> _ingredientIndex = const {};
  Map<String, FoodItem> _catalogIndex = const {};

  List<FoodItem> _baseCatalog = const [];
  List<FoodItem> _customFoods = const [];
  List<FoodGroup> _groups = const [];
  bool _groupsReady = false;
  List<FoodItem> _catalog = const [];
  List<MealEntry> _todayEntries = const [];
  NutritionSummary _summary = NutritionSummary.empty;
  NutritionSummary _todaySummary = NutritionSummary.empty;
  int _todayWaterMl = 0;

  // Ngày đang xem trên tab "Hôm nay" (chỉ lấy phần ngày, bỏ giờ).
  DateTime _selectedDay = _dateOnly(DateTime.now());
  String? _userId;
  int _calorieGoal = NutritionSummary.empty.calorieGoal;

  // --- Giỏ món (chọn nhiều món rồi thêm một lần) ---
  final List<PortionedFood> _cart = [];

  // --- Gợi ý nhập nhanh ---
  List<MealEntry> _prevDayEntries = const [];
  List<FoodItem> _frequentFoods = const [];
  List<MealCombo> _combos = const [];

  // --- Nước uống của ngày đang xem ---
  int _waterMl = 0;

  /// Dung tích "1 cốc nước" (ml) do người dùng tự đặt, mặc định 250 ml.
  static const int defaultCupMl = 250;
  int _cupMl = defaultCupMl;
  int get cupMl => _cupMl;

  List<FoodItem> get catalog => _catalog;
  List<Ingredient> get ingredients => _ingredients;
  List<MealEntry> get todayEntries => _todayEntries;
  /// Tổng hợp dinh dưỡng của ngày đang chọn (`_selectedDay`).
  NutritionSummary get summary => _summary;

  /// Tổng hợp dinh dưỡng & nước uống **luôn thuộc hôm nay**, tách biệt khỏi
  /// ngày lịch sử đang xem trên tab Dinh dưỡng (`summary`, `waterMl`).
  NutritionSummary get todaySummary => _todaySummary;
  int get todayWaterMl => _todayWaterMl;
  bool get usdaConfigured => _usda.isConfigured;

  List<PortionedFood> get cart => List.unmodifiable(_cart);
  int get cartCount => _cart.length;
  int get cartCalories => _cart.fold(0, (sum, item) => sum + item.calories);

  /// Số phần của một món đang nằm trong giỏ (0 nếu chưa có).
  double cartPortionOf(String foodId) {
    for (final item in _cart) {
      if (item.food.id == foodId) return item.portion;
    }
    return 0;
  }

  /// Các món đã ăn ở ngày liền trước ngày đang xem.
  List<MealEntry> get previousDayEntries => _prevDayEntries;

  /// Món người dùng hay ăn nhất (60 ngày gần đây), nhiều lần nhất trước.
  List<FoodItem> get frequentFoods => _frequentFoods;

  List<MealCombo> get combos => _combos;

  /// Lượng nước (ml) đã uống trong ngày đang xem.
  int get waterMl => _waterMl;

  /// Các lần cộng/trừ nước của ngày đang xem (mới nhất ở cuối) để hoàn tác.
  final List<int> _waterLog = [];

  /// Lượng nước của lần thêm gần nhất, dùng làm mặc định cho lần sau.
  int _lastWaterStep = 250;
  int get lastWaterStep => _lastWaterStep;

  /// Còn lần thêm nước nào để hoàn tác không.
  bool get canUndoWater => _waterLog.isNotEmpty;

  /// Mục tiêu nước/ngày ≈ 33 ml mỗi kg thể trọng, làm tròn 100 ml.
  /// Nếu người dùng tự đặt mục tiêu nước thì dùng số đó thay cho công thức.
  static int? _customWaterGoalMl;
  static int? get customWaterGoalMl => _customWaterGoalMl;
  static String _waterGoalKey(String u) => 'hf_water_goal_v1_$u';

  /// Đặt mục tiêu nước (ml, 500–6000). Truyền null để quay về tự động.
  Future<void> setWaterGoal({required String userId, int? ml}) async {
    _customWaterGoalMl = ml?.clamp(500, 6000).toInt();
    if (_customWaterGoalMl == null) {
      await _remove(_waterGoalKey(userId));
    } else {
      await _write(_waterGoalKey(userId), '$_customWaterGoalMl');
    }
    notifyListeners();
  }

  static int waterGoalFor(double weightKg) {
    final custom = _customWaterGoalMl;
    if (custom != null) return custom;
    final ml = (weightKg * 33 / 100).round() * 100;
    return ml.clamp(1500, 4000).toInt();
  }

  /// Ngày đang được xem (đã bỏ phần giờ).
  DateTime get selectedDay => _selectedDay;
  bool get isToday => _selectedDay == _dateOnly(DateTime.now());
  bool get isFutureDay => _selectedDay.isAfter(_dateOnly(DateTime.now()));

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Tổng calo của [days] ngày liên tiếp kết thúc ở [endDay], xếp từ cũ đến mới.
  /// Ngày không có món nào trả về 0.
  Future<List<DayCalories>> caloriesLastDays(
    String userId,
    DateTime endDay, {
    int days = 7,
  }) async {
    final entries = await _store.allEntries(userId);
    final totals = <DateTime, int>{};
    for (final e in entries) {
      final d = _dateOnly(e.eatenAt);
      totals[d] = (totals[d] ?? 0) + e.calories;
    }
    final end = _dateOnly(endDay);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = DateTime(end.year, end.month, end.day - i);
          return DayCalories(day, totals[day] ?? 0);
        }(),
    ];
  }

  /// Dinh dưỡng của [days] ngày liên tiếp kết thúc ở [endDay], xếp từ cũ đến
  /// mới. Ngày không có món nào trả về toàn số 0 (`hasData == false`).
  Future<List<DayNutrition>> nutritionLastDays(
    String userId,
    DateTime endDay, {
    int days = 7,
  }) async {
    final report = await nutritionReport(userId, endDay, days: days);
    return report.days;
  }

  /// Báo cáo đầy đủ của [days] ngày kết thúc ở [endDay]: số liệu từng ngày và
  /// những món đóng góp nhiều đường/muối/béo nhất.
  Future<NutritionReport> nutritionReport(
    String userId,
    DateTime endDay, {
    int days = 7,
  }) async {
    final entries = await _store.allEntries(userId);
    final end = _dateOnly(endDay);
    final start = DateTime(end.year, end.month, end.day - (days - 1));
    final acc = <DateTime, _DayAcc>{};
    final sugarBy = <String, double>{};
    final sodiumBy = <String, double>{};
    final fatBy = <String, double>{};

    for (final e in entries) {
      final d = _dateOnly(e.eatenAt);
      if (d.isBefore(start) || d.isAfter(end)) continue;
      final a = acc.putIfAbsent(d, _DayAcc.new);
      final m = _microOf(e);
      a.calories += e.calories;
      a.protein += e.protein;
      a.carbs += e.carbs;
      a.fat += e.fat;
      a.sugar += m.sugar;
      a.sodium += m.sodium;
      a.fiber += m.fiber;
      a.entries += 1;
      final ing = ingredientOfFoodId(e.foodId);
      if (ing != null) {
        final g = gramsOfPortion(e.portion).toDouble();
        if (ing.isFruit) a.fruit += g;
        if (ing.group == 'Rau củ') a.veggie += g;
      }
      sugarBy[e.foodName] = (sugarBy[e.foodName] ?? 0) + m.sugar;
      sodiumBy[e.foodName] = (sodiumBy[e.foodName] ?? 0) + m.sodium;
      fatBy[e.foodName] = (fatBy[e.foodName] ?? 0) + e.fat;
    }

    List<FoodContribution> top(Map<String, double> by) {
      final list = [
        for (final e in by.entries)
          if (e.value > 0) FoodContribution(e.key, e.value),
      ]..sort((a, b) => b.amount.compareTo(a.amount));
      return list.take(3).toList();
    }

    final out = <DayNutrition>[
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = DateTime(end.year, end.month, end.day - i);
          final a = acc[day];
          if (a == null) return DayNutrition(day);
          return DayNutrition(
            day,
            calories: a.calories,
            protein: a.protein,
            carbs: a.carbs,
            fat: a.fat,
            sugar: a.sugar,
            sodium: a.sodium,
            fiber: a.fiber,
            fruitGrams: a.fruit,
            veggieGrams: a.veggie,
            entries: a.entries,
          );
        }(),
    ];
    return NutritionReport(
      days: out,
      topSugar: top(sugarBy),
      topSodium: top(sodiumBy),
      topFat: top(fatBy),
    );
  }

  /// Chuyển sang xem một ngày khác và nạp lại nhật ký của ngày đó.
  Future<void> selectDay(DateTime day) async {
    final next = _dateOnly(day);
    if (next != _selectedDay) _waterLog.clear();
    _selectedDay = next;
    final userId = _userId;
    if (userId == null) {
      notifyListeners();
      return;
    }
    await loadDay(userId: userId, calorieGoal: _calorieGoal);
  }

  /// Nạp danh mục món ăn (chỉ cần gọi một lần sau khi đăng nhập).
  Future<void> loadCatalog() async {
    List<FoodItem> vietnamese = const [];
    try {
      vietnamese = await _vietnam.load();
    } catch (e) {
      debugPrint('Không đọc được vn_foods.json: $e');
    }

    final seed = await _store.catalog();
    // Món Việt trong seed cũ bị thay bằng dữ liệu Excel; giữ lại món quốc tế
    // làm dữ liệu offline.
    final fallback = vietnamese.isEmpty
        ? seed
        : seed.where((f) => f.category != FoodCategory.vietnamese);

    _baseCatalog = List.unmodifiable([...vietnamese, ...fallback]);
    _rebuildCatalog();
    _seedGroups();

    try {
      _ingredients = await _ingredientSource.load();
      _ingredientIndex = {for (final i in _ingredients) i.id: i};
    } catch (e) {
      debugPrint('Không đọc được ingredients.json: $e');
    }
    // Danh mục vừa nạp xong: tính lại tổng ngày (bản ghi cũ cần tra danh mục).
    final userId = _userId;
    if (userId != null) {
      _summary = _buildSummary(_todayEntries, _calorieGoal);
      if (isToday) {
        _todaySummary = _summary;
      }
    }
    notifyListeners();
  }

  /// Danh mục hiển thị = món tự tạo + món tự nấu của người dùng + danh mục chung.
  void _rebuildCatalog() {
    _catalog = List.unmodifiable([
      ..._customFoods,
      for (final r in _recipes) r.toFoodItem(),
      ..._baseCatalog,
    ]);
    _catalogIndex = {for (final f in _catalog) f.id: f};
  }

  /// Nạp nhật ký của một ngày và tính sẵn phần tổng hợp.
  Future<void> loadDay({
    required String userId,
    required int calorieGoal,
    DateTime? day,
  }) async {
    // Không truyền [day] thì dùng ngày đang xem (mặc định là hôm nay).
    if (day != null) {
      final next = _dateOnly(day);
      if (next != _selectedDay) _waterLog.clear();
      _selectedDay = next;
    }
    _userId = userId;
    _calorieGoal = calorieGoal;
    _todayEntries = await _store.entriesByDay(userId, _selectedDay);
    _summary = _buildSummary(_todayEntries, calorieGoal);
    _waterMl = await _store.waterMl(userId, _selectedDay);
    await _refreshTodayCache(userId, calorieGoal);
    _cupMl = await _store.waterCupMl(userId) ?? defaultCupMl;
    _combos = await _store.combos(userId);
    _customWaterGoalMl = int.tryParse(_read(_waterGoalKey(userId)) ?? '');
    _loadExtras(userId);
    await _refreshSuggestions(userId);
    _checkCelebration(userId);
    notifyListeners();
  }

  /// Tính bữa hôm trước và danh sách món hay ăn cho thanh gợi ý nhập nhanh.
  Future<void> _refreshSuggestions(String userId) async {
    final all = await _store.allEntries(userId);
    final prev = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day - 1,
    );
    _prevDayEntries = all
        .where((e) => _dateOnly(e.eatenAt) == prev)
        .toList()
      ..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));

    final now = DateTime.now();
    final since = now.subtract(const Duration(days: 60));
    final counts = <String, int>{};
    final latest = <String, MealEntry>{};
    for (final e in all) {
      // Chỉ tính những bữa đã ăn, bỏ kế hoạch tương lai và dữ liệu quá cũ.
      if (e.eatenAt.isAfter(now) || e.eatenAt.isBefore(since)) continue;
      counts[e.foodId] = (counts[e.foodId] ?? 0) + 1;
      final cur = latest[e.foodId];
      if (cur == null || e.eatenAt.isAfter(cur.eatenAt)) latest[e.foodId] = e;
    }
    final ids = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        if (byCount != 0) return byCount;
        return latest[b]!.eatenAt.compareTo(latest[a]!.eatenAt);
      });
    _frequentFoods = [for (final id in ids.take(8)) foodFromEntry(latest[id]!)];

    // "Gần đây": các món khác nhau ăn gần nhất (mới nhất trước).
    final recent = latest.values.toList()
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    _recentFoods = [for (final e in recent.take(10)) foodFromEntry(e)];

    _achievements = computeAchievements(
      entries: all,
      calorieGoal: _calorieGoal,
      now: now,
    );
  }

  /// Dựng lại món từ một dòng nhật ký: ưu tiên món gốc trong danh mục, nếu
  /// không còn thì suy ngược dinh dưỡng của một phần từ chính dòng đó.
  FoodItem foodFromEntry(MealEntry entry) {
    for (final food in _catalog) {
      if (food.id == entry.foodId) return food;
    }
    final p = entry.portion > 0 ? entry.portion : 1.0;
    return FoodItem(
      id: entry.foodId,
      name: entry.foodName,
      category: FoodCategory.other,
      calories: (entry.calories / p).round(),
      protein: entry.protein / p,
      carbs: entry.carbs / p,
      fat: entry.fat / p,
      servingLabel: entry.isByGrams ? '100g' : '1 phần',
      sugar: _microOf(entry).sugar / p,
      sodium: _microOf(entry).sodium / p,
      fiber: _microOf(entry).fiber / p,
    );
  }

  /// Nguyên liệu tương ứng với món ăn theo gram (id dạng `ing_xxx`), nếu có.
  Ingredient? ingredientOfFoodId(String foodId) {
    if (!isIngredientFoodId(foodId) || foodId.length <= 4) return null;
    return _ingredientIndex[foodId.substring(4)];
  }

  /// Đường/natri/chất xơ của một dòng nhật ký. Bản ghi lưu từ phiên bản cũ
  /// (chưa có các số này) được tính lại từ danh mục hoặc bảng nguyên liệu.
  NutrientAmounts _microOf(MealEntry e) {
    if (e.hasMicro) return NutrientAmounts(e.sugar, e.sodium, e.fiber);
    final ing = ingredientOfFoodId(e.foodId);
    if (ing != null) {
      final g = gramsOfPortion(e.portion).toDouble();
      return NutrientAmounts(
        ing.sugarFor(g),
        ing.sodiumFor(g),
        ing.fiberFor(g),
      );
    }
    final food = _catalogIndex[e.foodId];
    if (food != null) {
      return NutrientAmounts(
        food.sugar * e.portion,
        food.sodium * e.portion,
        food.fiber * e.portion,
      );
    }
    return NutrientAmounts.zero;
  }

  /// Tìm món trong danh mục có sẵn (Excel + dữ liệu offline).
  List<FoodItem> search({
    String keyword = '',
    FoodCategory? category,
  }) {
    final query = _fold(keyword.trim());
    return _catalog.where((food) {
      final matchCategory = category == null || food.category == category;
      final matchKeyword = query.isEmpty || _fold(food.name).contains(query);
      return matchCategory && matchKeyword;
    }).toList();
  }

  /// Tìm nguyên liệu để ăn theo định lượng (bỏ dấu, lọc theo nhóm).
  List<Ingredient> searchIngredients({String keyword = '', String? group}) {
    final query = _fold(keyword.trim());
    return _ingredients.where((i) {
      final matchGroup = group == null || i.group == group;
      final matchKeyword = query.isEmpty || _fold(i.name).contains(query);
      return matchGroup && matchKeyword;
    }).toList();
  }

  /// Bỏ [grams] gram [ingredient] vào giỏ (1 phần = 100 g). Cùng nguyên liệu
  /// thì cộng dồn gram.
  void addIngredientToCart(Ingredient ingredient, int grams) {
    if (grams <= 0) return;
    addToCart(ingredient.toFoodItem(), portion: grams / 100);
  }

  /// Tra cứu món quốc tế trên USDA. Ném [UsdaException] khi lỗi mạng/key.
  Future<List<CatalogFood>> searchUsda(String keyword) =>
      _usda.search(keyword);

  /// Tên các món đã ăn trong một buổi, nối lại thành một dòng cho thẻ bữa ăn.
  String mealDescription(MealSlot slot) {
    final names = _todayEntries
        .where((entry) => entry.slot == slot)
        .map((entry) => entry.foodName)
        .toList();
    if (names.isEmpty) return 'Chưa thêm món ăn';
    return names.join(' + ');
  }

  /// Tổng năng lượng của một buổi ăn.
  int mealCalories(MealSlot slot) {
    return _todayEntries
        .where((entry) => entry.slot == slot)
        .fold(0, (sum, entry) => sum + entry.calories);
  }

  /// Thêm một món vào nhật ký.
  ///
  /// Trả về bản ghi vừa tạo để giao diện có thể hiển thị thông báo xác nhận.
  Future<MealEntry> addFood({
    required String userId,
    required FoodItem food,
    required MealSlot slot,
    required int calorieGoal,
    double portion = 1,
    DateTime? eatenAt,
    int? customCalories,
    String? photoPath,
  }) async {
    final entry = MealEntry.fromFood(
      id: 'meal-${DateTime.now().microsecondsSinceEpoch}',
      userId: userId,
      food: food,
      slot: slot,
      portion: portion,
      eatenAt: eatenAt ?? _eatenAtForSelectedDay(),
      caloriesOverride: customCalories,
    ).withNote(photoPath:photoPath);
    await _store.insertEntry(entry);
    await _shiftWater(userId, entry.eatenAt, entry.waterMl);
    await loadDay(userId: userId, calorieGoal: calorieGoal);
    return entry;
  }

  /// Món thêm khi đang xem ngày khác sẽ được ghi vào đúng ngày đó
  /// (giữ giờ hiện tại để sắp xếp trong ngày vẫn đúng thứ tự).
  DateTime _eatenAtForSelectedDay() {
    final now = DateTime.now();
    if (isToday) return now;
    return DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      now.hour,
      now.minute,
    );
  }

  Future<void> removeEntry({
    required String userId,
    required String entryId,
    required int calorieGoal,
  }) async {
    MealEntry? removed;
    for (final e in _todayEntries) {
      if (e.id == entryId) removed = e;
    }
    // Cập nhật giao diện ngay (vuốt để xóa cần dòng biến mất tức thì), rồi mới
    // ghi xuống kho.
    _todayEntries = _todayEntries.where((e) => e.id != entryId).toList();
    _summary = _buildSummary(_todayEntries, calorieGoal);
    if (isToday) _todaySummary = _summary;
    notifyListeners();
    await _store.deleteEntry(entryId);
    // Xóa đồ uống thì trừ lại lượng nước đã cộng khi thêm.
    if (removed != null) {
      await _shiftWater(userId, removed.eatenAt, -removed.waterMl);
    }
    await loadDay(userId: userId, calorieGoal: calorieGoal);
  }

  /// Khôi phục một dòng vừa xóa (nút "Hoàn tác").
  Future<void> restoreEntry({
    required MealEntry entry,
    required int calorieGoal,
  }) async {
    await _store.insertEntry(entry);
    await _shiftWater(entry.userId, entry.eatenAt, entry.waterMl);
    await loadDay(userId: entry.userId, calorieGoal: calorieGoal);
  }

  /// Đổi một dòng nhật ký sang món khác (giữ nguyên buổi, giờ và id).
  Future<void> replaceEntryFood({
    required MealEntry entry,
    required FoodItem food,
    required double portion,
    required int calorieGoal,
  }) async {
    final updated = MealEntry.fromFood(
      id: entry.id,
      userId: entry.userId,
      food: food,
      slot: entry.slot,
      eatenAt: entry.eatenAt,
      portion: portion,
    ).withNote(note: entry.note, photoPath: entry.photoPath);
    await _store.updateEntry(updated);
    await _shiftWater(
      entry.userId,
      entry.eatenAt,
      updated.waterMl - entry.waterMl,
    );
    await loadDay(userId: entry.userId, calorieGoal: calorieGoal);
  }

  // -------------------------------------------------------------------------
  // Thêm nhiều món một lúc: giỏ, combo, chép bữa hôm trước
  // -------------------------------------------------------------------------

  Future<void> addFoods({
    required String userId,
    required List<PortionedFood> items,
    required MealSlot slot,
    required int calorieGoal,
  }) async {
    if (items.isEmpty) return;
    final base = DateTime.now().microsecondsSinceEpoch;
    final eatenAt = _eatenAtForSelectedDay();
    var water = 0;
    for (var i = 0; i < items.length; i++) {
      final entry = MealEntry.fromFood(
        id: 'meal-${base + i}',
        userId: userId,
        food: items[i].food,
        slot: slot,
        portion: items[i].portion,
        eatenAt: eatenAt,
      );
      water += entry.waterMl;
      await _store.insertEntry(entry);
    }
    await _shiftWater(userId, eatenAt, water);
    await loadDay(userId: userId, calorieGoal: calorieGoal);
  }

  void addToCart(FoodItem food, {double portion = 1}) {
    final i = _cart.indexWhere((c) => c.food.id == food.id);
    if (i >= 0) {
      _cart[i] = _cart[i].copyWith(portion: _cart[i].portion + portion);
    } else {
      _cart.add(PortionedFood(food, portion));
    }
    notifyListeners();
  }

  /// Đặt số phần của một món trong giỏ; `<= 0` thì bỏ món khỏi giỏ.
  void setCartPortion(String foodId, double portion) {
    final i = _cart.indexWhere((c) => c.food.id == foodId);
    if (i < 0) return;
    if (portion <= 0) {
      _cart.removeAt(i);
    } else {
      _cart[i] = _cart[i].copyWith(portion: portion);
    }
    notifyListeners();
  }

  void clearCart() {
    if (_cart.isEmpty) return;
    _cart.clear();
    notifyListeners();
  }

  /// "Thêm tất cả vào bữa": ghi mọi món trong giỏ vào [slot] rồi dọn giỏ.
  Future<void> commitCart({
    required String userId,
    required MealSlot slot,
    required int calorieGoal,
  }) async {
    final items = List<PortionedFood>.of(_cart);
    _cart.clear();
    await addFoods(
      userId: userId,
      items: items,
      slot: slot,
      calorieGoal: calorieGoal,
    );
  }

  /// Các dòng của [slot] ở ngày liền trước (để hiện nút "Ăn lại").
  List<MealEntry> previousDayMeal(MealSlot slot) =>
      _prevDayEntries.where((e) => e.slot == slot).toList();

  /// Chép nguyên bữa [slot] của ngày trước sang ngày đang xem. Trả về số món.
  Future<int> repeatPreviousDay({
    required String userId,
    required MealSlot slot,
    required int calorieGoal,
  }) async {
    final source = previousDayMeal(slot);
    if (source.isEmpty) return 0;
    final base = DateTime.now().microsecondsSinceEpoch;
    final eatenAt = _eatenAtForSelectedDay();
    var water = 0;
    for (var i = 0; i < source.length; i++) {
      water += source[i].waterMl;
      await _store.insertEntry(
        source[i]
            .copyWith(id: 'meal-${base + i}', eatenAt: eatenAt)
            .withNote(),
      );
    }
    await _shiftWater(userId, eatenAt, water);
    await loadDay(userId: userId, calorieGoal: calorieGoal);
    return source.length;
  }

  // --- Combo ---

  Future<void> saveCombo({
    required String userId,
    required String name,
    required List<PortionedFood> items,
  }) async {
    if (items.isEmpty) return;
    await _store.saveCombo(
      MealCombo(
        id: 'combo-${DateTime.now().microsecondsSinceEpoch}',
        userId: userId,
        name: name.trim().isEmpty ? 'Combo của tôi' : name.trim(),
        items: List.of(items),
      ),
    );
    _combos = await _store.combos(userId);
    notifyListeners();
  }

  Future<void> deleteCombo({
    required String userId,
    required String comboId,
  }) async {
    await _store.deleteCombo(comboId);
    _combos = await _store.combos(userId);
    notifyListeners();
  }

  Future<void> addCombo({
    required String userId,
    required MealCombo combo,
    required MealSlot slot,
    required int calorieGoal,
  }) {
    return addFoods(
      userId: userId,
      items: combo.items,
      slot: slot,
      calorieGoal: calorieGoal,
    );
  }

  // --- Nước uống ---

  /// Cộng/trừ lượng nước của một ngày do việc thêm/xóa/sửa đồ uống.
  /// Khác [addWater]: không đi vào danh sách hoàn tác của nút uống nước.
  Future<void> _shiftWater(String userId, DateTime day, int deltaMl) async {
    if (deltaMl == 0) return;
    final d = _dateOnly(day);
    final current = await _store.waterMl(userId, d);
    final next = (current + deltaMl).clamp(0, 10000).toInt();
    await _store.setWaterMl(userId, d, next);
  }

  /// Lượng nước (ml) mà các món trong [items] sẽ cộng vào mục nước uống.
  static int waterOf(Iterable<PortionedFood> items) => items.fold(
        0,
        (sum, item) => sum + (drinkMlOf(item.food) * item.portion).round(),
      );

  /// Đặt dung tích "1 cốc nước" (ml), được lưu cho lần sau.
  Future<void> setCupMl({required String userId, required int ml}) async {
    _cupMl = ml.clamp(50, 2000).toInt();
    notifyListeners();
    await _store.setWaterCupMl(userId, _cupMl);
  }

  /// Cộng/trừ nước của ngày đang xem (ví dụ +250 ml mỗi lần bấm ly nước).
  Future<void> addWater({required String userId, required int deltaMl}) async {
    final before = _waterMl;
    _waterMl = (_waterMl + deltaMl).clamp(0, 10000).toInt();
    final applied = _waterMl - before;
    if (applied != 0) {
      _waterLog.add(applied);
      if (applied > 0) _lastWaterStep = applied;
    }
    notifyListeners();
    await _store.setWaterMl(userId, _selectedDay, _waterMl);
    if (isToday) {
      _todayWaterMl = _waterMl;
    }
  }

  Future<void> _refreshTodayCache(String userId, int calorieGoal) async {
    final today = _dateOnly(DateTime.now());
    if (_selectedDay == today) {
      _todaySummary = _summary;
      _todayWaterMl = _waterMl;
      return;
    }
    final realTodayEntries = await _store.entriesByDay(userId, today);
    _todaySummary = _buildSummary(realTodayEntries, calorieGoal);
    _todayWaterMl = await _store.waterMl(userId, today);
  }

  /// Hoàn tác lần thêm/bớt nước gần nhất. Trả về số ml đã hoàn tác (có dấu).
  Future<int> undoWater({required String userId}) async {
    if (_waterLog.isEmpty) return 0;
    final last = _waterLog.removeLast();
    _waterMl = (_waterMl - last).clamp(0, 10000).toInt();
    notifyListeners();
    await _store.setWaterMl(userId, _selectedDay, _waterMl);
    if (isToday) _todayWaterMl = _waterMl;
    return last;
  }

  /// Lượng nước của [days] ngày liên tiếp kết thúc ở [endDay], xếp từ cũ đến mới.
  /// Ngày không uống trả về 0.
  Future<List<DayWater>> waterLastDays(
    String userId,
    DateTime endDay, {
    int days = 7,
  }) async {
    final all = await _store.allWater(userId);
    final end = _dateOnly(endDay);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = DateTime(end.year, end.month, end.day - i);
          return DayWater(day, all[day] ?? 0);
        }(),
    ];
  }

  // -------------------------------------------------------------------------
  // Cài đặt phụ lưu bằng shared_preferences (theo từng người dùng):
  // yêu thích, công thức tự nấu, chế độ ăn, mục tiêu macro, mốc ăn mừng.
  // Không có prefs (kiểm thử) thì giữ trong bộ nhớ tạm.
  // -------------------------------------------------------------------------

  final Map<String, String> _mem = {};

  /// Máy mới/cài lại app: kéo dữ liệu dinh dưỡng của [userId] từ Firestore về SQLite
  /// (mặc định chỉ khi máy chưa có dữ liệu; [force] thì gộp cả bản ghi còn thiếu). Gọi trước [loadDay]. Không có đám mây thì bỏ qua.
  Future<void> restoreFromCloud(String userId, {bool force = false}) async {
    final s = _store;
    if (s is SqfliteNutritionStore) await s.restoreFromCloud(userId, force: force);
  }

  /// Đẩy bù các bản ghi dinh dưỡng/nước còn đang chờ (`synced = 0`) lên Cloud Firestore.
  Future<int> syncPending(String userId) async {
    final s = _store;
    if (s is SqfliteNutritionStore) return s.syncPending(userId);
    return 0;
  }

  String? _read(String key) =>
      _kv != null ? _kv.get(key) : (_prefs != null ? _prefs.getString(key) : _mem[key]);

  Future<void> _write(String key, String value) async {
    if (_kv != null) {
      await _kv.set(key, value);
    } else if (_prefs != null) {
      await _prefs.setString(key, value);
    } else {
      _mem[key] = value;
    }
  }

  Future<void> _remove(String key) async {
    if (_kv != null) {
      await _kv.remove(key);
    } else if (_prefs != null) {
      await _prefs.remove(key);
    } else {
      _mem.remove(key);
    }
  }

  static String _favKey(String u) => 'hf_fav_v1_$u';
  static String _recipeKey(String u) => 'hf_recipes_v1_$u';
  static String _customKey(String u) => 'hf_custom_foods_v1_$u';
  static String _groupKey(String u) => 'hf_food_groups_v1_$u';
  static String _modeKey(String u) => 'hf_diet_mode_v1_$u';
  static String _macroKey(String u) => 'hf_macro_goal_v1_$u';
  static String _celebKey(String u) => 'hf_goal_celebrated_v1_$u';
  static const String _plannerCheckedKeyPrefix = 'hf_meal_planner_checked_v1';

  List<FoodItem> _favorites = const [];
  List<FoodItem> _recentFoods = const [];
  List<Recipe> _recipes = const [];
  DietMode? _dietModeOverride;
  MacroGoalConfig? _macroConfig;
  MealPlannerProfile? _mealPlannerProfile;
  NutritionAchievements _achievements = NutritionAchievements.empty;
  bool _pendingCelebration = false;

  MealPlannerProfile? get mealPlannerProfile => _mealPlannerProfile;

  List<T> _decodeList<T>(String? raw, T Function(Map<String, Object?>) build) {
    if (raw == null || raw.isEmpty) return <T>[];
    try {
      final out = <T>[];
      for (final item in jsonDecode(raw) as List<dynamic>) {
        try {
          out.add(build(Map<String, Object?>.from(item as Map)));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return <T>[];
    }
  }

  void _loadExtras(String userId) {
    _favorites = _decodeList(_read(_favKey(userId)), FoodItem.fromMap);
    _recipes = _decodeList(_read(_recipeKey(userId)), Recipe.fromMap);
    _customFoods = _decodeList(_read(_customKey(userId)), FoodItem.fromMap);
    final rawGroups = _read(_groupKey(userId));
    _groupsReady = rawGroups != null;
    _groups = _decodeList(rawGroups, FoodGroup.fromMap);
    _rebuildCatalog();
    _seedGroups();

    final mode = _read(_modeKey(userId));
    _dietModeOverride = mode == null ? null : DietMode.fromStoreName(mode);

    final macro = _read(_macroKey(userId));
    if (macro == null || macro.isEmpty) {
      _macroConfig = null;
    } else {
      try {
        _macroConfig = MacroGoalConfig.fromMap(
          Map<String, Object?>.from(jsonDecode(macro) as Map),
        );
      } catch (_) {
        _macroConfig = null;
      }
    }

    _mealPlannerProfile = loadMealPlannerProfile(userId: userId);
  }

  /// Mỗi tài khoản có hồ sơ riêng, kể cả khi dùng chung thiết bị.
  MealPlannerProfile? loadMealPlannerProfile({String? userId}) {
    final uid = (userId != null && userId.isNotEmpty) ? userId : _userId;
    final raw = _read(MealPlannerProfile.storageKeyForUser(uid));
    if (raw == null || raw.isEmpty) return null;
    try {
      return MealPlannerProfile.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveMealPlannerProfile(
    MealPlannerProfile profile, {
    String? userId,
  }) async {
    final uid = (userId != null && userId.isNotEmpty)
        ? userId
        : (_userId?.isNotEmpty == true
              ? _userId
              : (profile.userId?.isNotEmpty == true ? profile.userId : null));
    final saved = profile.copyWith(
      userId: uid,
      clearUserId: uid == null,
      updatedAt: DateTime.now(),
    );
    _mealPlannerProfile = saved;
    notifyListeners();
    final encoded = saved.toJson();
    await _write(MealPlannerProfile.storageKeyForUser(uid), encoded);
  }

  /// Đọc danh sách khóa nguyên liệu đã đánh dấu mua xong trong Smart Meal Planner.
  Set<String> loadMealPlannerGroceryChecked({String? userId}) {
    final uid = (userId != null && userId.isNotEmpty) ? userId : _userId;
    final raw = _read(uid != null && uid.isNotEmpty
        ? '${_plannerCheckedKeyPrefix}_$uid'
        : _plannerCheckedKeyPrefix);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return decoded.map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// Lưu danh sách khóa nguyên liệu đã đánh dấu mua xong trong Smart Meal Planner.
  Future<void> saveMealPlannerGroceryChecked(
    Set<String> keys, {
    String? userId,
  }) async {
    final uid = (userId != null && userId.isNotEmpty) ? userId : _userId;
    final sorted = keys.toList()..sort();
    final encoded = jsonEncode(sorted);
    await _write(uid != null && uid.isNotEmpty
        ? '${_plannerCheckedKeyPrefix}_$uid'
        : _plannerCheckedKeyPrefix, encoded);
  }

  // --- Yêu thích / gần đây ---

  List<FoodItem> get favoriteFoods => _favorites;
  List<FoodItem> get recentFoods => _recentFoods;

  bool isFavorite(String foodId) => _favorites.any((f) => f.id == foodId);

  Future<void> toggleFavorite(FoodItem food) async {
    final userId = _userId;
    if (userId == null) return;
    if (isFavorite(food.id)) {
      _favorites = _favorites.where((f) => f.id != food.id).toList();
    } else {
      _favorites = [food, ..._favorites];
    }
    notifyListeners();
    await _write(
      _favKey(userId),
      jsonEncode([for (final f in _favorites) f.toMap()]),
    );
  }

  // --- Món tự nấu (công thức) ---

  List<Recipe> get recipes => _recipes;

  /// Lưu (hoặc ghi đè nếu truyền [id]) một công thức. Món sinh ra xuất hiện
  /// ngay trong danh mục tìm kiếm.
  Future<Recipe> saveRecipe({
    required String userId,
    required String name,
    required int servings,
    required List<RecipeItem> items,
    String? id,
  }) async {
    final recipe = Recipe(
      id: id ?? '${DateTime.now().microsecondsSinceEpoch}',
      userId: userId,
      name: name.trim().isEmpty ? 'Món tự nấu' : name.trim(),
      servings: servings < 1 ? 1 : servings,
      items: List.of(items),
    );
    _recipes = [
      recipe,
      ..._recipes.where((r) => r.id != recipe.id),
    ];
    _rebuildCatalog();
    notifyListeners();
    await _write(
      _recipeKey(userId),
      jsonEncode([for (final r in _recipes) r.toMap()]),
    );
    return recipe;
  }

  Future<void> deleteRecipe(String recipeId) async {
    final userId = _userId;
    if (userId == null) return;
    _recipes = _recipes.where((r) => r.id != recipeId).toList();
    _rebuildCatalog();
    notifyListeners();
    await _write(
      _recipeKey(userId),
      jsonEncode([for (final r in _recipes) r.toMap()]),
    );
  }

  // --- Món tự tạo của người dùng (đồ ăn / đồ uống, kể cả 0 kcal như Coca Zero) ---

  static const String customFoodIdPrefix = 'custom-';
  static bool isCustomFoodId(String foodId) =>
      foodId.startsWith(customFoodIdPrefix);

  /// Giới hạn năng lượng hợp lý cho một khẩu phần món tự tạo.
  static const int maxCustomFoodKcal = 5000;

  List<FoodItem> get customFoods => List.unmodifiable(_customFoods);

  /// Lưu hoặc cập nhật món do người dùng tự thêm.
  ///
  /// Hỗ trợ `calories >= 0` (0 kcal cho Coca Zero...). Nếu bỏ trống đạm/carb/béo
  /// mà calo > 0 thì tự chia macro cân đối theo nhóm món.
  /// Đồ uống ([isDrink]) ghi dung tích [drinkMl] vào nhãn khẩu phần để mỗi lần
  /// thêm sẽ tự cộng ml vào lượng nước (xem [drinkMlOf]). Đồ ăn được xếp vào
  /// các danh mục [groupIds].
  Future<FoodItem> saveCustomFood({
    required String userId,
    required String name,
    required int calories,
    FoodCategory category = FoodCategory.other,
    bool isDrink = false,
    int drinkMl = 250,
    String servingLabel = '1 phần',
    double protein = 0,
    double carbs = 0,
    double fat = 0,
    double sugar = 0,
    double fiber = 0,
    double sodium = 0,
    Set<String> groupIds = const {},
    String? id,
  }) async {
    final cat = isDrink ? FoodCategory.drink : category;
    final safeCal = calories < 0 ? 0 : calories;
    var p = protein < 0 ? 0.0 : protein;
    var c = carbs < 0 ? 0.0 : carbs;
    var f = fat < 0 ? 0.0 : fat;

    if (safeCal > 0 && p == 0 && c == 0 && f == 0) {
      if (cat == FoodCategory.drink) {
        p = double.parse(((safeCal * 0.05) / 4).toStringAsFixed(1));
        c = double.parse(((safeCal * 0.90) / 4).toStringAsFixed(1));
        f = double.parse(((safeCal * 0.05) / 9).toStringAsFixed(1));
      } else {
        p = double.parse(((safeCal * 0.22) / 4).toStringAsFixed(1));
        c = double.parse(((safeCal * 0.48) / 4).toStringAsFixed(1));
        f = double.parse(((safeCal * 0.30) / 9).toStringAsFixed(1));
      }
    }

    final label = isDrink
        ? '$drinkMl ml'
        : (servingLabel.trim().isEmpty ? '1 phần' : servingLabel.trim());
    final food = FoodItem(
      id: id ?? '$customFoodIdPrefix${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      category: cat,
      calories: safeCal,
      protein: p,
      carbs: c,
      fat: f,
      servingLabel: label,
      sugar: sugar < 0 ? 0 : sugar,
      sodium: sodium < 0 ? 0 : sodium,
      fiber: fiber < 0 ? 0 : fiber,
    );

    _customFoods = [
      food,
      ..._customFoods.where((item) => item.id != food.id),
    ];
    _rebuildCatalog();
    if (!isDrink) {
      for (final g in _groups) {
        if (groupIds.contains(g.id)) g.foodIds.add(food.id);
      }
    }
    notifyListeners();
    await _store.saveFoodItem(food, userId: userId);
    await _write(
      _customKey(userId),
      jsonEncode([for (final item in _customFoods) item.toMap()]),
    );
    if (!isDrink && groupIds.isNotEmpty) await _saveGroups();
    return food;
  }

  Future<void> deleteCustomFood(String foodId) async {
    final userId = _userId;
    if (userId == null) return;
    _customFoods = _customFoods.where((f) => f.id != foodId).toList();
    _rebuildCatalog();
    notifyListeners();
    await _store.deleteFoodItem(foodId, userId: userId);
    await _write(
      _customKey(userId),
      jsonEncode([for (final item in _customFoods) item.toMap()]),
    );
  }

  /// Ước lượng thông minh calo & macro khi người dùng chưa biết số calo chính xác.
  ({int calories, double protein, double carbs, double fat, String reason})
      estimateCustomFood({
    required String name,
    required FoodCategory category,
    String cookingStyle = 'normal',
    String portionSize = 'medium',
  }) {
    final folded = _fold(name.trim());
    const zeroHints = [
      'zero',
      'khong duong',
      'no sugar',
      '0 calo',
      '0 kcal',
      'nuoc loc',
      'nuoc suoi',
      'tra da',
    ];
    if (zeroHints.any(folded.contains)) {
      return (
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        reason: 'Nhận diện đồ uống/món không đường (0 kcal).',
      );
    }

    final styleFactor = switch (cookingStyle) {
      'light' => 0.85,
      'stir_fry' => 1.2,
      'fried' => 1.35,
      _ => 1.0,
    };
    final sizeFactor = switch (portionSize) {
      'small' => 0.75,
      'large' => 1.3,
      _ => 1.0,
    };

    // So khớp mờ với danh mục món có sẵn (ưu tiên khớp nhiều từ khóa nhất).
    final tokens = folded
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toList();
    final matched = <FoodItem>[];
    if (tokens.isNotEmpty) {
      for (final item in _baseCatalog) {
        final itemName = _fold(item.name);
        if (itemName.contains(folded) ||
            tokens.every((t) => itemName.contains(t))) {
          matched.add(item);
        }
      }
      if (matched.isEmpty) {
        for (final item in _baseCatalog) {
          final itemName = _fold(item.name);
          if (tokens.any((t) => itemName.contains(t))) {
            matched.add(item);
          }
        }
      }
    }

    double round1(double v) => (v * 10).round() / 10;

    if (matched.isNotEmpty) {
      final sample = matched.take(3).toList();
      final avgCal = sample.fold(0, (s, f) => s + f.calories) / sample.length;
      final avgP = sample.fold(0.0, (s, f) => s + f.protein) / sample.length;
      final avgC = sample.fold(0.0, (s, f) => s + f.carbs) / sample.length;
      final avgF = sample.fold(0.0, (s, f) => s + f.fat) / sample.length;
      final factor = styleFactor * sizeFactor;
      return (
        calories: (avgCal * factor).round(),
        protein: round1(avgP * factor),
        carbs: round1(avgC * factor),
        fat: round1(avgF * factor),
        reason: 'Tham khảo từ "${sample.first.name}" theo cỡ phần và cách nấu.',
      );
    }

    final baseCal = switch (category) {
      FoodCategory.vietnamese => 420,
      FoodCategory.asian => 480,
      FoodCategory.drink => 140,
      FoodCategory.other => 220,
    };
    final estCal = (baseCal * styleFactor * sizeFactor).round();
    final pPct = category == FoodCategory.drink ? 0.05 : 0.22;
    final cPct = category == FoodCategory.drink ? 0.90 : 0.48;
    final fPct = category == FoodCategory.drink ? 0.05 : 0.30;

    return (
      calories: estCal,
      protein: round1((estCal * pPct) / 4),
      carbs: round1((estCal * cPct) / 4),
      fat: round1((estCal * fPct) / 9),
      reason: 'Ước lượng chuẩn cho nhóm ${category.label} theo khẩu phần đã chọn.',
    );
  }

  // --- Danh mục món (nhiều–nhiều) ---

  List<FoodGroup> get groups => _groups;

  /// Các món trong [group], theo thứ tự của danh mục chung.
  List<FoodItem> foodsInGroup(FoodGroup group) =>
      [for (final f in _catalog) if (group.foodIds.contains(f.id)) f];

  /// Lần đầu (chưa có dữ liệu): xếp sẵn món Việt vào các danh mục mẫu theo tên.
  void _seedGroups() {
    final userId = _userId;
    if (_groupsReady || userId == null || _baseCatalog.isEmpty) return;
    _groupsReady = true;
    _groups = [
      for (final e in kDefaultGroupKeywords.entries)
        FoodGroup(
          id: 'g-${_fold(e.key).replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
          name: e.key,
          foodIds: {
            for (final f in _baseCatalog)
              if (e.value.any((k) => matchesGroupKeyword(f.name.toLowerCase(), k)))
                f.id,
          },
        ),
    ];
    _saveGroups();
  }

  Future<void> _saveGroups() {
    final userId = _userId;
    if (userId == null) return Future.value();
    return _write(
      _groupKey(userId),
      jsonEncode([for (final g in _groups) g.toMap()]),
    );
  }

  /// Thêm danh mục mới; trùng tên (không phân biệt hoa/thường, dấu) thì dùng lại.
  Future<FoodGroup> addGroup(String name) async {
    final clean = name.trim();
    final key = _fold(clean);
    for (final g in _groups) {
      if (_fold(g.name) == key) return g;
    }
    final group = FoodGroup(id: 'g-${DateTime.now().microsecondsSinceEpoch}', name: clean);
    _groups = [..._groups, group];
    notifyListeners();
    await _saveGroups();
    return group;
  }

  Future<void> deleteGroup(String groupId) async {
    _groups = _groups.where((g) => g.id != groupId).toList();
    notifyListeners();
    await _saveGroups();
  }

  /// Thêm/bớt một món trong một danh mục.
  Future<void> setFoodInGroup(String foodId, FoodGroup group, bool member) async {
    member ? group.foodIds.add(foodId) : group.foodIds.remove(foodId);
    notifyListeners();
    await _saveGroups();
  }

  // --- Chế độ ăn và mục tiêu macro ---

  DietMode? get dietModeOverride => _dietModeOverride;
  MacroGoalConfig? get macroConfig => _macroConfig;

  /// Chế độ đang dùng: lựa chọn riêng nếu có, không thì theo mục tiêu sức khỏe
  /// trong hồ sơ.
  DietMode effectiveDietMode(String healthGoal) =>
      _dietModeOverride ?? DietMode.fromHealthGoal(healthGoal);

  /// Đặt chế độ ăn; `null` để quay về theo hồ sơ.
  Future<void> setDietMode(DietMode? mode) async {
    final userId = _userId;
    if (userId == null) return;
    _dietModeOverride = mode;
    notifyListeners();
    if (mode == null) {
      await _remove(_modeKey(userId));
    } else {
      await _write(_modeKey(userId), mode.storeName);
    }
  }

  /// Đặt mục tiêu macro tự chọn; `null` để dùng tỉ lệ của chế độ ăn.
  Future<void> setMacroConfig(MacroGoalConfig? config) async {
    final userId = _userId;
    if (userId == null) return;
    _macroConfig = config;
    notifyListeners();
    if (config == null) {
      await _remove(_macroKey(userId));
    } else {
      await _write(_macroKey(userId), jsonEncode(config.toMap()));
    }
  }

  MacroTargets macroTargets(String healthGoal) => resolveMacroTargets(
        calorieGoal: _summary.calorieGoal,
        mode: effectiveDietMode(healthGoal),
        custom: _macroConfig,
      );

  NutrientLimits nutrientLimits(String healthGoal) =>
      effectiveDietMode(healthGoal).limitsFor(_summary.calorieGoal);

  // --- Chuỗi ngày và huy hiệu ---

  NutritionAchievements get achievements => _achievements;

  /// Hôm nay vừa đạt mục tiêu lần đầu? Trả về `true` đúng một lần để giao
  /// diện phát âm thanh/hiện chúc mừng.
  bool takePendingCelebration() {
    final pending = _pendingCelebration;
    _pendingCelebration = false;
    return pending;
  }

  void _checkCelebration(String userId) {
    if (!isToday || !_achievements.todayGoalReached) return;
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    if (_read(_celebKey(userId)) == today) return;
    _pendingCelebration = true;
    _write(_celebKey(userId), today);
  }

  // --- Gợi ý bữa theo calo còn lại ---

  /// Gợi ý món cho phần calo/đạm còn lại của ngày đang xem.
  List<MealSuggestion> mealSuggestions(String healthGoal) {
    final remainingKcal = _summary.remainingCalories;
    final remainingProtein =
        macroTargets(healthGoal).proteinG - _summary.protein;
    return MealSuggester.suggest(
      catalog: _catalog,
      remainingKcal: remainingKcal,
      remainingProtein: remainingProtein,
      eatenFoodIds: {for (final e in _todayEntries) e.foodId},
      mode: effectiveDietMode(healthGoal),
      plannerProfile: _mealPlannerProfile,
    );
  }

  // --- Ghi chú và ảnh cho từng dòng ---

  /// Đặt ghi chú/ảnh của một dòng nhật ký (null/rỗng để xóa).
  Future<void> updateEntryNote(
    MealEntry entry, {
    String? note,
    String? photoPath,
  }) async {
    await _store.updateEntry(entry.withNote(note: note, photoPath: photoPath));
    await loadDay(userId: entry.userId, calorieGoal: _calorieGoal);
  }

  // --- Báo cáo ---

  /// Các dòng nhật ký từ ngày [from] đến hết ngày [to] (cũ đến mới).
  Future<List<MealEntry>> entriesInRange(
    String userId,
    DateTime from,
    DateTime to,
  ) async {
    final start = _dateOnly(from);
    final end = _dateOnly(to).add(const Duration(days: 1));
    final all = await _store.allEntries(userId);
    return all
        .where((e) => !e.eatenAt.isBefore(start) && e.eatenAt.isBefore(end))
        .toList()
      ..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
  }

  /// Mục tiêu calo hiện tại (dùng cho báo cáo).
  int get calorieGoal => _calorieGoal;

  /// Đồng bộ ngay mục tiêu calo (và chế độ ăn tùy chọn) khi người dùng thay đổi
  /// hồ sơ, cân nặng, chiều cao hoặc mục tiêu mà không cần mở lại màn Dinh dưỡng.
  Future<void> syncWithUserProfile(
    User user, {
    DietMode? dietModeOverride,
  }) async {
    final targetCal = user.dailyCalorieGoal > 0 ? user.dailyCalorieGoal : 2000;
    var changed = false;
    if (_calorieGoal != targetCal) {
      _calorieGoal = targetCal;
      _summary = _buildSummary(_todayEntries, _calorieGoal);
      if (isToday) _todaySummary = _summary;
      changed = true;
    }
    if (dietModeOverride != null && _dietModeOverride != dietModeOverride) {
      _dietModeOverride = dietModeOverride;
      if (_userId != null) {
        await _write(_modeKey(_userId!), dietModeOverride.storeName);
      }
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void clear() {
    _todayEntries = const [];
    _summary = NutritionSummary.empty;
    _todaySummary = NutritionSummary.empty;
    _todayWaterMl = 0;
    _cart.clear();
    _prevDayEntries = const [];
    _frequentFoods = const [];
    _combos = const [];
    _waterMl = 0;
    _cupMl = defaultCupMl;
    _waterLog.clear();
    _selectedDay = _dateOnly(DateTime.now());
    _userId = null;
    _favorites = const [];
    _recentFoods = const [];
    _recipes = const [];
    _customFoods = const [];
    _groups = const [];
    _groupsReady = false;
    _dietModeOverride = null;
    _customWaterGoalMl = null;
    _macroConfig = null;
    _mealPlannerProfile = null;
    _achievements = NutritionAchievements.empty;
    _pendingCelebration = false;
    _rebuildCatalog();
    notifyListeners();
  }

  /// Bỏ dấu tiếng Việt để gõ "pho bo" vẫn tìm ra "Phở Bò".
  static String _fold(String input) {
    const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      final i = from.indexOf(ch);
      buffer.write(i >= 0 ? to[i] : ch);
    }
    return buffer.toString();
  }

  NutritionSummary _buildSummary(
    List<MealEntry> entries,
    int calorieGoal,
  ) {
    var calories = 0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    var sugar = 0.0;
    var sodium = 0.0;
    var fiber = 0.0;
    for (final entry in entries) {
      calories += entry.calories;
      protein += entry.protein;
      carbs += entry.carbs;
      fat += entry.fat;
      final m = _microOf(entry);
      sugar += m.sugar;
      sodium += m.sodium;
      fiber += m.fiber;
    }
    return NutritionSummary(
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      calorieGoal: calorieGoal,
      sugar: sugar,
      sodium: sodium,
      fiber: fiber,
    );
  }
}
