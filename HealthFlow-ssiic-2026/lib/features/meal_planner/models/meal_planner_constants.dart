// Hằng số chuẩn hóa và danh mục tùy chọn cho Smart Meal Planner.

class OptionMeta {
  final String id;
  final String label;
  final String subtitle;
  final double priceMultiplier;
  final String group;

  const OptionMeta({
    required this.id,
    required this.label,
    required this.subtitle,
    this.priceMultiplier = 1.0,
    this.group = '',
  });
}

const List<OptionMeta> kShoppingChannelOptions = [
  OptionMeta(
    id: 'traditional_market',
    label: 'Chợ truyền thống',
    subtitle: 'Giá gốc mềm nhất, nguyên liệu tươi sống theo ngày (1.00x)',
    priceMultiplier: 1.00,
  ),
  OptionMeta(
    id: 'supermarket',
    label: 'Siêu thị lớn',
    subtitle: 'Nguồn gốc rõ ràng, niêm yết giá ổn định (+15%)',
    priceMultiplier: 1.15,
  ),
  OptionMeta(
    id: 'convenience_store',
    label: 'Cửa hàng tiện lợi',
    subtitle: 'Mua nhanh gần nhà, phù hợp khẩu phần gọn nhẹ (+28%)',
    priceMultiplier: 1.28,
  ),
  OptionMeta(
    id: 'organic_market',
    label: 'Chợ nông sản / Hữu cơ',
    subtitle: 'Thực phẩm sạch, ưu tiên hữu cơ & kiểm định (+35%)',
    priceMultiplier: 1.35,
  ),
];

const List<OptionMeta> kMealTypeOptions = [
  OptionMeta(
    id: 'breakfast',
    label: 'Bữa sáng',
    subtitle: 'Nạp năng lượng đầu ngày (~25% calo)',
  ),
  OptionMeta(
    id: 'lunch',
    label: 'Bữa trưa',
    subtitle: 'Bữa chính đủ chất giữa ngày (~35% calo)',
  ),
  OptionMeta(
    id: 'dinner',
    label: 'Bữa tối',
    subtitle: 'Nhẹ bụng, cân đối đạm và rau (~30% calo)',
  ),
  OptionMeta(
    id: 'snack',
    label: 'Bữa phụ',
    subtitle: 'Bổ sung nhẹ giữa buổi (~10% calo)',
  ),
];

const Map<int, String> kDayLabels = {
  1: 'T2',
  2: 'T3',
  3: 'T4',
  4: 'T5',
  5: 'T6',
  6: 'T7',
  7: 'CN',
};

const Map<int, String> kFullDayLabels = {
  1: 'Thứ Hai',
  2: 'Thứ Ba',
  3: 'Thứ Tư',
  4: 'Thứ Năm',
  5: 'Thứ Sáu',
  6: 'Thứ Bảy',
  7: 'Chủ Nhật',
};

const List<OptionMeta> kApplianceOptions = [
  OptionMeta(
    id: 'stove',
    label: 'Bếp nấu',
    subtitle: 'Bếp gas hoặc bếp từ để xào, luộc, nấu canh',
  ),
  OptionMeta(
    id: 'rice_cooker',
    label: 'Nồi cơm điện',
    subtitle: 'Nấu cơm, cháo, hấp hoặc hầm một nồi tiện lợi',
  ),
  OptionMeta(
    id: 'air_fryer',
    label: 'Nồi chiên không dầu',
    subtitle: 'Nướng giòn ít dầu mỡ, nhanh gọn ít khói bếp',
  ),
  OptionMeta(
    id: 'microwave',
    label: 'Lò vi sóng',
    subtitle: 'Hâm nóng, hấp nhanh hoặc nấu món đơn giản',
  ),
  OptionMeta(
    id: 'oven',
    label: 'Lò nướng',
    subtitle: 'Nướng nguyên con, khay rau củ hoặc ức gà',
  ),
  OptionMeta(
    id: 'blender',
    label: 'Máy xay sinh tố',
    subtitle: 'Sinh tố giàu đạm, súp kem hoặc yến mạch xay',
  ),
  OptionMeta(
    id: 'no_cook',
    label: 'Không cần nấu',
    subtitle: 'Salad, bánh mì, sữa chua hoặc trộn nguội ăn liền',
  ),
];

