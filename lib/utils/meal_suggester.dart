import '../data/vietnam_food_source.dart';
import '../features/meal_planner/models/meal_planner_constants.dart';
import '../features/meal_planner/models/meal_planner_profile.dart';
import '../models/meal_combo.dart';
import '../models/nutrition.dart';
import '../models/nutrition_goals.dart';

/// Một gợi ý bữa ăn: một hoặc hai món kèm lý do.
class MealSuggestion {
  const MealSuggestion({required this.items, required this.reason});

  final List<PortionedFood> items;
  final String reason;

  int get calories => items.fold(0, (s, i) => s + i.calories);
  double get protein =>
      items.fold(0.0, (s, i) => s + i.food.protein * i.portion);
  String get title => items.map((i) => i.food.name).join(' + ');
}

/// Gợi ý món theo lượng calo/đạm còn thiếu trong ngày, dựa trên danh mục món
/// có sẵn (không dùng AI): chỉ lọc và xếp hạng theo quy tắc.
class MealSuggester {
  MealSuggester._();

  /// Đạm còn thiếu từ mức này trở lên thì ưu tiên món giàu đạm.
  static const _proteinGapG = 15.0;

  static List<MealSuggestion> suggest({
    required List<FoodItem> catalog,
    required int remainingKcal,
    required double remainingProtein,
    required Set<String> eatenFoodIds,
    required DietMode mode,
    int limit = 3,
    MealPlannerProfile? plannerProfile,
  }) {
    // Còn quá ít calo thì không gợi ý gì (tránh khuyến khích ăn thêm).
    if (remainingKcal < 80) return const [];

    // Một bữa không nên chiếm hết phần còn lại nếu còn nhiều.
    final budget = remainingKcal > 800 ? 700 : remainingKcal;

    final pool = catalog.where((f) {
      if (f.category == FoodCategory.drink) return false;
      if (f.calories <= 0) return false;
      if (eatenFoodIds.contains(f.id)) return false;
      if (plannerProfile != null && !_matchesPlannerProfile(f, plannerProfile)) {
        return false;
      }
      return true;
    }).toList();

    final wantProtein = remainingProtein >= _proteinGapG ||
        mode == DietMode.gainMuscle ||
        mode == DietMode.loseWeight;

    double score(FoodItem f, int kcal) {
      final fits = 1 - ((budget - kcal).abs() / budget); // càng sát ngân sách càng tốt
      final proteinDensity = f.protein / (kcal / 100); // g đạm trên 100 kcal
      var s = fits * 40;
      if (wantProtein) s += proteinDensity * 6;
      if (mode == DietMode.eatClean) {
        s += f.fiber * 2 - f.sugar * 0.8 - f.sodium / 120;
      } else if (mode == DietMode.loseWeight) {
        s += f.fiber * 1.2 - f.sodium / 400;
      }
      return s;
    }

    final results = <MealSuggestion>[];

    // 1) Một món vừa ngân sách.
    final singles = pool
        .where((f) => f.calories <= budget && f.calories >= budget * 0.45)
        .toList()
      ..sort((a, b) => score(b, b.calories).compareTo(score(a, a.calories)));
    for (final f in singles.take(limit)) {
      results.add(MealSuggestion(
        items: [PortionedFood(f, 1)],
        reason: _reason(f.protein, f.calories, remainingProtein, wantProtein),
      ));
    }

    // 2) Khi còn ít calo: ghép hai món nhẹ giàu đạm (vd. trứng + sữa chua).
    if (budget <= 450) {
      final light = pool.where((f) => f.calories <= budget * 0.6).toList()
        ..sort((a, b) => (b.protein / b.calories).compareTo(a.protein / a.calories));
      final top = light.take(6).toList();
      MealSuggestion? bestPair;
      var bestScore = -1e9;
      for (var i = 0; i < top.length; i++) {
        for (var j = i + 1; j < top.length; j++) {
          final kcal = top[i].calories + top[j].calories;
          if (kcal > budget) continue;
          final protein = top[i].protein + top[j].protein;
          final s = protein * 3 - (budget - kcal).abs() / 10;
          if (s > bestScore) {
            bestScore = s;
            bestPair = MealSuggestion(
              items: [PortionedFood(top[i], 1), PortionedFood(top[j], 1)],
              reason: _reason(protein, kcal, remainingProtein, wantProtein),
            );
          }
        }
      }
      if (bestPair != null) results.insert(0, bestPair);
    }

    return results.take(limit).toList();
  }

