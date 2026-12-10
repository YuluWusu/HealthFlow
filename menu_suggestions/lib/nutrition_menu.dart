part of 'main.dart';

const _green = Color(0xff198459);
const _ink = Color(0xff20342b);
const _muted = Color(0xff54665c);
const _brown = Color(0xff201811);
const _mealLabels = ['Bữa sáng', 'Bữa trưa', 'Bữa tối', 'Bữa phụ'];
const _categories = ['Món Việt', 'Rau củ', 'Đồ uống', 'Tự nấu'];
const _photos = ['noodles', 'salad', 'drink', 'rice'];
const _foods = <String, String>{
  'Cơm trắng (chín)': 'Tinh bột',
  'Bún tươi': 'Tinh bột',
  'Khoai lang luộc': 'Tinh bột',
  'Khoai tây luộc': 'Tinh bột',
  'Yến mạch (khô)': 'Tinh bột',
  'Đậu hũ': 'Đạm',
  'Trứng': 'Đạm',
  'Cà chua': 'Rau củ',
  'Dưa leo': 'Rau củ',
  'Chuối': 'Trái cây',
};

// Example serving values shown in the supplied menu reference.
const _servings = {
  'Phở bò chay': (
    '303 kcal · 1 phần (460 g)',
    ['P 18,9 g', 'C 50,2 g', 'F 2,9 g']
  ),
  'Phở gà chay': (
    '288 kcal · 1 phần (460 g)',
    ['P 14,4 g', 'C 50,1 g', 'F 3,4 g']
  ),
  'Bún riêu chay': (
    '276 kcal · 1 phần (510 g)',
    ['P 13 g', 'C 47,9 g', 'F 4,2 g']
  ),
};
const _per100 = {
  'Cơm trắng (chín)': '130 kcal · Đạm 2,7 g · Carb 28 g · Béo 0,3 g',
  'Bún tươi': '110 kcal · Đạm 1,8 g · Carb 26 g · Béo 0,1 g',
  'Khoai lang luộc': '86 kcal · Đạm 1,6 g · Carb 20 g · Béo 0,1 g',
  'Khoai tây luộc': '87 kcal · Đạm 1,9 g · Carb 20 g · Béo 0,1 g',
  'Yến mạch (khô)': '389 kcal · Đạm 16,9 g · Carb 66 g · Béo 6,9 g',
};

class _NutritionMenu extends StatefulWidget {
  final _KitchenState kitchen;
  const _NutritionMenu(this.kitchen);
  @override
  State<_NutritionMenu> createState() => _NutritionMenuState();
}

class _NutritionMenuState extends State<_NutritionMenu> {
  _KitchenState get kitchen => widget.kitchen;
  bool grams = false;
  int meal = 2, category = 0, section = 1;
  String filter = 'Tất cả', query = '';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void changeMode(bool value) {
    if (grams == value) return;
    setState(() {
      grams = value;
      filter = 'Tất cả';
      query = '';
      search.clear();
    });
  }