const List<OptionMeta> kDietOptions = [
  OptionMeta(
    id: 'none',
    label: 'Cân bằng tự do',
    subtitle: 'Thực đơn Việt đa dạng, cân đối đủ tinh bột, đạm, rau xanh.',
  ),
  OptionMeta(
    id: 'eat_clean',
    label: 'Eat Clean',
    subtitle: 'Ưu tiên thực phẩm nguyên bản, ít dầu mỡ và ít gia vị chế biến.',
  ),
  OptionMeta(
    id: 'vegetarian',
    label: 'Ăn chay (có trứng/sữa)',
    subtitle: 'Không thịt cá hải sản; dùng rau củ, đậu hạt, trứng và sữa.',
  ),
  OptionMeta(
    id: 'vegan',
    label: 'Thuần chay (Vegan)',
    subtitle: '100% thực vật; loại bỏ hoàn toàn thịt, hải sản, trứng, sữa, mật ong.',
  ),
  OptionMeta(
    id: 'keto',
    label: 'Keto',
    subtitle: 'Cắt giảm sâu tinh bột, tăng chất béo tốt và đạm vừa phải.',
  ),
  OptionMeta(
    id: 'low_carb',
    label: 'Low-Carb',
    subtitle: 'Giảm cơm trắng, bún phở và đường; tăng đạm nạc cùng rau củ.',
  ),
  OptionMeta(
    id: 'mediterranean',
    label: 'Địa Trung Hải',
    subtitle: 'Giàu dầu ô-liu, cá, rau củ tươi, đậu hạt và ngũ cốc nguyên cám.',
  ),
  OptionMeta(
    id: 'glp1',
    label: 'Thân thiện GLP-1',
    subtitle: 'Giàu đạm nạc và chất xơ, ít dầu mỡ giúp no lâu và êm dạ dày.',
  ),
];

const List<OptionMeta> kVibeOptions = [
  OptionMeta(
    id: 'family',
    label: 'Cơm nhà ấm cúng',
    subtitle: 'Món quen đậm vị, dễ nấu cho nhiều người cùng ăn',
  ),
  OptionMeta(
    id: 'quick_easy',
    label: 'Nhanh gọn dưới 20p',
    subtitle: 'Ít bước chế biến, tiết kiệm thời gian ngày bận rộn',
  ),
  OptionMeta(
    id: 'fresh',
    label: 'Thanh mát, ít dầu',
    subtitle: 'Nhiều rau xanh, luộc hấp trộn giúp nhẹ bụng',
  ),
  OptionMeta(
    id: 'budget',
    label: 'Tiết kiệm chi phí',
    subtitle: 'Nguyên liệu phổ thông, tối ưu tiền chợ mỗi bữa',
  ),
  OptionMeta(
    id: 'high_protein',
    label: 'Giàu đạm tăng cơ',
    subtitle: 'Tăng cường nguồn đạm nạc hỗ trợ giữ cơ và no lâu',
  ),
  OptionMeta(
    id: 'comfort',
    label: 'Ấm bụng dễ chịu',
    subtitle: 'Món nước, cháo, canh hầm mềm ấm áp dễ tiêu hóa',
  ),
];