  static String _reason(
    double protein,
    int kcal,
    double remainingProtein,
    bool wantProtein,
  ) {
    final p = protein.round();
    if (wantProtein && remainingProtein >= _proteinGapG) {
      return '$kcal kcal · $p g đạm giúp bù phần đạm còn thiếu';
    }
    return '$kcal kcal · vừa phần calo còn lại';
  }

  static const Set<String> _animalProteinTags = {
    'beef',
    'pork',
    'chicken',
    'fish',
    'shrimp',
    'offal',
    'shrimp_paste',
  };

  static const Map<String, List<String>> _allergenTerms = {
    'seafood': [
      'ca hoi',
      'ca ngu',
      'ca thu',
      'ca basa',
      'ca loc',
      'ca chep',
      'ca ro',
      'ca trich',
      'ca moi',
      'cha ca',
      'cha muc',
      'hai san',
      'tom',
      'tep',
      'cua',
      'ghe',
      'muc',
      'bach tuoc',
      'ngheu',
      'ngao',
      'so huyet',
      'so diep',
      'hau',
      'oc',
      'nuoc mam',
      'mam tom',
      'mam ruoc',
      'mam nem',
      'seafood',
      'fish',
      'shrimp',
      'crab',
      'ca',
    ],
    'shellfish': [
      'tom',
      'tep',
      'cua',
      'ghe',
      'ngheu',
      'ngao',
      'so huyet',
      'so diep',
      'hau',
      'oc',
      'mam tom',
      'mam ruoc',
      'shellfish',
      'shrimp',
      'crab',
    ],
    'peanut': [
      'dau phong',
      'dau phung',
      'bo dau phong',
      'bo lac',
      'lac rang',
      'lac hat',
      'vung lac',
      'muoi lac',
      'peanut',
      'lac',
    ],
    'dairy': [
      'sua tuoi',
      'sua dac',
      'sua bo',
      'sua bot',
      'sua chua',
      'pho mai',
      'phomai',
      'bo sua',
      'kem tuoi',
      'whipping',
      'mozzarella',
      'cheddar',
      'parmesan',
      'feta',
      'cheese',
      'yogurt',
      'milk',
      'dairy',
      'sua',
    ],
    'egg': [
      'trung',
      'op la',
      'mayonnaise',
      'egg',
    ],
    'soy': [
      'dau hu',
      'dau phu',
      'tau hu',
      'vang dau',
      'dau nanh',
      'sua dau nanh',
      'edamame',
      'tuong hot',
      'tuong ban',
      'nuoc tuong',
      'xi dau',
      'cham chao',
      'lau chao',
      'tofu',
      'soy',
    ],
    'sesame': [
      'vung',
      'me rang',
      'me den',
      'me trang',
      'dau me',
      'muoi me',
      'hat me',
      'sesame',
      'me',
    ],
    'gluten': [
      'banh mi',
      'banh quy',
      'bot mi',
      'mi y',
      'pasta',
      'nui',
      'mi goi',
      'mi tom',
      'gluten',
      'wheat',
      'bread',
    ],
  };

