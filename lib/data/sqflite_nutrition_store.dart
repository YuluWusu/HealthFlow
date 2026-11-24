import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/meal_combo.dart';
import '../models/nutrition.dart';
import 'db/db_conventions.dart';
import 'db/tables/nutrition_tables.dart';
import 'nutrition_cloud.dart';
import 'nutrition_store.dart';

/// Lưu dinh dưỡng trong SQLite dùng chung của nhóm (`healthflow.db`, bảng của
/// [NutritionTables]) và đẩy mỗi thay đổi lên Firestore qua [NutritionCloud].
/// Ghi máy trước, đám mây sau; lỗi đám mây bị bỏ qua.
class SqfliteNutritionStore implements NutritionStore, KvStore {
  SqfliteNutritionStore._(this._db, this._cloud, this._kv);

  final Database _db;
  final NutritionCloud? _cloud;
  final Map<String, String> _kv;
  final List<FoodItem> _catalog = InMemoryNutritionStore.seedCatalog();

  /// [legacy]: nếu có, lần mở đầu tiên chép dữ liệu cũ từ shared_preferences sang
  /// (không xóa bản cũ).
  static Future<SqfliteNutritionStore> open(
    Database db, {
    SharedPreferences? legacy,
    NutritionCloud? cloud,
  }) async {
    await NutritionTables.create(db); // idempotent; thêm bảng kv cho DB đã tạo từ trước
    final kv = {
      for (final r in await db.query(NutritionTables.tableKv)) r['k'] as String: r['v'] as String,
    };
    final store = SqfliteNutritionStore._(db, cloud, kv);
    if (legacy != null && !kv.containsKey(_migratedKey)) await store._migrate(legacy);
    return store;
  }

  static const _migratedKey = '_migrated_prefs_v1';
  static const _cupKey = 'hf_water_cup_v1_'; // + userId; đi theo kv nên tự đồng bộ

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _up(String user, String col, String id, Map<String, Object?> data) {
    _cloud?.put(user, col, id, data).catchError((Object _) {});
  }

  void _down(String user, String col, String id) {
    _cloud?.remove(user, col, id).catchError((Object _) {});
  }

  // Khóa kv dạng `hf_<tên>_v1_<userId>`; khóa không gắn người dùng (mã vạch) chỉ lưu máy.
  static final _kvUser = RegExp(r'^hf_.*?_v1_(.+)$');