const List<OptionMeta> kAllergenOptions = [
  OptionMeta(
    id: 'seafood',
    label: 'Hải sản',
    subtitle: 'Cá, tôm, mực và gia vị từ hải sản (bao gồm giáp xác)',
  ),
  OptionMeta(
    id: 'shellfish',
    label: 'Động vật có vỏ',
    subtitle: 'Tôm, cua, nghêu, sò, hàu và mắm ruốc/mắm tôm',
  ),
  OptionMeta(
    id: 'peanut',
    label: 'Đậu phộng (Lạc)',
    subtitle: 'Lạc rang, bơ đậu phộng và sốt đậu phộng',
  ),
  OptionMeta(
    id: 'dairy',
    label: 'Sữa & chế phẩm sữa',
    subtitle: 'Sữa tươi, sữa chua, phô mai và bơ sữa',
  ),
  OptionMeta(
    id: 'egg',
    label: 'Trứng',
    subtitle: 'Trứng gà, trứng vịt và món có sốt trứng',
  ),
  OptionMeta(
    id: 'soy',
    label: 'Đậu nành',
    subtitle: 'Đậu hũ, đậu nành Nhật (edamame) và sữa đậu nành',
  ),
  OptionMeta(
    id: 'sesame',
    label: 'Mè (Vừng)',
    subtitle: 'Mè rang, dầu mè và muối vừng',
  ),
  OptionMeta(
    id: 'gluten',
    label: 'Gluten',
    subtitle: 'Bánh mì, lúa mì và sản phẩm chứa bột mì',
  ),
];

const String _kGroupVeggies = 'Rau củ & Rau thơm';
const String _kGroupProteins = 'Thịt & Hải sản';
const String _kGroupOthers = 'Gia vị & Khác';

