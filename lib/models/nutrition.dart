/// Nhóm món ăn dùng cho thanh chọn nhanh trong màn hình "Thêm món ăn".
enum FoodCategory {
  vietnamese('vietnamese', 'Món Việt'),
  asian('asian', 'Món Tây'),
  drink('drink', 'Đồ uống'),
  other('other', 'Khác');

  const FoodCategory(this.storeName, this.label);

  final String storeName;
  final String label;

  static FoodCategory fromStoreName(String value) {
    return FoodCategory.values.firstWhere(
      (category) => category.storeName == value,
      orElse: () => FoodCategory.other,
    );
  }
}

/// Buổi ăn trong ngày. Dùng chung cho cả món ăn lẫn thực đơn.
enum MealSlot {
  breakfast('breakfast', 'Bữa sáng'),
  lunch('lunch', 'Bữa trưa'),
  dinner('dinner', 'Bữa tối'),
  snack('snack', 'Bữa phụ');

  const MealSlot(this.storeName, this.label);

  final String storeName;
  final String label;

  static MealSlot fromStoreName(String value) {
    return MealSlot.values.firstWhere(
      (slot) => slot.storeName == value,
      orElse: () => MealSlot.breakfast,
    );
  }
}

/// Tiền tố id của "món" sinh ra từ nguyên liệu ăn theo định lượng (gram).
const String kIngredientIdPrefix = 'ing-';

/// `true` nếu [foodId] là nguyên liệu ăn theo gram (1 phần = 100 g).
///
/// Nhận cả tiền tố cũ `ing_` (do `Ingredient.toFoodItem` tạo ra) lẫn `ing-`,
/// để nhật ký đã lưu trước đó vẫn được hiểu là ăn theo gram.
bool isIngredientFoodId(String foodId) =>
    foodId.startsWith(kIngredientIdPrefix) || foodId.startsWith('ing_');

/// Quy đổi natri (mg) sang muối ăn (g): muối = natri × 2,5.
double saltGramsOf(double sodiumMg) => sodiumMg * 2.5 / 1000;

/// Bước tăng/giảm số gram trong giỏ: nhỏ khi lượng ít (gia vị), lớn khi nhiều.
int gramStepUp(int grams) => grams < 20 ? 5 : (grams < 50 ? 10 : 50);
int gramStepDown(int grams) => grams <= 20 ? 5 : (grams <= 50 ? 10 : 50);

/// Số gram tương ứng với [portion] phần của nguyên liệu (1 phần = 100 g).
int gramsOfPortion(double portion) => (portion * 100).round();

/// Món ăn trong danh mục (dữ liệu dùng chung, không thuộc riêng ai).
class FoodItem {
  final String id;
  final String name;
  final FoodCategory category;

  /// Năng lượng cho một phần ăn chuẩn.
  final int calories;
  final double protein;
  final double carbs;
  final double fat;

  /// Mô tả khối lượng một phần, ví dụ `1 tô (300g)`.
  final String servingLabel;

