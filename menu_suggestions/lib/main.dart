import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

part 'nutrition_menu.dart';

void main() => runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: Kitchen()));

class Recipe {
  final String name, emoji, device, steps, nutrition;
  final List<String> ingredients;
  final int price, minutes;
  const Recipe(this.name, this.emoji, this.device, this.ingredients, this.price,
      this.minutes, this.steps, this.nutrition);
}

const recipes = [
  Recipe(
      'Đậu hũ sốt cà chua',
      '🍅',
      'Bếp',
      ['Đậu hũ', 'Cà chua', 'Hành lá'],
      25000,
      20,
      'Rửa nguyên liệu. Áp chảo đậu hũ, nấu cà chua thành sốt rồi cho đậu vào. Nêm vừa ăn.',
      'Đạm thực vật, chất xơ'),
  Recipe(
      'Cơm thịt heo rau củ',
      '🍚',
      'Bếp',
      ['Gạo', 'Thịt heo', 'Cà rốt'],
      40000,
      30,
      'Nấu cơm. Xào thịt đến khi chín kỹ, thêm cà rốt và nêm vừa ăn.',
      'Tinh bột, đạm, chất xơ'),
  Recipe(
      'Canh bí đỏ thịt bằm',
      '🥣',
      'Bếp',
      ['Bí đỏ', 'Thịt heo', 'Hành lá'],
      35000,
      25,
      'Cắt bí, xào thịt bằm rồi thêm nước và bí. Nấu đến khi thịt chín kỹ và bí mềm.',
      'Đạm, beta-carotene'),
  Recipe('Khoai lang nướng', '🍠', 'Nồi chiên không dầu', ['Khoai lang'], 15000,
      30, 'Rửa khoai, cắt miếng và nướng đến khi mềm.', 'Tinh bột, chất xơ'),
  Recipe(
      'Sinh tố chuối xoài',
      '🥭',
      'Máy xay',
      ['Chuối', 'Xoài', 'Sữa chua'],
      25000,
      5,
      'Gọt trái cây, cho vào máy xay cùng sữa chua.',
      'Vitamin, chất xơ'),
  Recipe('Bánh mì trứng', '🥪', 'Bếp', ['Bánh mì', 'Trứng', 'Dưa leo'], 20000,
      10, 'Rửa dưa leo, chiên trứng chín rồi kẹp bánh mì.', 'Tinh bột, đạm'),
  Recipe(
      'Bún thịt xào',
      '🍜',
      'Bếp',
      ['Bún', 'Thịt heo', 'Dưa leo'],
      35000,
      20,
      'Xào thịt chín kỹ, dùng cùng bún và dưa leo đã rửa sạch.',
      'Tinh bột, đạm'),
  Recipe(
      'Salad rau củ',
      '🥗',
      'Không cần thiết bị',
      ['Cà chua', 'Dưa leo', 'Xà lách'],
      22000,
      10,
      'Rửa sạch rau củ, cắt và trộn với nước sốt tùy thích.',
      'Chất xơ, vitamin'),
  Recipe(
      'Cháo yến mạch chuối',
      '🥣',
      'Bếp',
      ['Yến mạch', 'Chuối'],
      18000,
      10,
      'Nấu yến mạch với nước đến mềm, thêm chuối cắt lát.',
      'Tinh bột, chất xơ'),
  Recipe('Cá hấp gừng', '🐟', 'Bếp', ['Cá', 'Gừng', 'Hành lá'], 45000, 25,
      'Sơ chế cá, thêm gừng và hấp đến khi cá chín kỹ.', 'Đạm, chất béo'),
  Recipe(
      'Phở bò chay',
      '🍜',
      'Bếp',
      ['Bánh phở', 'Nấm', 'Bò lát chay', 'Gừng'],
      32000,
      30,
      'Nấu nước dùng với nấm và gừng. Nấu bò lát chay theo hướng dẫn trên bao bì, trụng bánh phở rồi chan nước dùng.',
      'Đạm thực vật, tinh bột'),
  Recipe(
      'Phở gà chay',
      '🍜',
      'Bếp',
      ['Bánh phở', 'Gà lát chay', 'Nấm', 'Hành lá'],
      30000,
      30,
      'Nấu nước dùng nấm. Chuẩn bị gà lát chay theo hướng dẫn trên bao bì. Trụng bánh phở và thêm hành lá.',
      'Đạm thực vật, tinh bột'),
  Recipe(
      'Bún riêu chay',
      '🥣',
      'Bếp',
      ['Bún', 'Đậu hũ', 'Cà chua', 'Nấm'],
      28000,
      25,
      'Xào cà chua và nấm. Thêm nước, đậu hũ bóp vụn và đun sôi. Chan nước dùng lên bún.',
      'Đạm thực vật, chất xơ'),
];

