import '../models/meal_combo.dart';
import '../models/nutrition.dart';

/// Lớp lưu trữ dinh dưỡng: danh mục món ăn và nhật ký ăn uống.
abstract class NutritionStore {
  /// Danh mục món ăn dùng chung và món tự tạo lưu trong kho.
  Future<List<FoodItem>> catalog();

  Future<FoodItem?> findFood(String foodId);

  /// Lưu hoặc cập nhật một món ăn trực tiếp vào kho (`food_items`).
  Future<void> saveFoodItem(FoodItem food, {String? userId}) async {}

  /// Xóa một món ăn khỏi kho (`food_items`).
  Future<void> deleteFoodItem(String foodId, {String? userId}) async {}

  /// Các món người dùng đã ăn trong một ngày.
  Future<List<MealEntry>> entriesByDay(String userId, DateTime day);

  Future<List<MealEntry>> allEntries(String userId);

  Future<void> insertEntry(MealEntry entry);

  Future<void> deleteEntry(String entryId);

  /// Ghi đè một bản ghi đã có (đổi món/khẩu phần tại chỗ). Cùng `id`.
  Future<void> updateEntry(MealEntry entry);

  /// Combo bữa ăn người dùng đã lưu.
  Future<List<MealCombo>> combos(String userId);

  Future<void> saveCombo(MealCombo combo);

  Future<void> deleteCombo(String comboId);

  /// Lượng nước đã uống (ml) trong một ngày.
  Future<int> waterMl(String userId, DateTime day);

  Future<void> setWaterMl(String userId, DateTime day, int ml);

  /// Toàn bộ lượng nước theo ngày của một người dùng (ngày chưa uống thì không có).
  Future<Map<DateTime, int>> allWater(String userId);

  /// Dung tích "1 cốc nước" (ml) do người dùng tự đặt; `null` nếu chưa đặt.
  Future<int?> waterCupMl(String userId);

  Future<void> setWaterCupMl(String userId, int ml);
}

/// Đọc các khóa dạng `userId|yyyy-mm-dd` của [userId] thành map theo ngày.
Map<DateTime, int> parseWaterDays(String userId, Map<String, int> raw) {
  final prefix = '$userId|';
  final out = <DateTime, int>{};
  for (final e in raw.entries) {
    if (!e.key.startsWith(prefix)) continue;
    final parts = e.key.substring(prefix.length).split('-');
    if (parts.length != 3) continue;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) continue;
    out[DateTime(y, m, d)] = e.value;
  }
  return out;
}

/// Khóa theo (người dùng, ngày) cho bảng nước uống.
String waterDayKey(String userId, DateTime day) {
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '$userId|${day.year}-$m-$d';
}

class InMemoryNutritionStore implements NutritionStore {
  final List<FoodItem> _catalog = seedCatalog();
  final List<MealEntry> _entries = [];
  final List<MealCombo> _combos = [];
  final Map<String, int> _water = {};
  final Map<String, int> _cups = {};

  @override
  Future<List<FoodItem>> catalog() async => List.unmodifiable(_catalog);

  @override
  Future<FoodItem?> findFood(String foodId) async {
    for (final food in _catalog) {
      if (food.id == foodId) return food;
    }
    return null;
  }

  @override
  Future<void> saveFoodItem(FoodItem food, {String? userId}) async {
    _catalog.removeWhere((f) => f.id == food.id);
    _catalog.add(food);
  }

  @override
  Future<void> deleteFoodItem(String foodId, {String? userId}) async {
    _catalog.removeWhere((f) => f.id == foodId);
  }

  @override
  Future<List<MealEntry>> entriesByDay(String userId, DateTime day) async {
    return _entries.where((entry) {
      return entry.userId == userId && _isSameDay(entry.eatenAt, day);
    }).toList()
      ..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
  }

  @override
  Future<List<MealEntry>> allEntries(String userId) async {
    return _entries.where((entry) => entry.userId == userId).toList()
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
  }

  @override
  Future<void> insertEntry(MealEntry entry) async {
    _entries.add(entry);
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    _entries.removeWhere((entry) => entry.id == entryId);
  }

  @override
  Future<void> updateEntry(MealEntry entry) async {
    final i = _entries.indexWhere((e) => e.id == entry.id);
    if (i >= 0) _entries[i] = entry;
  }

  @override
  Future<List<MealCombo>> combos(String userId) async {
    return _combos.where((c) => c.userId == userId).toList();
  }

  @override
  Future<void> saveCombo(MealCombo combo) async {
    _combos.removeWhere((c) => c.id == combo.id);
    _combos.add(combo);
  }

  @override
  Future<void> deleteCombo(String comboId) async {
    _combos.removeWhere((c) => c.id == comboId);
  }

  @override
  Future<int> waterMl(String userId, DateTime day) async {
    return _water[waterDayKey(userId, day)] ?? 0;
  }

  @override
  Future<void> setWaterMl(String userId, DateTime day, int ml) async {
    _water[waterDayKey(userId, day)] = ml;
  }

  @override
  Future<Map<DateTime, int>> allWater(String userId) async =>
      parseWaterDays(userId, _water);

  @override
  Future<int?> waterCupMl(String userId) async => _cups[userId];