  /// Đường (g), natri (mg) và chất xơ (g) cho một phần ăn chuẩn. Là số ước
  /// tính; món chưa có dữ liệu thì để 0.
  final double sugar;
  final double sodium;
  final double fiber;

  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.servingLabel,
    this.sugar = 0,
    this.sodium = 0,
    this.fiber = 0,
  });

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category.storeName,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'serving_label': servingLabel,
      'sugar': sugar,
      'sodium': sodium,
      'fiber': fiber,
    };
  }

  factory FoodItem.fromMap(Map<String, Object?> map) {
    return FoodItem(
      id: map['id'] as String,
      name: map['name'] as String,
      category: FoodCategory.fromStoreName(map['category'] as String),
      calories: (map['calories'] as num).toInt(),
      protein: (map['protein'] as num).toDouble(),
      carbs: (map['carbs'] as num).toDouble(),
      fat: (map['fat'] as num).toDouble(),
      servingLabel: map['serving_label'] as String? ?? '1 phần',
      sugar: (map['sugar'] as num?)?.toDouble() ?? 0,
      sodium: (map['sodium'] as num?)?.toDouble() ?? 0,
      fiber: (map['fiber'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Lượng nước (ml) trong MỘT phần của món, dùng để cộng vào mục "Nước uống".
///
/// Chỉ món thuộc nhóm [FoodCategory.drink] mới tính. Ưu tiên đọc dung tích
/// ghi trong nhãn khẩu phần (`250ml`, `0,5 l`...); không có thì dùng bảng
/// dung tích mặc định của vài đồ uống quen thuộc, cuối cùng mặc định 250 ml.
int drinkMlOf(FoodItem food) {
  if (food.category != FoodCategory.drink) return 0;

  final label = food.servingLabel.toLowerCase();
  final ml = RegExp(r'(\d+(?:[.,]\d+)?)\s*ml').firstMatch(label);
  if (ml != null) {
    return double.parse(ml.group(1)!.replaceAll(',', '.')).round();
  }
  final liter = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:l|lít)\b').firstMatch(label);
  if (liter != null) {
    return (double.parse(liter.group(1)!.replaceAll(',', '.')) * 1000).round();
  }

  const defaults = <String, int>{
    'food-sua-chua': 100,
    'food-sinh-to-bo': 300,
    'food-ca-phe-sua': 200,
  };
  return defaults[food.id] ?? 250;
}

/// Một món ăn người dùng đã thêm vào nhật ký dinh dưỡng của mình.
class MealEntry {
  final String id;
  final String userId;
  final String foodId;

  /// Tên món được lưu kèm để hiển thị lịch sử ngay cả khi món bị xóa khỏi
  /// danh mục.
  final String foodName;

  final MealSlot slot;

  /// Khối lượng thực tế đã ăn. [portion] = 1 nghĩa là đúng một phần chuẩn.
  final double portion;

  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final DateTime eatenAt;

  /// Lượng nước (ml) mà món này đã cộng vào mục "Nước uống" (đồ uống > 0).
  /// Lưu kèm để khi xóa/sửa món thì trừ lại đúng số đã cộng.
  final int waterMl;

  /// Đường (g), natri (mg), chất xơ (g) của khẩu phần đã ăn (số ước tính).
  final double sugar;
  final double sodium;
  final double fiber;

  /// `false` với bản ghi lưu từ phiên bản cũ chưa có đường/natri/chất xơ; khi
  /// đó repository tra lại theo danh mục để thống kê.
  final bool hasMicro;

  /// Ghi chú tự do của người dùng cho dòng này (ví dụ "ăn ở nhà bạn").
  final String? note;

  /// Đường dẫn ảnh chụp bữa ăn trên thiết bị (null nếu chưa có).
  final String? photoPath;

  const MealEntry({
    required this.id,
    required this.userId,
    required this.foodId,
    required this.foodName,
    required this.slot,
    required this.portion,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.eatenAt,
    this.waterMl = 0,
    this.sugar = 0,
    this.sodium = 0,
    this.fiber = 0,
    this.hasMicro = true,
    this.note,
    this.photoPath,
  });

  /// Tạo bản ghi nhật ký từ một món trong danh mục.
  ///
  /// Khi [portion] khác 1 (ví dụ 1/2 phần), toàn bộ dinh dưỡng được chia
  /// theo tỉ lệ để số liệu tổng không bị sai.
  factory MealEntry.fromFood({
    required String id,
    required String userId,
    required FoodItem food,
    required MealSlot slot,
    required DateTime eatenAt,
    double portion = 1,
    int? caloriesOverride,
  }) {
    // Người dùng tự nhập calo: các chất dinh dưỡng được co giãn theo cùng tỉ
    // lệ để tỉ lệ protein/carb/fat của món vẫn giữ nguyên.
    final base = food.calories * portion;
    final scale =
        (caloriesOverride != null && base > 0) ? caloriesOverride / base : 1.0;
    return MealEntry(
      id: id,
      userId: userId,
      foodId: food.id,
      foodName: food.name,
      slot: slot,
      portion: portion,
      calories: caloriesOverride ?? base.round(),
      protein: food.protein * portion * scale,
      carbs: food.carbs * portion * scale,
      fat: food.fat * portion * scale,
      eatenAt: eatenAt,
      waterMl: (drinkMlOf(food) * portion).round(),
      sugar: food.sugar * portion * scale,
      sodium: food.sodium * portion * scale,
      fiber: food.fiber * portion * scale,
    );
  }

  /// Bản sao với vài trường được đổi (dùng khi chép bữa hôm qua, sửa món...).
  MealEntry copyWith({
    String? id,
    String? foodId,
    String? foodName,
    MealSlot? slot,
    double? portion,
    int? calories,
    double? protein,
    double? carbs,
    double? fat,
    DateTime? eatenAt,
    int? waterMl,
    double? sugar,
    double? sodium,
    double? fiber,
  }) {
    return MealEntry(
      id: id ?? this.id,
      userId: userId,
      foodId: foodId ?? this.foodId,
      foodName: foodName ?? this.foodName,
      slot: slot ?? this.slot,
      portion: portion ?? this.portion,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      eatenAt: eatenAt ?? this.eatenAt,
      waterMl: waterMl ?? this.waterMl,
      sugar: sugar ?? this.sugar,
      sodium: sodium ?? this.sodium,
      fiber: fiber ?? this.fiber,
      hasMicro: hasMicro,
      note: note,
      photoPath: photoPath,
    );
  }

  /// Bản sao với ghi chú và ảnh được **đặt lại đúng** theo tham số (truyền
  /// null/bỏ trống để xóa). Mọi trường khác giữ nguyên.
  MealEntry withNote({String? note, String? photoPath}) {
    final trimmed = note?.trim();
    return MealEntry(
      id: id,
      userId: userId,
      foodId: foodId,
      foodName: foodName,
      slot: slot,
      portion: portion,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      eatenAt: eatenAt,
      waterMl: waterMl,
      fiber: fiber,
      sugar: sugar,
      sodium: sodium,
      hasMicro: hasMicro,
      note: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      photoPath: photoPath,
    );
  }

  bool get hasNote => note != null && note!.isNotEmpty;

  /// Nguyên liệu ăn theo định lượng thì hiện số gram thay vì "phần".
  bool get isByGrams => isIngredientFoodId(foodId);

  String get portionLabel {
    if (isByGrams) return '${gramsOfPortion(portion)}g';
    if (portion == 1) return '1 phần';
    if (portion == 0.5) return '1/2 phần';
    return '${portion.toStringAsFixed(1)} phần';
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'food_id': foodId,
      'food_name': foodName,
      'slot': slot.storeName,
      'portion': portion,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'eaten_at': eatenAt.millisecondsSinceEpoch,
      'water_ml': waterMl,
      'sugar': sugar,
      'sodium': sodium,
      'fiber': fiber,
      'note': note,
      'photo_path': photoPath,
    };
  }

  /// File locations belong to this device only.
  Map<String, Object?> toCloudMap() => toMap()..remove('photo_path');

  factory MealEntry.fromMap(Map<String, Object?> map) {
    return MealEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      foodId: map['food_id'] as String,
      foodName: map['food_name'] as String,
      slot: MealSlot.fromStoreName(map['slot'] as String),
      portion: (map['portion'] as num).toDouble(),
      calories: (map['calories'] as num).toInt(),
      protein: (map['protein'] as num).toDouble(),
      carbs: (map['carbs'] as num).toDouble(),
      fat: (map['fat'] as num).toDouble(),
      eatenAt: DateTime.fromMillisecondsSinceEpoch(
        (map['eaten_at'] as num).toInt(),
      ),
      waterMl: (map['water_ml'] as num?)?.toInt() ?? 0,
      sugar: (map['sugar'] as num?)?.toDouble() ?? 0,
      sodium: (map['sodium'] as num?)?.toDouble() ?? 0,
      fiber: (map['fiber'] as num?)?.toDouble() ?? 0,
      hasMicro: map.containsKey('sodium'),
      note: map['note'] as String?,
      photoPath: map['photo_path'] as String?,
    );
  }
}

/// Tổng hợp dinh dưỡng của một ngày, tính sẵn để giao diện chỉ việc hiển thị.
class NutritionSummary {
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final int calorieGoal;

  /// Đường (g), natri (mg) và chất xơ (g) đã nạp trong ngày (ước tính).
  final double sugar;
  final double sodium;
  final double fiber;

  const NutritionSummary({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.calorieGoal,
    this.sugar = 0,
    this.sodium = 0,
    this.fiber = 0,
  });

  static const NutritionSummary empty = NutritionSummary(
    calories: 0,
    protein: 0,
    carbs: 0,
    fat: 0,
    calorieGoal: 2000,
  );

  /// Muối quy đổi từ natri (g).
  double get salt => saltGramsOf(sodium);

  int get remainingCalories => calorieGoal - calories;

  /// Tỉ lệ đã nạp so với mục tiêu, luôn nằm trong khoảng 0..1 để thanh tiến
  /// trình không tràn khi người dùng nạp quá mục tiêu.
  double get calorieProgress {
    if (calorieGoal <= 0) return 0;
    return (calories / calorieGoal).clamp(0.0, 1.0);
  }

  int get caloriePercent => (calorieProgress * 100).round();

  /// Phần trăm thực so với mục tiêu, không bị chặn ở 100% (dùng khi ăn lố).
  int get rawPercent =>
      calorieGoal <= 0 ? 0 : (calories / calorieGoal * 100).round();

  /// Phần trăm năng lượng đến từ từng nhóm chất, dùng cho biểu đồ tròn.
  double get proteinPercent => _macroPercent(protein * 4);
  double get carbsPercent => _macroPercent(carbs * 4);
  double get fatPercent => _macroPercent(fat * 9);

  double _macroPercent(double macroCalories) {
    final total = protein * 4 + carbs * 4 + fat * 9;
    if (total <= 0) return 0;
    return macroCalories / total;
  }

  NutritionSummary copyWith({int? calorieGoal}) {
    return NutritionSummary(
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      calorieGoal: calorieGoal ?? this.calorieGoal,
      sugar: sugar,
      sodium: sodium,
      fiber: fiber,
    );
  }
}
