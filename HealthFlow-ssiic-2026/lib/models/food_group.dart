/// Danh mục món do người dùng quản lý (Cơm, Phở, Món nước...).
///
/// Quan hệ nhiều–nhiều: một món có thể nằm trong nhiều danh mục và một danh
/// mục chứa nhiều món. Chỉ cần lưu danh sách id món ở phía danh mục.
class FoodGroup {
  FoodGroup({required this.id, required this.name, Set<String>? foodIds})
      : foodIds = foodIds ?? <String>{};

  final String id;
  final String name;
  final Set<String> foodIds;

  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'foods': foodIds.toList()};

  factory FoodGroup.fromMap(Map<String, Object?> map) => FoodGroup(
        id: map['id'] as String,
        name: map['name'] as String,
        foodIds: {...(map['foods'] as List<dynamic>).cast<String>()},
      );
}

/// Danh mục mẫu và từ khóa (đầu từ trong tên món) để xếp sẵn món vào lần đầu.
/// Sau đó người dùng thêm/bớt món và danh mục tùy ý.
const Map<String, List<String>> kDefaultGroupKeywords = {
  'Cơm': ['cơm'],
  'Phở': ['phở'],
  'Bún': ['bún'],
  'Bánh mì': ['bánh mì'],
  'Cháo & súp': ['cháo', 'súp'],
  'Mì, miến, hủ tiếu': ['mì', 'miến', 'hủ tiếu'],
  'Món nước': ['phở', 'bún', 'hủ tiếu', 'canh', 'lẩu', 'cháo', 'súp', 'miến'],
  'Món chay': ['chay'],
};

/// `true` nếu [name] (đã hạ chữ thường) có từ bắt đầu bằng [keyword].
bool matchesGroupKeyword(String name, String keyword) =>
    RegExp('(^|\\s)${RegExp.escape(keyword)}').hasMatch(name);