  static const Map<String, List<String>> _tagTerms = {
    'onion': ['hanh tay', 'onion'],
    'coriander': ['ngo ri', 'rau mui', 'ngo gai', 'coriander'],
    'bitter_melon': ['kho qua', 'muop dang', 'bitter melon'],
    'bell_pepper': ['ot chuong', 'bell pepper'],
    'celery': ['can tay', 'celery'],
    'mushroom': [
      'nam',
      'nam rom',
      'nam huong',
      'nam dui ga',
      'nam kim chi',
      'nam bao ngu',
      'moc nhi',
      'nam meo',
      'mushroom',
    ],
    'tomato': ['ca chua', 'tomato'],
    'scallion': ['hanh la', 'hanh hoa', 'mo hanh', 'scallion'],
    'garlic': ['toi', 'phi toi', 'garlic'],
    'broccoli': [
      'bong cai xanh',
      'sup lo xanh',
      'bong cai',
      'sup lo',
      'broccoli',
    ],
    'cucumber': ['dua leo', 'dua chuot', 'cucumber'],
    'spinach': ['cai bo xoi', 'rau chan vit', 'bo xoi', 'spinach'],
    'carrot': ['ca rot', 'carrot'],
    'pumpkin': ['bi do', 'bi ngo', 'pumpkin'],
    'avocado': ['qua bo', 'bo sap', 'sinh to bo', 'salad bo', 'avocado'],
    'lettuce': ['xa lach', 'lettuce'],
    'cabbage': ['bap cai', 'cai thao', 'cabbage'],
    'corn': ['bap', 'ngo ngot', 'bap non', 'corn'],
    'lime': ['chanh', 'nuoc cot chanh', 'la chanh', 'chanh day', 'lime'],
    'lemongrass': ['sa', 'sa ot', 'lemongrass'],
    'offal': [
      'noi tang',
      'gan',
      'long',
      'me ga',
      'huyet',
      'offal',
    ],
    'beef': [
      'thit bo',
      'pho bo',
      'bun bo',
      'bap bo',
      'bo vien',
      'bo luc lac',
      'bo ham',
      'bo xao',
      'bo kho',
      'beef',
      'bo',
    ],
    'pork': [
      'thit heo',
      'thit lon',
      'suon',
      'ba roi',
      'ba chi',
      'nac vai',
      'chan gio',
      'gio heo',
      'cha lua',
      'gio lua',
      'lap xuong',
      'xuc xich',
      'thit bam',
      'thit vien',
      'heo',
      'lon',
      'pork',
    ],
    'chicken': [
      'thit ga',
      'uc ga',
      'dui ga',
      'canh ga',
      'chan ga',
      'pho ga',
      'com ga',
      'chao ga',
      'mien ga',
      'ga',
      'chicken',
    ],
    'fish': [
      'ca hoi',
      'ca ngu',
      'ca thu',
      'ca basa',
      'ca loc',
      'ca chep',
      'ca ro',
      'ca trich',
      'cha ca',
      'fish',
      'ca',
    ],
    'shrimp': ['tom', 'tep', 'mam tom', 'mam ruoc', 'shrimp'],
    'tofu': ['dau hu', 'dau phu', 'tau hu', 'vang dau', 'tofu'],
    'egg': ['trung', 'op la', 'egg'],
    'edamame': ['dau nanh nhat', 'edamame'],
    'honey': ['mat ong', 'honey'],
    'shrimp_paste': ['mam tom', 'mam ruoc', 'mam nem', 'shrimp paste'],
    'chili': ['ot', 'sa te', 'ot bot', 'ot hiem', 'chili'],
    'cheese': [
      'pho mai',
      'phomai',
      'mozzarella',
      'cheddar',
      'parmesan',
      'feta',
      'cheese',
    ],
    'ginger': ['gung', 'ginger'],
    'milk': ['sua tuoi', 'sua dac', 'sua bo', 'sua bot', 'milk', 'sua'],
    'yogurt': ['sua chua', 'yogurt'],
    'banana': ['chuoi', 'banana'],
    'bread': ['banh mi', 'bread'],
    'rice': ['com', 'gao', 'xoi', 'chao', 'rice'],
    'brown_rice': ['gao lut', 'com lut', 'com gao lut', 'brown rice'],
    'rice_noodle': [
      'bun',
      'pho',
      'banh pho',
      'hu tieu',
      'mien',
      'banh da',
      'banh canh',
      'rice noodle',
    ],
    'oats': ['yen mach', 'oats', 'oatmeal'],
    'sweet_potato': ['khoai lang', 'sweet potato'],
    'olive_oil': ['dau o liu', 'dau oliu', 'olive'],
    'peanut': [
      'dau phong',
      'dau phung',
      'bo dau phong',
      'bo lac',
      'lac rang',
      'lac hat',
      'vung lac',
      'muoi lac',
      'peanut',
      'lac',
    ],
    'sesame': [
      'vung',
      'me rang',
      'me den',
      'me trang',
      'dau me',
      'muoi me',
      'hat me',
      'sesame',
      'me',
    ],
    'chia_seed': ['hat chia', 'chia'],
    'black_bean': ['dau den', 'black bean'],
    'apple': ['tao', 'apple'],
    'berry': ['dau tay', 'viet quat', 'mam xoi', 'qua mong', 'berry'],
  };