  @override
  Future<void> setWaterCupMl(String userId, int ml) async {
    _cups[userId] = ml;
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Danh mục món ăn lấy từ bản thiết kế màn hình "Thêm món ăn".
  ///
  /// Số liệu dinh dưỡng là giá trị tham khảo cho một phần ăn thông thường.
  static List<FoodItem> seedCatalog() {
    return const [
      // Nhóm Việt Nam
      FoodItem(
        id: 'food-pho-bo',
        name: 'Phở bò',
        category: FoodCategory.vietnamese,
        calories: 350,
        protein: 25,
        carbs: 45,
        fat: 12,
        servingLabel: '1 tô (300g)',
        sugar: 3,
        sodium: 1300,
        fiber: 1.5,
      ),
      FoodItem(
        id: 'food-com-ga',
        name: 'Cơm gà',
        category: FoodCategory.vietnamese,
        calories: 420,
        protein: 28,
        carbs: 52,
        fat: 14,
        servingLabel: '1 phần',
        sugar: 2,
        sodium: 900,
        fiber: 1.5,
      ),
      FoodItem(
        id: 'food-banh-mi-thit',
        name: 'Bánh mì thịt',
        category: FoodCategory.vietnamese,
        calories: 300,
        protein: 14,
        carbs: 38,
        fat: 10,
        servingLabel: '1 ổ',
        sugar: 3,
        sodium: 700,
        fiber: 2,
      ),
      FoodItem(
        id: 'food-salad-rau-cu',
        name: 'Salad rau củ',
        category: FoodCategory.vietnamese,
        calories: 150,
        protein: 6,
        carbs: 18,
        fat: 6,
        servingLabel: '1 phần',
        sugar: 6,
        sodium: 250,
        fiber: 4,
      ),
      FoodItem(
        id: 'food-trung-luoc',
        name: 'Trứng luộc',
        category: FoodCategory.vietnamese,
        calories: 70,
        protein: 6,
        carbs: 1,
        fat: 5,
        servingLabel: '1 quả',
        sugar: 0.4,
        sodium: 62,
        fiber: 0,
      ),
      // Nhóm món Tây
      FoodItem(
        id: 'food-yen-mach-sua',
        name: 'Yến mạch sữa',
        category: FoodCategory.asian,
        calories: 280,
        protein: 11,
        carbs: 42,
        fat: 7,
        servingLabel: '1 bát',
        sugar: 12,
        sodium: 100,
        fiber: 4,
      ),
      FoodItem(
        id: 'food-uc-ga-ap-chao',
        name: 'Ức gà áp chảo',
        category: FoodCategory.asian,
        calories: 250,
        protein: 32,
        carbs: 2,
        fat: 12,
        servingLabel: '150g',
        sugar: 0,
        sodium: 500,
        fiber: 0,
      ),
      FoodItem(
        id: 'food-pasta-bo',
        name: 'Pasta sốt bò',
        category: FoodCategory.asian,
        calories: 480,
        protein: 22,
        carbs: 58,
        fat: 16,
        servingLabel: '1 đĩa',
        sugar: 8,
        sodium: 800,
        fiber: 4,
      ),
      // Nhóm đồ uống
      FoodItem(
        id: 'food-sua-chua',
        name: 'Sữa chua',
        category: FoodCategory.drink,
        calories: 250,
        protein: 8,
        carbs: 30,
        fat: 9,
        servingLabel: '1 hộp (100ml)',
        sugar: 15,
        sodium: 70,
        fiber: 0,
      ),
      FoodItem(
        id: 'food-sinh-to-bo',
        name: 'Sinh tố bơ',
        category: FoodCategory.drink,
        calories: 230,
        protein: 4,
        carbs: 24,
        fat: 14,
        servingLabel: '1 ly (300ml)',
        sugar: 20,
        sodium: 40,
        fiber: 5,
      ),
      FoodItem(
        id: 'food-nuoc-cam',
        name: 'Nước cam',
        category: FoodCategory.drink,
        calories: 110,
        protein: 2,
        carbs: 26,
        fat: 0,
        servingLabel: '1 ly (250ml)',
        sugar: 21,
        sodium: 5,
        fiber: 0.5,
      ),
      FoodItem(
        id: 'food-ca-phe-sua',
        name: 'Cà phê sữa',
        category: FoodCategory.drink,
        calories: 120,
        protein: 3,
        carbs: 18,
        fat: 4,
        servingLabel: '1 ly (200ml)',
        sugar: 15,
        sodium: 40,
        fiber: 0,
      ),
      // Nhóm khác
      FoodItem(
        id: 'food-hat-dinh-duong',
        name: 'Hạt dinh dưỡng',
        category: FoodCategory.other,
        calories: 180,
        protein: 5,
        carbs: 8,
        fat: 15,
        servingLabel: '30g',
        sugar: 2,
        sodium: 5,
        fiber: 3,
      ),
      FoodItem(
        id: 'food-banh-quy-yen-mach',
        name: 'Bánh quy yến mạch',
        category: FoodCategory.other,
        calories: 140,
        protein: 3,
        carbs: 20,
        fat: 5,
        servingLabel: '3 cái',
        sugar: 7,
        sodium: 120,
        fiber: 2,
      ),
    ];
  }
}

/// Kho khóa–giá trị cho các cài đặt phụ (yêu thích, công thức, mục tiêu...).
/// Đọc đồng bộ từ bộ nhớ đệm, ghi bền vững ở phía sau.
abstract class KvStore {
  String? get(String key);

  Future<void> set(String key, String value);

  Future<void> remove(String key);
}