const List<OptionMeta> kDislikeIngredientOptions = [
  // Rau củ & Rau thơm
  OptionMeta(id: 'onion', label: 'Hành tây', subtitle: 'Hành tây sống hoặc xào', group: _kGroupVeggies),
  OptionMeta(id: 'coriander', label: 'Ngò rí / Rau mùi', subtitle: 'Rau mùi ta, ngò rí thơm', group: _kGroupVeggies),
  OptionMeta(id: 'bitter_melon', label: 'Khổ qua (Mướp đắng)', subtitle: 'Mướp đắng xào hoặc nhồi', group: _kGroupVeggies),
  OptionMeta(id: 'bell_pepper', label: 'Ớt chuông', subtitle: 'Ớt chuông xanh, đỏ, vàng', group: _kGroupVeggies),
  OptionMeta(id: 'celery', label: 'Cần tây', subtitle: 'Cần tây xào hoặc ép trộn', group: _kGroupVeggies),
  OptionMeta(id: 'mushroom', label: 'Nấm', subtitle: 'Nấm rơm, nấm đùi gà, nấm đông cô', group: _kGroupVeggies),
  OptionMeta(id: 'tomato', label: 'Cà chua', subtitle: 'Cà chua tươi hoặc nấu sốt', group: _kGroupVeggies),
  OptionMeta(id: 'scallion', label: 'Hành lá', subtitle: 'Hành hoa thái nhỏ', group: _kGroupVeggies),
  OptionMeta(id: 'garlic', label: 'Tỏi', subtitle: 'Tỏi băm phi hoặc trộn', group: _kGroupVeggies),
  OptionMeta(id: 'broccoli', label: 'Bông cải xanh', subtitle: 'Súp lơ xanh luộc hoặc áp chảo', group: _kGroupVeggies),
  OptionMeta(id: 'cucumber', label: 'Dưa leo', subtitle: 'Dưa chuột ăn kèm hoặc gỏi', group: _kGroupVeggies),
  OptionMeta(id: 'spinach', label: 'Cải bó xôi / Rau chân vịt', subtitle: 'Rau chân vịt hoặc cải xanh lá', group: _kGroupVeggies),
  OptionMeta(id: 'carrot', label: 'Cà rốt', subtitle: 'Cà rốt hầm, luộc hoặc nộm', group: _kGroupVeggies),
  OptionMeta(id: 'pumpkin', label: 'Bí đỏ', subtitle: 'Bí ngô nấu canh hoặc súp', group: _kGroupVeggies),
  OptionMeta(id: 'avocado', label: 'Quả bơ', subtitle: 'Bơ sáp ăn salad hoặc sinh tố', group: _kGroupVeggies),
  OptionMeta(id: 'lettuce', label: 'Xà lách', subtitle: 'Rau xà lách ăn sống hoặc cuốn', group: _kGroupVeggies),
  OptionMeta(id: 'cabbage', label: 'Bắp cải', subtitle: 'Bắp cải luộc, xào hoặc trộn', group: _kGroupVeggies),
  OptionMeta(id: 'corn', label: 'Bắp (Ngô)', subtitle: 'Ngô ngọt tách hạt', group: _kGroupVeggies),
  OptionMeta(id: 'lime', label: 'Chanh tươi', subtitle: 'Nước cốt chanh trộn hoặc chấm', group: _kGroupVeggies),
  OptionMeta(id: 'lemongrass', label: 'Sả', subtitle: 'Sả băm hoặc cây sả đập dập', group: _kGroupVeggies),

  // Thịt & Hải sản
  OptionMeta(id: 'offal', label: 'Nội tạng', subtitle: 'Gan, lòng, mề và phủ tạng', group: _kGroupProteins),
  OptionMeta(id: 'beef', label: 'Thịt bò', subtitle: 'Thịt thăn, bắp bò hoặc bò băm', group: _kGroupProteins),
  OptionMeta(id: 'pork', label: 'Thịt heo', subtitle: 'Thịt nạc vai, sườn hoặc ba rọi', group: _kGroupProteins),
  OptionMeta(id: 'chicken', label: 'Thịt gà', subtitle: 'Ức gà hoặc đùi gà lọc xương', group: _kGroupProteins),
  OptionMeta(id: 'fish', label: 'Cá', subtitle: 'Cá hồi, cá basa, cá thu, cá lóc', group: _kGroupProteins),
  OptionMeta(id: 'shrimp', label: 'Tôm', subtitle: 'Tôm tươi hoặc tôm bóc nõn', group: _kGroupProteins),
  OptionMeta(id: 'tofu', label: 'Đậu hũ', subtitle: 'Đậu phụ trắng hoặc đậu hũ non', group: _kGroupProteins),
  OptionMeta(id: 'egg', label: 'Trứng', subtitle: 'Trứng gà, trứng vịt', group: _kGroupProteins),
  OptionMeta(id: 'edamame', label: 'Đậu nành Nhật', subtitle: 'Hạt đậu edamame tách vỏ', group: _kGroupProteins),

  // Gia vị & Khác
  OptionMeta(id: 'honey', label: 'Mật ong', subtitle: 'Mật ong ướp hoặc pha sốt', group: _kGroupOthers),
  OptionMeta(id: 'shrimp_paste', label: 'Mắm tôm / Mắm ruốc', subtitle: 'Mắm lên men mùi đậm', group: _kGroupOthers),
  OptionMeta(id: 'chili', label: 'Ớt cay', subtitle: 'Ớt tươi hoặc ớt bột', group: _kGroupOthers),
  OptionMeta(id: 'cheese', label: 'Phô mai', subtitle: 'Phô mai lát, mozzarella hoặc feta', group: _kGroupOthers),
  OptionMeta(id: 'ginger', label: 'Gừng', subtitle: 'Gừng tươi thái lát hoặc băm', group: _kGroupOthers),
  OptionMeta(id: 'milk', label: 'Sữa tươi', subtitle: 'Sữa bò tươi hoặc sữa hạt', group: _kGroupOthers),
  OptionMeta(id: 'yogurt', label: 'Sữa chua', subtitle: 'Sữa chua không đường hoặc Hy Lạp', group: _kGroupOthers),
  OptionMeta(id: 'banana', label: 'Chuối', subtitle: 'Chuối chín ăn kèm hoặc xay', group: _kGroupOthers),
  OptionMeta(id: 'bread', label: 'Bánh mì', subtitle: 'Bánh mì nguyên cám hoặc Việt Nam', group: _kGroupOthers),
  OptionMeta(id: 'rice', label: 'Gạo trắng', subtitle: 'Cơm trắng hoặc cháo trắng', group: _kGroupOthers),
  OptionMeta(id: 'brown_rice', label: 'Gạo lứt', subtitle: 'Cơm gạo lứt nguyên cám', group: _kGroupOthers),
  OptionMeta(id: 'rice_noodle', label: 'Bún / Phở', subtitle: 'Bánh phở, bún tươi hoặc miến gạo', group: _kGroupOthers),
  OptionMeta(id: 'oats', label: 'Yến mạch', subtitle: 'Yến mạch cán dẹt', group: _kGroupOthers),
  OptionMeta(id: 'sweet_potato', label: 'Khoai lang', subtitle: 'Khoai lang mật hoặc khoai lang tím', group: _kGroupOthers),
  OptionMeta(id: 'olive_oil', label: 'Dầu ô-liu', subtitle: 'Dầu ô-liu nguyên chất', group: _kGroupOthers),
  OptionMeta(id: 'peanut', label: 'Đậu phộng', subtitle: 'Lạc rang hoặc bơ lạc', group: _kGroupOthers),
  OptionMeta(id: 'sesame', label: 'Mè (Vừng)', subtitle: 'Hạt mè rang hoặc dầu mè', group: _kGroupOthers),
  OptionMeta(id: 'chia_seed', label: 'Hạt chia', subtitle: 'Hạt chia ngâm sữa hoặc sinh tố', group: _kGroupOthers),
  OptionMeta(id: 'black_bean', label: 'Đậu đen', subtitle: 'Đậu đen hầm hoặc nấu chè', group: _kGroupOthers),
  OptionMeta(id: 'apple', label: 'Táo', subtitle: 'Táo tươi cắt lát', group: _kGroupOthers),
  OptionMeta(id: 'berry', label: 'Quả mọng', subtitle: 'Dâu tây, việt quất hoặc mâm xôi', group: _kGroupOthers),
];