  static const List<String> _meatAndSeafoodTerms = [
    'thit',
    'ga',
    'bo',
    'heo',
    'lon',
    'vit',
    'ngan',
    'ngong',
    'de',
    'cuu',
    'ca',
    'tom',
    'tep',
    'cua',
    'ghe',
    'muc',
    'bach tuoc',
    'ngheu',
    'ngao',
    'so huyet',
    'so diep',
    'hau',
    'oc',
    'luon',
    'ech',
    'hai san',
    'xuc xich',
    'lap xuong',
    'cha lua',
    'gio lua',
    'pate',
    'cha bong',
    'ruoc',
    'suon',
    'ba roi',
    'ba chi',
    'nac vai',
    'bo vien',
    'ca vien',
    'mam tom',
    'mam ruoc',
    'nuoc mam',
    'noi tang',
    'gan',
    'long',
    'me ga',
  ];

  static const List<String> _veganAnimalTerms = [
    'trung',
    'op la',
    'mayonnaise',
    'egg',
    'sua tuoi',
    'sua dac',
    'sua bo',
    'sua bot',
    'sua chua',
    'sua',
    'pho mai',
    'phomai',
    'bo sua',
    'kem tuoi',
    'whipping',
    'cheese',
    'yogurt',
    'milk',
    'mat ong',
    'honey',
  ];

  static bool _matchesPlannerProfile(FoodItem f, MealPlannerProfile profile) {
    final foldedName = foldVietnamese(f.name);
    final hasIngredients = f is CatalogFood && f.ingredients.isNotEmpty;
    final foldedIngredients =
        hasIngredients ? foldVietnamese(f.ingredients.join(' ')) : '';
    final isChay = f is CatalogFood
        ? f.vegetarian
        : _hasRawTerm(foldedName, 'chay');

    final diet = profile.diet;
    if (diet == 'vegetarian' || diet == 'vegan') {
      if (f is CatalogFood) {
        if (!f.vegetarian) return false;
      } else if (!isChay && _matchesTerms(foldedName, _meatAndSeafoodTerms)) {
        return false;
      }
      if (diet == 'vegan') {
        final veganSource = hasIngredients ? foldedIngredients : foldedName;
        if (_matchesTerms(veganSource, _veganAnimalTerms)) {
          return false;
        }
      }
    }

    for (final allergen in profile.allergens) {
      final terms = _allergenTerms[allergen] ??
          [foldVietnamese(allergen.replaceAll('_', ' '))];
      final source = hasIngredients ? '$foldedName $foldedIngredients' : foldedName;
      if (isChay && (allergen == 'seafood' || allergen == 'shellfish')) {
        // Món chay giả mặn có thể mang tên Bò/Cá/Cua nhưng không chứa hải sản thật.
        if (hasIngredients && _matchesTerms(foldedIngredients, terms)) {
          return false;
        }
        continue;
      }
      if (_matchesTerms(source, terms)) return false;
    }

    for (final dislike in profile.dislikedIngredients) {
      if (isChay && _animalProteinTags.contains(dislike)) {
        continue;
      }
      final terms = _tagTerms[dislike] ??
          [foldVietnamese(dislike.replaceAll('_', ' '))];
      final source = hasIngredients ? '$foldedName $foldedIngredients' : foldedName;
      if (_matchesTerms(
        source,
        terms,
        excludeBrownRice: dislike == 'rice',
        excludeYogurt: dislike == 'milk',
      )) {
        return false;
      }
    }

    return true;
  }