  Widget pill(String text, bool selected, VoidCallback action,
      {IconData? icon, bool segmented = false}) {
    final fg = selected
        ? (segmented ? Colors.white : const Color(0xff145482))
        : _muted;
    return Padding(
        padding: EdgeInsets.only(right: segmented ? 0 : 6),
        child: Semantics(
            selected: selected,
            child: TextButton(
                style: TextButton.styleFrom(
                    backgroundColor: selected
                        ? (segmented ? _green : const Color(0xffdef1ff))
                        : (segmented
                            ? Colors.transparent
                            : const Color(0xfff7f6f1)),
                    foregroundColor: fg,
                    minimumSize: Size(0, segmented ? 40 : 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(segmented ? 12 : 22))),
                onPressed: action,
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 15),
                        const SizedBox(width: 5)
                      ],
                      Flexible(
                          child: Text(text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500)))
                    ]))));
  }

  Widget strip(List<Widget> items) => SingleChildScrollView(
      scrollDirection: Axis.horizontal, child: Row(children: items));
  bool vegetarian(Recipe r) =>
      !r.ingredients.any((n) => ['Thịt heo', 'Cá'].contains(n));
  bool matches(int i) {
    final r = recipes[i];
    if (!('${r.name} ${r.ingredients.join(' ')}'
        .toLowerCase()
        .contains(query))) {
      return false;
    }
    if (category == 0 && [4, 7].contains(i)) return false;
    if (category == 1 && ![0, 2, 3, 7].contains(i)) return false;
    if (category == 2 && i != 4) return false;
    if (filter == 'Chay' && !vegetarian(r)) return false;
    if (filter == 'Mặn' && vegetarian(r)) return false;
    if (filter == 'Món nước' && ![2, 8, 10, 11, 12].contains(i)) return false;
    return true;
  }

  Future<void> addDish(int i) async {
    if (!kitchen.allowed(recipes[i])) {
      kitchen.notice(
          'Món này chưa phù hợp với thiết bị hoặc nguyên liệu cần tránh.');
      return;
    }
    final slot = kitchen.key(kitchen.day, meal);
    final old = kitchen.plan[slot];
    if (old != null && old != i) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title:
                      Text('Đổi món cho ${_mealLabels[meal].toLowerCase()}?'),
                  content: Text(
                      'Thay ${recipes[old].name} bằng ${recipes[i].name}.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Hủy')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Đổi món'))
                  ]));
      if (ok != true || !mounted) return;
    }
    kitchen.update(() => kitchen.plan[slot] = i);
    kitchen.notice('Đã thêm ${recipes[i].name} · ${_mealLabels[meal]}');
  }

  Future<void> addFood(String name) async {
    if (kitchen.isAvoided(name)) {
      kitchen.notice('$name nằm trong danh sách nguyên liệu cần tránh.');
      return;
    }
    final slot = kitchen.key(kitchen.day, meal);
    final old = kitchen.portions[slot]?[name];
    final form = GlobalKey<FormState>();
    int? amount;
    final result = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(name),
                content: Form(
                    key: form,
                    child: TextFormField(
                        autofocus: true,
                        initialValue: (old ?? 100).toString(),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: 'Khối lượng · ${_mealLabels[meal]}',
                            suffixText: 'g'),
                        validator: (v) {
                          amount = int.tryParse(v?.trim() ?? '');
                          return amount == null || amount! <= 0
                              ? 'Nhập số gram nguyên lớn hơn 0'
                              : null;
                        })),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Hủy')),
                  FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(ctx, amount);
                        }
                      },
                      child: const Text('Lưu'))
                ]));
    if (result == null || !mounted) return;
    kitchen.update(
        () => kitchen.portions.putIfAbsent(slot, () => {})[name] = result);
    kitchen.notice('Đã lưu $result g $name · ${_mealLabels[meal]}');
  }

  Widget card(String name, String subtitle, VoidCallback add, {int? id}) {
    final serving = _servings[name];
    const tints = [Color(0xffdcefe0), Color(0xffdceafa), Color(0xffffe8cc)];
    return Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 8),
        color: const Color(0xfffffefa),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ListTile(
            contentPadding: const EdgeInsets.only(left: 12, right: 4),
            onTap: id == null ? add : () => kitchen.detail(id),
            leading: id == null
                ? null
                : Container(
                    width: 48,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: const Color(0xfff0e8d9),
                        borderRadius: BorderRadius.circular(12)),
                    child: serving != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset('assets/menu/noodles.jpg',
                                fit: BoxFit.cover, width: 48, height: 52))
                        : Text(recipes[id].emoji,
                            style: const TextStyle(fontSize: 31))),
            title: Text(name,
                style: const TextStyle(
                    color: _ink, fontSize: 15, fontWeight: FontWeight.w700)),
            subtitle:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(serving != null ? '${serving.$1} · ước tính' : subtitle,
                  style: const TextStyle(color: _muted, fontSize: 12)),
              if (_per100.containsKey(name))
                Text('Ước tính / 100 g: ${_per100[name]}',
                    style: const TextStyle(fontSize: 11, color: _muted)),
              if (serving != null)
                Wrap(spacing: 4, children: [
                  for (final (index, tag) in serving.$2.indexed)
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: tints[index],
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(tag,
                            style: const TextStyle(fontSize: 10, color: _ink)))
                ])
              else if (id != null)
                Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(recipes[id].nutrition,
                        style: const TextStyle(
                            fontSize: 11,
                            color: _green,
                            fontWeight: FontWeight.w600)))
            ]),
            trailing: IconButton(
                tooltip: 'Thêm $name',
                onPressed: add,
                icon: const Icon(Icons.add_circle, color: _green))));
  }

  @override
  Widget build(BuildContext context) {
    final ids = [
      for (int i = 0; i < recipes.length; i++)
        if (matches(i)) i
    ]..sort((a, b) {
        final first = _servings.containsKey(recipes[a].name) ? 0 : 1;
        final second = _servings.containsKey(recipes[b].name) ? 0 : 1;
        return first == second ? a.compareTo(b) : first.compareTo(second);
      });
    final foods = _foods.keys
        .where((n) =>
            (filter == 'Tất cả' || _foods[n] == filter) &&
            n.toLowerCase().contains(query))
        .toList();
    return ColoredBox(
        color: _brown,
        child: ListView(
            padding: EdgeInsets.zero,
            key: const PageStorageKey('nutrition'),
            children: [
              Stack(children: [
                Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 315,
                    child: Image.asset('assets/menu/kitchen.jpg',
                        fit: BoxFit.cover)),
                Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 317,
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                          Colors.black.withValues(alpha: .43),
                          Colors.black.withValues(alpha: .51),
                          _brown
                        ])))),
                SafeArea(
                    bottom: false,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [
                                const Expanded(
                                    child: Text('Dinh dưỡng',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800))),
                                IconButton(
                                    color: Colors.white,
                                    tooltip: 'Sổ tay công thức',
                                    icon: const Icon(Icons.bookmarks_outlined),
                                    onPressed: () =>
                                        setState(() => section = 3)),
                                IconButton(
                                    color: Colors.white,
                                    tooltip: 'Cá nhân hóa',
                                    onPressed: () => kitchen.setTab(4),
                                    icon: const Icon(Icons.tune))
                              ]),
                              Row(children: [
                                for (final (i, title) in [
                                  'Hôm nay',
                                  'Thực đơn',
                                  'Thống kê'
                                ].indexed)
                                  Expanded(
                                      child: TextButton(
                                          style: TextButton.styleFrom(
                                              foregroundColor: Colors.white,
                                              backgroundColor: section == i
                                                  ? Colors.white24
                                                  : Colors.transparent),
                                          onPressed: () {
                                            setState(() => section = i);
                                            if (i == 0) {
                                              kitchen.setDay(
                                                  DateTime.now().weekday - 1);
                                            }
                                          },
                                          child: Text(title,
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.bold))))
                              ]),
                              const SizedBox(height: 14),
                              if (section == 3)
                                Card(
                                    color: Colors.white,
                                    child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: kitchen.book())),
                              if (section == 0)
                                Card(
                                    color: Colors.white,
                                    child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: kitchen.home())),
                              if (section == 2)
                                card(
                                    'Thực đơn tuần',
                                    '${kitchen.plan.length} bữa đã chọn món · ${kitchen.pantry.length} nguyên liệu trong tủ',
                                    () => kitchen.setTab(0)),
                              if (section == 1) ...[
                                Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                        color: const Color(0xfff4f3ee),
                                        borderRadius:
                                            BorderRadius.circular(15)),
                                    child: Row(children: [
                                      Expanded(
                                          child: pill('Theo món ăn', !grams,
                                              () => changeMode(false),
                                              segmented: true)),
                                      Expanded(
                                          child: pill('Theo định lượng (g)',
                                              grams, () => changeMode(true),
                                              segmented: true))
                                    ])),
                                const SizedBox(height: 10),
                                TextField(
                                    controller: search,
                                    onChanged: (v) => setState(
                                        () => query = v.trim().toLowerCase()),
                                    decoration: InputDecoration(
                                        filled: true,
                                        fillColor: const Color(0xfff8f7f3),
                                        hintText: grams
                                            ? 'Tìm nguyên liệu: cơm, trứng…'
                                            : 'Tìm món: bún, cơm, salad…',
                                        hintStyle:
                                            const TextStyle(fontSize: 14),
                                        prefixIcon: const Icon(Icons.search),
                                        suffixIcon: IconButton(
                                            tooltip: 'Chụp ảnh nguyên liệu',
                                            onPressed: kitchen.scan,
                                            icon: const Icon(
                                                Icons.camera_alt_outlined)),
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            borderSide: BorderSide.none))),
                                const SizedBox(height: 12),
                                if (!grams) ...[
                                  Row(children: [
                                    for (int i = 0; i < _categories.length; i++)
                                      Expanded(
                                          child: Padding(
                                              padding: EdgeInsets.only(
                                                  right: i == 3 ? 0 : 7),
                                              child: Semantics(
                                                  selected: category == i,
                                                  button: true,
                                                  child: GestureDetector(
                                                      onTap: () => setState(
                                                          () => category = i),
                                                      child: Container(
                                                          height: 80,
                                                          alignment: Alignment
                                                              .bottomCenter,
                                                          padding: const EdgeInsets.only(
                                                              bottom: 7),
                                                          decoration: BoxDecoration(
                                                              border: category == i
                                                                  ? Border.all(
                                                                      color: const Color(0xffbedfc6),
                                                                      width: 2)
                                                                  : null,
                                                              borderRadius: BorderRadius.circular(16),
                                                              image: DecorationImage(image: AssetImage('assets/menu/${_photos[i]}.jpg'), fit: BoxFit.cover),
                                                              gradient: null),
                                                          child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text(_categories[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))))))))
                                  ]),
                                  const SizedBox(height: 12)
                                ],
                                strip([
                                  for (final (i, label) in _mealLabels.indexed)
                                    pill(label, meal == i,
                                        () => setState(() => meal = i),
                                        icon: [
                                          Icons.coffee,
                                          Icons.lunch_dining,
                                          Icons.dinner_dining,
                                          Icons.cookie
                                        ][i])
                                ]),
                                const SizedBox(height: 6),
                                strip([
                                  for (final f in grams
                                      ? [
                                          'Tất cả',
                                          'Tinh bột',
                                          'Đạm',
                                          'Rau củ',
                                          'Trái cây'
                                        ]
                                      : ['Tất cả', 'Chay', 'Mặn', 'Món nước'])
                                    pill(f, filter == f,
                                        () => setState(() => filter = f))
                                ]),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    child: Row(children: [
                                      Icon(
                                          grams
                                              ? Icons.eco
                                              : Icons.ramen_dining,
                                          color: grams
                                              ? Colors.greenAccent
                                              : Colors.amber,
                                          size: 21),
                                      const SizedBox(width: 8),
                                      Flexible(
                                          child: Text(
                                              grams
                                                  ? 'Nguyên liệu · tính theo gram'
                                                  : _categories[category],
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight:
                                                      FontWeight.bold))),
                                      const SizedBox(width: 8),
                                      Text(
                                          '${grams ? foods.length : ids.length}',
                                          style: const TextStyle(
                                              color: Colors.white70))
                                    ])),
                                if (grams)
                                  for (final n in foods)
                                    card(
                                        n,
                                        '${_foods[n]} · ${kitchen.portions[kitchen.key(kitchen.day, meal)]?[n] ?? 100} g',
                                        () => addFood(n))
                                else
                                  for (final i in ids)
                                    card(
                                        recipes[i].name,
                                        '${recipes[i].minutes} phút · ${kitchen.money(recipes[i].price)}',
                                        () => addDish(i),
                                        id: i),
                                if (grams ? foods.isEmpty : ids.isEmpty)
                                  const Text('Không tìm thấy kết quả phù hợp.',
                                      style: TextStyle(color: Colors.white)),
                              ]
                            ])))
              ])
            ]));
  }
}