const List<OptionMeta> kPantryIngredientOptions = [
  OptionMeta(id: 'egg', label: 'Trứng', subtitle: 'Luôn dễ chế biến nhanh', group: _kGroupProteins),
  OptionMeta(id: 'milk', label: 'Sữa tươi', subtitle: 'Pha yến mạch, sinh tố', group: _kGroupOthers),
  OptionMeta(id: 'yogurt', label: 'Sữa chua', subtitle: 'Bữa sáng & bữa phụ nhanh', group: _kGroupOthers),
  OptionMeta(id: 'banana', label: 'Chuối', subtitle: 'Sinh tố, yến mạch, tráng miệng', group: _kGroupOthers),
  OptionMeta(id: 'bread', label: 'Bánh mì', subtitle: 'Bữa sáng gọn nhẹ', group: _kGroupOthers),
  OptionMeta(id: 'rice', label: 'Gạo trắng', subtitle: 'Nền bữa cơm gia đình', group: _kGroupOthers),
  OptionMeta(id: 'brown_rice', label: 'Gạo lứt', subtitle: 'Eat clean, no lâu', group: _kGroupOthers),
  OptionMeta(id: 'oats', label: 'Yến mạch', subtitle: 'Cháo yến mạch, overnight oats', group: _kGroupOthers),
  OptionMeta(id: 'chicken', label: 'Thịt gà', subtitle: 'Ức gà, đùi gà giàu đạm', group: _kGroupProteins),
  OptionMeta(id: 'pork', label: 'Thịt heo', subtitle: 'Thịt nạc băm, kho, luộc', group: _kGroupProteins),
  OptionMeta(id: 'beef', label: 'Thịt bò', subtitle: 'Xào, áp chảo, nấu phở', group: _kGroupProteins),
  OptionMeta(id: 'fish', label: 'Cá', subtitle: 'Kho tộ, hấp, áp chảo', group: _kGroupProteins),
  OptionMeta(id: 'shrimp', label: 'Tôm', subtitle: 'Rim, nấu canh, salad', group: _kGroupProteins),
  OptionMeta(id: 'tofu', label: 'Đậu hũ', subtitle: 'Đạm thực vật đa dụng', group: _kGroupProteins),
  OptionMeta(id: 'tomato', label: 'Cà chua', subtitle: 'Nấu canh, sốt cà, salad', group: _kGroupVeggies),
  OptionMeta(id: 'spinach', label: 'Cải bó xôi / Rau xanh', subtitle: 'Xào tỏi, canh, sinh tố', group: _kGroupVeggies),
  OptionMeta(id: 'broccoli', label: 'Bông cải xanh', subtitle: 'Luộc, hấp, xào ức gà', group: _kGroupVeggies),
  OptionMeta(id: 'cucumber', label: 'Dưa leo', subtitle: 'Ăn kèm, salad thanh mát', group: _kGroupVeggies),
  OptionMeta(id: 'carrot', label: 'Cà rốt', subtitle: 'Hầm canh, xào, nộm', group: _kGroupVeggies),
  OptionMeta(id: 'onion', label: 'Hành tây', subtitle: 'Xào thơm, nấu nước dùng', group: _kGroupVeggies),
  OptionMeta(id: 'garlic', label: 'Tỏi', subtitle: 'Gia vị phi thơm nền', group: _kGroupVeggies),
  OptionMeta(id: 'scallion', label: 'Hành lá', subtitle: 'Nêm canh, trứng chiên', group: _kGroupVeggies),
  OptionMeta(id: 'ginger', label: 'Gừng', subtitle: 'Khử mùi, kho cá, nấu phở', group: _kGroupOthers),
  OptionMeta(id: 'olive_oil', label: 'Dầu ô-liu', subtitle: 'Trộn salad, áp chảo lành mạnh', group: _kGroupOthers),
  OptionMeta(id: 'peanut', label: 'Đậu phộng', subtitle: 'Rắc gỏi, nấu xôi, sốt', group: _kGroupOthers),
  OptionMeta(id: 'sesame', label: 'Mè (Vừng)', subtitle: 'Rắc cơm, salad kiểu Á', group: _kGroupOthers),
  OptionMeta(id: 'sweet_potato', label: 'Khoai lang', subtitle: 'Tinh bột chậm, hấp/nướng nhanh', group: _kGroupOthers),
  OptionMeta(id: 'mushroom', label: 'Nấm', subtitle: 'Nấu canh, xào chay/mặn', group: _kGroupVeggies),
];