  static bool _matchesTerms(
    String folded,
    List<String> terms, {
    bool excludeBrownRice = false,
    bool excludeYogurt = false,
  }) {
    for (final term in terms) {
      final normalized = _normalizeForTerm(
        folded,
        term,
        excludeBrownRice: excludeBrownRice,
        excludeYogurt: excludeYogurt,
      );
      if (_hasRawTerm(normalized, term)) return true;
    }
    return false;
  }

  static String _normalizeForTerm(
    String folded,
    String term, {
    bool excludeBrownRice = false,
    bool excludeYogurt = false,
  }) {
    var text = folded;
    if (term == 'ca') {
      text = text.replaceAll(
        RegExp(
          r'\b(?:ca chua|ca rot|ca tim|ca phe|ca phao|ca cao|ca ri|ca na|ca ke|ca cuong)\b',
        ),
        ' ',
      );
    } else if (term == 'bo') {
      text = text.replaceAll(
        RegExp(
          r'\b(?:qua bo|bo sap|sinh to bo|salad bo|bo xoi|bo dau phong|bo lac|bo toi|bo duong)\b',
        ),
        ' ',
      );
    } else if (term == 'sua') {
      text = text.replaceAll(
        RegExp(
          r'\b(?:sua dau nanh|sua hat|sua dua|sua yen mach|sua hanh nhan|sua ngo|sua bap|nuoc cot dua)\b',
        ),
        ' ',
      );
      if (excludeYogurt) {
        text = text.replaceAll(RegExp(r'\bsua chua\b'), ' ');
      }
    } else if (term == 'me') {
      text = text.replaceAll(
        RegExp(
          r'\b(?:nau me|canh me|sot me|me chua|me ngot|trai me|qua me|nuoc me)\b',
        ),
        ' ',
      );
    } else if (term == 'nam') {
      text = text.replaceAll(
        RegExp(r'\b(?:com nam|viet nam|nam bo|nam vang|mam nam)\b'),
        ' ',
      );
    } else if (term == 'bap') {
      text = text.replaceAll(RegExp(r'\b(?:bap bo|bap cai)\b'), ' ');
    } else if (term == 'sa') {
      text = text.replaceAll(RegExp(r'\bsuong sa\b'), ' ');
    } else if (term == 'tao') {
      text = text.replaceAll(RegExp(r'\btao pho\b'), ' ');
    } else if (term == 'lac') {
      text = text.replaceAll(RegExp(r'\blac xoong\b'), ' ');
    } else if (term == 'chao') {
      text = text.replaceAll(
        RegExp(r'\b(?:chao yen mach|lau chao|cham chao)\b'),
        ' ',
      );
    }
    if (excludeBrownRice) {
      text = text.replaceAll(RegExp(r'\b(?:gao lut|com lut|com gao lut)\b'), ' ');
    }
    return text;
  }

  static bool _hasRawTerm(String text, String term) {
    final pattern = RegExp(
      r'(?:^|[^a-z0-9])' + RegExp.escape(term) + r'(?:$|[^a-z0-9])',
    );
    return pattern.hasMatch(text);
  }
}