  Future<void> _putKv(String key, String value) {
    _kv[key] = value;
    return _db.insert(NutritionTables.tableKv, withSyncMeta({'k': key, 'v': value}),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- KvStore ----
  @override
  String? get(String key) => _kv[key];

  @override
  Future<void> set(String key, String value) async {
    await _putKv(key, value);
    final u = _kvUser.firstMatch(key)?.group(1);
    if (u != null) _up(u, 'nutrition_kv', key, {'v': value});
  }

  @override
  Future<void> remove(String key) async {
    _kv.remove(key);
    await _db.delete(NutritionTables.tableKv, where: 'k = ?', whereArgs: [key]);
    final u = _kvUser.firstMatch(key)?.group(1);
    if (u != null) _down(u, 'nutrition_kv', key);
  }

  // ---- NutritionStore ----
  @override
  Future<List<FoodItem>> catalog() async => List.unmodifiable(_catalog);

  @override
  Future<FoodItem?> findFood(String foodId) async {
    for (final food in _catalog) {
      if (food.id == foodId) return food;
    }
    return null;
  }

  List<MealEntry> _entries(List<Map<String, Object?>> rows) {
    final out = <MealEntry>[];
    for (final r in rows) {
      try {
        out.add(MealEntry.fromMap(r));
      } catch (_) {} // dòng hỏng thì bỏ qua thay vì làm app sập
    }
    return out;
  }

  @override
  Future<List<MealEntry>> entriesByDay(String userId, DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final rows = await _db.query(
      NutritionTables.tableMealEntries,
      where: 'user_id = ? AND eaten_at >= ? AND eaten_at < ?',
      whereArgs: [userId, start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'eaten_at ASC',
    );
    return _entries(rows);
  }

  @override
  Future<List<MealEntry>> allEntries(String userId) async => _entries(await _db.query(
        NutritionTables.tableMealEntries,
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'eaten_at DESC',
      ));

  Future<int> _putMeal(MealEntry e, {ConflictAlgorithm c = ConflictAlgorithm.replace}) =>
      _db.insert(NutritionTables.tableMealEntries, withSyncMeta(e.toMap()), conflictAlgorithm: c);

  @override
  Future<void> insertEntry(MealEntry entry) async {
    await _putMeal(entry);
    _up(entry.userId, 'meal_entries', entry.id, entry.toMap());
  }

  @override
  Future<void> updateEntry(MealEntry entry) async {
    final n = await _db.update(NutritionTables.tableMealEntries, withSyncMeta(entry.toMap()),
        where: 'id = ?', whereArgs: [entry.id]);
    if (n > 0) _up(entry.userId, 'meal_entries', entry.id, entry.toMap());
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    final rows = await _db.query(NutritionTables.tableMealEntries,
        columns: ['user_id'], where: 'id = ?', whereArgs: [entryId]);
    await _db.delete(NutritionTables.tableMealEntries, where: 'id = ?', whereArgs: [entryId]);
    if (rows.isNotEmpty) _down(rows.first['user_id'] as String, 'meal_entries', entryId);
  }

  Map<String, Object?> _comboRow(MealCombo c) {
    final m = c.toMap();
    return {'id': c.id, 'user_id': c.userId, 'name': c.name, 'items_json': jsonEncode(m['items'])};
  }

  Future<int> _putCombo(MealCombo c, {ConflictAlgorithm a = ConflictAlgorithm.replace}) =>
      _db.insert(NutritionTables.tableMealCombos, withSyncMeta(_comboRow(c)), conflictAlgorithm: a);

  @override
  Future<List<MealCombo>> combos(String userId) async {
    final rows = await _db.query(NutritionTables.tableMealCombos,
        where: 'user_id = ?', whereArgs: [userId]);
    final out = <MealCombo>[];
    for (final r in rows) {
      try {
        out.add(MealCombo.fromMap({
          'id': r['id'],
          'user_id': r['user_id'],
          'name': r['name'],
          'items': jsonDecode(r['items_json'] as String),
        }));
      } catch (_) {}
    }
    return out;
  }

  @override
  Future<void> saveCombo(MealCombo combo) async {
    await _putCombo(combo);
    _up(combo.userId, 'meal_combos', combo.id, combo.toMap());
  }

  @override
  Future<void> deleteCombo(String comboId) async {
    final rows = await _db.query(NutritionTables.tableMealCombos,
        columns: ['user_id'], where: 'id = ?', whereArgs: [comboId]);
    await _db.delete(NutritionTables.tableMealCombos, where: 'id = ?', whereArgs: [comboId]);
    if (rows.isNotEmpty) _down(rows.first['user_id'] as String, 'meal_combos', comboId);
  }

  @override
  Future<int> waterMl(String userId, DateTime day) async {
    final rows = await _db.query(NutritionTables.tableWaterLogs,
        columns: ['ml'], where: 'user_id = ? AND day_key = ?', whereArgs: [userId, _day(day)]);
    return rows.isEmpty ? 0 : rows.first['ml'] as int;
  }

  Future<void> _putWater(String userId, String dayKey, int ml) => _db.insert(
      NutritionTables.tableWaterLogs, withSyncMeta({'user_id': userId, 'day_key': dayKey, 'ml': ml}),
      conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> setWaterMl(String userId, DateTime day, int ml) async {
    await _putWater(userId, _day(day), ml);
    _up(userId, 'water_logs', _day(day), {'user_id': userId, 'day_key': _day(day), 'ml': ml});
  }

  @override
  Future<Map<DateTime, int>> allWater(String userId) async {
    final rows = await _db.query(NutritionTables.tableWaterLogs,
        where: 'user_id = ?', whereArgs: [userId]);
    return {
      for (final r in rows)
        () {
          final p = (r['day_key'] as String).split('-').map(int.parse).toList();
          return DateTime(p[0], p[1], p[2]);
        }(): r['ml'] as int,
    };
  }

  @override
  Future<int?> waterCupMl(String userId) async => int.tryParse(_kv['$_cupKey$userId'] ?? '');

  @override
  Future<void> setWaterCupMl(String userId, int ml) => set('$_cupKey$userId', '$ml');

  // ---- khôi phục từ mây (máy mới / cài lại app / nút "Khôi phục") ----

  /// Mặc định chỉ khôi phục khi máy chưa có dữ liệu nào của [userId]; [force] thì gộp mọi
  /// bản ghi còn thiếu (bản ghi đã có trên máy được giữ nguyên). Trả `true` nếu có gì được thêm.
  Future<bool> restoreFromCloud(String userId, {bool force = false}) async {
    final cloud = _cloud;
    if (cloud == null) return false;
    try {
      if (!force) {
        for (final t in [
          NutritionTables.tableMealEntries,
          NutritionTables.tableMealCombos,
          NutritionTables.tableWaterLogs,
        ]) {
          if ((await _db.query(t, where: 'user_id = ?', whereArgs: [userId], limit: 1)).isNotEmpty) {
            return false;
          }
        }
      }
      final data = await cloud.pull(userId);
      var any = false;
      for (final d in (data['meal_entries'] ?? {}).values) {
        if (await _putMeal(MealEntry.fromMap(d), c: ConflictAlgorithm.ignore) > 0) any = true;
      }
      for (final d in (data['meal_combos'] ?? {}).values) {
        if (await _putCombo(MealCombo.fromMap(d), a: ConflictAlgorithm.ignore) > 0) any = true;
      }
      for (final e in (data['water_logs'] ?? {}).entries) {
        final ml = (e.value['ml'] as num).toInt();
        if (force || await waterMl(userId, _parse(e.key)) == 0) {
          await _putWater(userId, e.key, ml);
          any = true;
        }
      }
      for (final e in (data['nutrition_kv'] ?? {}).entries) {
        final v = e.value['v'];
        if (v is String && (force ? !_kv.containsKey(e.key) : true)) {
          await _putKv(e.key, v);
          any = true;
        }
      }
      return any;
    } catch (_) {
      return false;
    }
  }

  static DateTime _parse(String s) {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  // ---- chuyển dữ liệu cũ từ shared_preferences ----
  Future<void> _migrate(SharedPreferences prefs) async {
    List<dynamic> list(String key) {
      try {
        final raw = prefs.getString(key);
        return raw == null || raw.isEmpty ? [] : jsonDecode(raw) as List<dynamic>;
      } catch (_) {
        return [];
      }
    }

    Map<String, dynamic> map(String key) {
      try {
        final raw = prefs.getString(key);
        return raw == null || raw.isEmpty ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {
        return {};
      }
    }

    for (final m in list('hf_meals_v1')) {
      try {
        await _putMeal(MealEntry.fromMap(Map<String, Object?>.from(m as Map)));
      } catch (_) {}
    }
    for (final m in list('hf_combos_v1')) {
      try {
        await _putCombo(MealCombo.fromMap(Map<String, Object?>.from(m as Map)));
      } catch (_) {}
    }
    for (final e in map('hf_water_v1').entries) {
      final i = e.key.lastIndexOf('|'); // khóa dạng `userId|yyyy-mm-dd`
      if (i > 0) await _putWater(e.key.substring(0, i), e.key.substring(i + 1), (e.value as num).toInt());
    }
    for (final e in map('hf_water_cup_v1').entries) {
      await _putKv('$_cupKey${e.key}', '${(e.value as num).toInt()}');
    }
    const moved = {'hf_meals_v1', 'hf_combos_v1', 'hf_water_v1', 'hf_water_cup_v1'};
    for (final k in prefs.getKeys()) {
      final v = prefs.get(k);
      if (k.startsWith('hf_') && !moved.contains(k) && v is String) await _putKv(k, v);
    }
    await _putKv(_migratedKey, '1');
  }
}