String _lookupLabel(List<OptionMeta> options, String id) {
  for (final option in options) {
    if (option.id == id) return option.label;
  }
  return id;
}

String applianceLabel(String id) => _lookupLabel(kApplianceOptions, id);

String dietLabel(String id) => _lookupLabel(kDietOptions, id);

String vibeLabel(String id) => _lookupLabel(kVibeOptions, id);

String mealTypeLabel(String id) => _lookupLabel(kMealTypeOptions, id);

String shoppingChannelLabel(String id) =>
    _lookupLabel(kShoppingChannelOptions, id);

double shoppingChannelMultiplier(String id) {
  for (final option in kShoppingChannelOptions) {
    if (option.id == id) return option.priceMultiplier;
  }
  return 1.0;
}

String ingredientTagLabel(String tag) {
  for (final option in kDislikeIngredientOptions) {
    if (option.id == tag) return option.label;
  }
  for (final option in kPantryIngredientOptions) {
    if (option.id == tag) return option.label;
  }
  return tag;
}

String formatVnd(int amount) {
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return '${isNegative ? '-' : ''}${buffer.toString()}đ';
}

String foldVietnamese(String input) {
  const from =
      'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    final i = from.indexOf(ch);
    buffer.write(i >= 0 ? to[i] : ch);
  }
  return buffer.toString();
}