const stores = {
  'WinMart': 'https://winmart.vn',
  'Bách Hóa Xanh': 'https://www.bachhoaxanh.com',
  'Co.opmart': 'https://cooponline.vn',
  'GO!': 'https://go-vietnam.vn',
  'LOTTE Mart': 'https://www.lottemart.vn',
  'AEON': 'https://aeoneshop.com',
  'MM Mega Market': 'https://mmvietnam.com',
};

const storeColors = {
  'WinMart': Color(0xFFE53935),
  'Bách Hóa Xanh': Color(0xFF008C44),
  'Co.opmart': Color(0xFF1565C0),
  'GO!': Color(0xFFD32F2F),
  'LOTTE Mart': Color(0xFFE60026),
  'AEON': Color(0xFFB00081),
  'MM Mega Market': Color(0xFF004B93),
};
const appliances = [
  'Bếp',
  'Nồi chiên không dầu',
  'Lò nướng',
  'Lò vi sóng',
  'Máy xay',
  'Nồi cơm điện'
];
const meals = ['Sáng', 'Trưa', 'Tối', 'Bữa phụ'];

class Kitchen extends StatefulWidget {
  const Kitchen({super.key});
  @override
  State<Kitchen> createState() => _KitchenState();
}

class _KitchenState extends State<Kitchen> {
  int tab = 0, day = DateTime.now().weekday - 1;
  bool showNutrition = false;
  void setTab(int value) => setState(() {
        tab = value;
        showNutrition = false;
      });
  void setDay(int value) => setState(() => day = value);
  final portions = <String, Map<String, int>>{};
  String query = '';
  bool ready = false, matched = false;
  Map<String, int> plan = {};
  Map<String, String> pantry = {};
  Set<String> devices = {'Bếp'}, shops = {'WinMart'}, avoid = {}, checked = {};
  Set<int> favorites = {};
  Map<String, List<int>> collections = {};
  SharedPreferences? prefs;
  final searchController = TextEditingController();
  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Iterable<int> recipeIds(dynamic values) => values is List
      ? values.whereType<int>().where((i) => i >= 0 && i < recipes.length)
      : const <int>[];
  Set<String> strings(dynamic values, Set<String> fallback) => values is List
      ? values
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
      : fallback;
  Future<void> load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      final raw = prefs!.get('kitchen');
      final data = raw is String ? jsonDecode(raw) : null;
      if (data is Map) {
        final slots = data['plan'];
        if (slots is Map) {
          for (final e in slots.entries) {
            final id = e.value;
            if (e.key is String &&
                RegExp(r'^[0-6]-[0-3]$').hasMatch(e.key) &&
                id is int &&
                id >= 0 &&
                id < recipes.length) {
              plan[e.key] = id;
            }
          }
        }
        final savedPortions = data['portions'];
        if (savedPortions is Map) {
          for (final slot in savedPortions.entries) {
            if (slot.key is! String ||
                !RegExp(r'^[0-6]-[0-3]$').hasMatch(slot.key) ||
                slot.value is! Map) {
              continue;
            }
            for (final item in (slot.value as Map).entries) {
              if (_foods.containsKey(item.key) &&
                  item.value is int &&
                  item.value > 0) {
                portions.putIfAbsent(slot.key, () => {})[item.key] = item.value;
              }
            }
          }
        }
        final ingredients = data['pantry'];
        if (ingredients is Map) {
          for (final e in ingredients.entries) {
            if (e.key is String &&
                e.key.trim().isNotEmpty &&
                e.value is String) {
              putIngredient(e.key.trim(), e.value);
            }
          }
        }
        devices = strings(data['devices'], devices);
        shops = strings(data['shops'], shops);
        avoid = strings(data['avoid'], avoid);
        checked = strings(data['checked'], checked);
        favorites = recipeIds(data['favorites']).toSet();
        final books = data['collections'];
        if (books is Map) {
          for (final e in books.entries) {
            if (e.key is String && e.value is List) {
              collections[e.key] = recipeIds(e.value).toSet().toList();
            }
          }
        }
        refreshChecked();
      }
    } catch (_) {
      if (mounted) {
        notice('Không đọc được dữ liệu đã lưu.');
      }
    } finally {
      if (mounted) {
        setState(() => ready = true);
      }
    }
  }

  void putIngredient(String name, String quantity) {
    final existing = pantry.keys.firstWhere(
        (k) => k.toLowerCase() == name.toLowerCase(),
        orElse: () => name);
    pantry[existing] = quantity;
  }

  bool inPantry(String name) =>
      pantry.keys.any((k) => k.toLowerCase() == name.toLowerCase());
  Map<String, ({int uses, int grams})> shoppingNeeds() {
    final needs = <String, ({int uses, int grams})>{};
    void add(String name, {int uses = 0, int grams = 0}) {
      if (inPantry(name)) return;
      final old = needs[name];
      needs[name] =
          (uses: (old?.uses ?? 0) + uses, grams: (old?.grams ?? 0) + grams);
    }

    for (final id in plan.values) {
      for (final name in recipes[id].ingredients) {
        add(name, uses: 1);
      }
    }
    for (final meal in portions.values) {
      for (final item in meal.entries) {
        add(item.key, grams: item.value);
      }
    }
    return needs;
  }

  void refreshChecked() => checked.retainAll(shoppingNeeds().keys);

  Future<void> update(VoidCallback change) async {
    if (!mounted) return;
    setState(() {
      change();
      refreshChecked();
    });
    try {
      final saved = await prefs?.setString(
          'kitchen',
          jsonEncode({
            'plan': plan,
            'portions': portions,
            'pantry': pantry,
            'devices': devices.toList(),
            'shops': shops.toList(),
            'avoid': avoid.toList(),
            'checked': checked.toList(),
            'favorites': favorites.toList(),
            'collections': collections
          }));
      if (saved != true && mounted) {
        notice('Không lưu được thay đổi trên thiết bị.');
      }
    } catch (_) {
      if (mounted) {
        notice('Không lưu được thay đổi trên thiết bị.');
      }
    }
  }

  String money(int n) =>
      '${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')} đ';
  bool isAvoided(String ingredient) =>
      avoid.any((a) => ingredient.toLowerCase().contains(a.toLowerCase()));

  bool allowed(Recipe r) =>
      (r.device == 'Không cần thiết bị' || devices.contains(r.device)) &&
      !r.ingredients.any(isAvoided);
  String key(int d, int m) => '$d-$m';
  Future<String?> ask(String title, {String initial = ''}) async {
    String value = initial;

    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nhập thông tin...',
            border: OutlineInputBorder(),
          ),
          onChanged: (text) {
            value = text;
          },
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

  void choose(int m) async {
    final result = await showModalBottomSheet<int>(
        context: context,
        builder: (ctx) => ListView(children: [
              const ListTile(title: Text('Chọn món ăn')),
              for (int i = 0; i < recipes.length; i++)
                if (allowed(recipes[i]))
                  ListTile(
                      title: Text(recipes[i].name),
                      leading: Text(recipes[i].emoji),
                      onTap: () => Navigator.pop(ctx, i))
            ]));
    if (result != null) update(() => plan[key(day, m)] = result);
  }

  Future<void> generate() async {
    final ids = [
      for (int i = 0; i < recipes.length; i++)
        if (allowed(recipes[i])) i
    ];
    if (ids.isEmpty) {
      notice('Không có món phù hợp. Kiểm tra tùy chọn.');
      return;
    }
    if (plan.keys.any((slot) => !slot.endsWith('-3'))) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tạo lại thực đơn tuần?'),
          content: const Text(
              'Các món đã chọn cho bữa sáng, trưa và tối sẽ được thay bằng thực đơn mới.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tạo lại')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    update(() {
      for (int d = 0; d < 7; d++) {
        for (int m = 0; m < 3; m++) {
          plan[key(d, m)] = ids[(d * 3 + m) % ids.length];
        }
      }
    });
  }

  void notice(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  void detail(int i) {
    final r = recipes[i];
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                              child: Text(r.emoji,
                                  style: const TextStyle(fontSize: 76))),
                          Text(r.name,
                              style: Theme.of(context).textTheme.headlineSmall),
                          Text(
                              '${r.minutes} phút • ${money(r.price)} (ước tính)'),
                          const SizedBox(height: 12),
                          Text('Nguyên liệu: ${r.ingredients.join(', ')}'),
                          Text('Thiết bị: ${r.device}'),
                          Text('Dinh dưỡng: ${r.nutrition}'),
                          const SizedBox(height: 12),
                          Text(r.steps),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                              onPressed: () {
                                update(() => favorites.add(i));
                                Navigator.pop(ctx);
                              },
                              icon: const Icon(Icons.favorite_border),
                              label: const Text('Lưu yêu thích')),
                          OutlinedButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                final name = await ask('Tên bộ sưu tập');
                                if (name != null && name.isNotEmpty) {
                                  update(() => collections
                                      .putIfAbsent(name, () => [])
                                      .add(i));
                                }
                              },
                              child: const Text('Thêm vào sổ tay'))
                        ])))));
  }

  Widget heading(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        Text(b, style: const TextStyle(color: Colors.black54))
      ]));
  Widget tile(int i) => Card(
      child: ListTile(
          leading: Text(recipes[i].emoji, style: const TextStyle(fontSize: 32)),
          title: Text(recipes[i].name),
          subtitle:
              Text('${recipes[i].minutes} phút • ${money(recipes[i].price)}'),
          trailing: IconButton(
              icon: Icon(favorites.contains(i)
                  ? Icons.favorite
                  : Icons.favorite_border),
              onPressed: () => update(() => favorites.contains(i)
                  ? favorites.remove(i)
                  : favorites.add(i))),
          onTap: () => detail(i)));
  Widget home() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Thực đơn tuần', 'Nấu ngon mỗi ngày, tận dụng nguyên liệu'),
        Wrap(
            spacing: 4,
            children: List.generate(
                7,
                (i) => ChoiceChip(
                    label: Text(['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][i]),
                    selected: day == i,
                    onSelected: (_) => setState(() => day = i)))),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: generate,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Tạo thực đơn 7 ngày')),
        for (int m = 0; m < 4; m++)
          Card(
              child: ListTile(
                  leading: Text(
                      plan.containsKey(key(day, m))
                          ? recipes[plan[key(day, m)]!].emoji
                          : '＋',
                      style: const TextStyle(fontSize: 30)),
                  title: Text(meals[m]),
                  subtitle: Text(plan.containsKey(key(day, m))
                      ? recipes[plan[key(day, m)]!].name
                      : 'Thêm món ăn'),
                  onTap: () => choose(m),
                  trailing: plan.containsKey(key(day, m))
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              update(() => plan.remove(key(day, m))))
                      : null)),
        for (int m = 0; m < meals.length; m++)
          for (final entry in portions[key(day, m)]?.entries ??
              const <MapEntry<String, int>>[])
            ListTile(
                title: Text(entry.key),
                subtitle: Text('${meals[m]} · ${entry.value} g'),
                trailing: IconButton(
                    tooltip: 'Xóa định lượng',
                    onPressed: () =>
                        update(() => portions[key(day, m)]?.remove(entry.key)),
                    icon: const Icon(Icons.delete_outline))),
      ]);

  Future<void> addIngredient() async {
    final n = await ask('Tên nguyên liệu');

    if (!mounted || n == null || n.trim().isEmpty) return;

    final q = await ask(
      'Số lượng / hạn sử dụng',
      initial: '1 phần',
    );

    if (!mounted || q == null || q.trim().isEmpty) return;

    update(() {
      putIngredient(n.trim(), q.trim());
    });

    notice('Đã thêm $n vào tủ lạnh');
  }

  Future<void> scan() async {
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.camera);
      if (!mounted || photo == null) return;
      notice('Đã chụp ảnh. Bản này cần bạn xác nhận nguyên liệu thủ công.');
      await addIngredient();
    } catch (e) {
      if (mounted) notice('Không mở được camera. Bạn có thể nhập nguyên liệu.');
    }
  }

  Widget fridge() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Tủ lạnh của tôi', 'Quản lý nguyên liệu đang có'),
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: scan,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Chụp ảnh')),
          OutlinedButton(
              onPressed: addIngredient, child: const Text('Thêm nguyên liệu'))
        ]),
        for (final e in pantry.entries)
          Card(
              child: ListTile(
                  title: Text(e.key),
                  subtitle: Text(e.value),
                  onTap: () async {
                    final q =
                        await ask('Số lượng / hạn sử dụng', initial: e.value);
                    if (q != null && q.isNotEmpty) {
                      update(() => pantry[e.key] = q);
                    }
                  },
                  trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => update(() => pantry.remove(e.key))))),
        heading('Món có thể nấu', 'Gợi ý theo nguyên liệu trùng khớp'),
        for (int i = 0; i < recipes.length; i++)
          if (allowed(recipes[i]) && recipes[i].ingredients.any(inPantry))
            tile(i)
      ]);
  Widget book() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Kho công thức', 'Món ăn Việt dễ làm'),
        TextField(
            controller: searchController,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Tìm món hoặc nguyên liệu'),
            onChanged: (s) => setState(() => query = s)),
        SwitchListTile(
            title: const Text('Chỉ món yêu thích'),
            value: matched,
            onChanged: (v) => setState(() => matched = v)),
        for (int i = 0; i < recipes.length; i++)
          if ((!matched || favorites.contains(i)) &&
              ('${recipes[i].name} ${recipes[i].ingredients.join(' ')}'
                  .toLowerCase()
                  .contains(query.toLowerCase())))
            tile(i),
        heading('Sổ tay', 'Bộ sưu tập cá nhân'),
        for (final e in collections.entries)
          ExpansionTile(
              title: Text(e.key),
              children: [for (final i in e.value.toSet()) tile(i)])
      ]);

  Widget grocery() {
    final counts = shoppingNeeds();
    final total = plan.values.fold<int>(
      0,
      (sum, i) => sum + recipes[i].price,
    );

    final storeNames = stores.keys.toList();

    storeNames.sort((a, b) {
      final first = shops.contains(a) ? 0 : 1;
      final second = shops.contains(b) ? 0 : 1;
      return first.compareTo(second);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Danh sách đi chợ',
          'Tổng hợp nguyên liệu từ thực đơn',
        ),

        // Tổng chi phí ước tính
        Card(
          color: const Color(0xFFE8F5E9),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Colors.green,
                  size: 36,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Chi phí món ăn ước tính'),
                      Text(
                        money(total),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 15),

        // Danh sách nguyên liệu
        if (counts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.shopping_basket_outlined,
                      size: 45,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 10),
                    Text('Chưa có nguyên liệu cần mua'),
                    Text(
                      'Hãy thêm món ăn vào thực đơn',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ),

        for (final e in counts.entries)
          Card(
            child: CheckboxListTile(
              activeColor: Colors.green,
              value: checked.contains(e.key),
              title: Text(
                e.key,
                style: TextStyle(
                  decoration: checked.contains(e.key)
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
              subtitle: Text(
                [
                  if (e.value.uses > 0) 'Dùng trong ${e.value.uses} phần món',
                  if (e.value.grams > 0) '${e.value.grams} g theo định lượng',
                ].join(' · '),
              ),
              onChanged: (v) {
                update(() {
                  if (v == true) {
                    checked.add(e.key);
                  } else {
                    checked.remove(e.key);
                  }
                });
              },
            ),
          ),

        const SizedBox(height: 15),

        heading(
          'Siêu thị Việt Nam',
          'Chọn nơi bạn muốn mua sắm',
        ),

        // Hiển thị toàn bộ siêu thị
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: storeNames.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.1,
          ),
          itemBuilder: (context, index) {
            final s = storeNames[index];
            final color = storeColors[s] ?? Colors.green;
            final isFavorite = shops.contains(s);

            return Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isFavorite ? Colors.green : Colors.grey.shade300,
                  width: isFavorite ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  try {
                    final success = await launchUrl(
                      Uri.parse(stores[s]!),
                      mode: LaunchMode.externalApplication,
                    );

                    if (!success && mounted) {
                      notice('Không mở được website');
                    }
                  } catch (_) {
                    if (mounted) {
                      notice('Không mở được website');
                    }
                  }
                },
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton(
                        icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: isFavorite ? Colors.red : Colors.grey,
                        ),
                        onPressed: () {
                          update(() {
                            if (isFavorite) {
                              shops.remove(s);
                            } else {
                              shops.add(s);
                            }
                          });
                        },
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.storefront,
                            color: color,
                            size: 42,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Mua sắm',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 20),

        const Text(
          'Chi phí chỉ mang tính tham khảo. '
          'Vui lòng kiểm tra giá thực tế tại siêu thị.',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget profile() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Cá nhân hóa', 'Thiết lập căn bếp của bạn'),
        const Text('Thiết bị nhà bếp'),
        Wrap(spacing: 8, children: [
          for (final d in appliances)
            FilterChip(
                label: Text(d),
                selected: devices.contains(d),
                onSelected: (v) =>
                    update(() => v ? devices.add(d) : devices.remove(d)))
        ]),
        const SizedBox(height: 20),
        const Text('Siêu thị yêu thích'),
        Wrap(spacing: 8, children: [
          for (final s in stores.keys)
            FilterChip(
                label: Text(s),
                selected: shops.contains(s),
                onSelected: (v) =>
                    update(() => v ? shops.add(s) : shops.remove(s)))
        ]),
        const SizedBox(height: 20),
        const Text('Nguyên liệu cần tránh / dị ứng'),
        Wrap(spacing: 8, children: [
          for (final a in avoid)
            InputChip(
                label: Text(a), onDeleted: () => update(() => avoid.remove(a)))
        ]),
        OutlinedButton(
            onPressed: () async {
              final a = await ask('Nguyên liệu cần tránh');
              if (a != null && a.isNotEmpty) update(() => avoid.add(a));
            },
            child: const Text('Thêm nguyên liệu cần tránh')),
        const Text(
            'Luôn kiểm tra thành phần và nguy cơ nhiễm chéo nếu có dị ứng. Giá trong ứng dụng chỉ là minh họa.')
      ]);
  @override
  Widget build(BuildContext context) => Theme(
      data: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff65a30d)),
          scaffoldBackgroundColor: const Color(0xfffafbf7)),
      child: PopScope(
          canPop: !showNutrition,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && showNutrition) setTab(2);
          },
          child: Scaffold(
              appBar: AppBar(
                leading: showNutrition
                    ? BackButton(onPressed: () => setTab(2))
                    : null,
                title: const Text('Bếp Xanh 🌿',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                actions: [
                  if (tab == 2 && !showNutrition)
                    IconButton(
                        tooltip: 'Dinh dưỡng',
                        icon: const Icon(Icons.restaurant),
                        onPressed: () => setState(() => showNutrition = true)),
                ],
              ),
              body: !ready
                  ? const Center(child: CircularProgressIndicator())
                  : showNutrition
                      ? _NutritionMenu(this)
                      : SafeArea(
                          child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: [
                                home,
                                fridge,
                                book,
                                grocery,
                                profile
                              ][tab]())),
              bottomNavigationBar: NavigationBar(
                  selectedIndex: tab,
                  onDestinationSelected: setTab,
                  destinations: const [
                    NavigationDestination(
                        icon: Icon(Icons.calendar_month), label: 'Thực đơn'),
                    NavigationDestination(
                        icon: Icon(Icons.kitchen), label: 'Tủ lạnh'),
                    NavigationDestination(
                        icon: Icon(Icons.menu_book), label: 'Công thức'),
                    NavigationDestination(
                        icon: Icon(Icons.shopping_cart), label: 'Đi chợ'),
                    NavigationDestination(
                        icon: Icon(Icons.person), label: 'Cá nhân')
                  ]))));
}
