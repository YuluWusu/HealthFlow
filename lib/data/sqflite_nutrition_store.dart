import 'dart:async';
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
/// Ghi máy trước, đám mây sau; nếu mất mạng bản ghi giữ `synced = 0` và sẽ
/// được đẩy bù khi gọi [syncPending].
class SqfliteNutritionStore implements NutritionStore, KvStore {
  SqfliteNutritionStore._(this._db, this._cloud, this._kv, this._catalog);

  final Database _db;
  final NutritionCloud? _cloud;
  final Map<String, String> _kv;
  final List<FoodItem> _catalog;

  static const int _seedSynced = 2;

  /// [legacy]: nếu có, lần mở đầu tiên chép dữ liệu cũ từ shared_preferences sang
  /// (không xóa bản cũ).
  static Future<SqfliteNutritionStore> open(
    Database db, {
    SharedPreferences? legacy,
    NutritionCloud? cloud,
  }) async {
    await NutritionTables.ensureSchema(db);

    // Seed danh mục món khởi tạo vào bảng SQLite `food_items` (synced = 2,
    // user_id = '' dùng chung) và nạp trực tiếp danh mục từ bảng `food_items`.
    final seeds = InMemoryNutritionStore.seedCatalog();
    final batch = db.batch();
    for (final item in seeds) {
      batch.insert(
        NutritionTables.tableFoodItems,
        withSyncMeta({...item.toMap(), 'user_id': ''}, synced: true)
          ..[kColSynced] = _seedSynced,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);

    final foodRows = await db.query(NutritionTables.tableFoodItems);
    final loadedFoods = <FoodItem>[];
    final seenFoodIds = <String>{};
    for (final s in seeds) {
      seenFoodIds.add(s.id);
      loadedFoods.add(s);
    }
    for (final r in foodRows) {
      try {
        final item = FoodItem.fromMap(r);
        if (seenFoodIds.add(item.id)) {
          loadedFoods.add(item);
        } else {
          final idx = loadedFoods.indexWhere((f) => f.id == item.id);
          if (idx >= 0) loadedFoods[idx] = item;
        }
      } catch (_) {}
    }

    final kv = {
      for (final r in await db.query(NutritionTables.tableKv))
        r['k'] as String: r['v'] as String,
    };
    final store = SqfliteNutritionStore._(db, cloud, kv, loadedFoods);
    if (legacy != null && !kv.containsKey(_migratedKey)) {
      await store._migrate(legacy);
    }
    return store;
  }

  static const _migratedKey = '_migrated_prefs_v1';
  static const _cupKey = 'hf_water_cup_v1_';

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _up(
    String user,
    String col,
    String id,
    Map<String, Object?> data, {
    Future<void> Function()? onSynced,
  }) {
    final cloud = _cloud;
    if (cloud == null) return;
    unawaited(
      cloud.put(user, col, id, data).then((_) async {
        if (onSynced != null) await onSynced();
      }).catchError((Object _) {}),
    );
  }

  Future<void> _recordTombstone(String user, String col, String id) =>
      _db.insert(
        NutritionTables.tableDeletions,
        {
          'id': id,
          'user_id': user,
          'col': col,
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> _clearTombstone(String col, String id) => _db.delete(
        NutritionTables.tableDeletions,
        where: 'id = ? AND col = ?',
        whereArgs: [id, col],
      );

  void _down(String user, String col, String id) {
    final cloud = _cloud;
    if (cloud == null) return;
    unawaited(
      cloud.remove(user, col, id).then((_) async {
        await _clearTombstone(col, id);
      }).catchError((Object _) {}),
    );
  }

  static final _kvUser = RegExp(r'^hf_.*?_v1_(.+)$');

  Future<void> _putKv(String key, String value, {bool synced = false}) async {
    _kv[key] = value;
    await _clearTombstone('nutrition_kv', key);
    await _db.insert(
      NutritionTables.tableKv,
      withSyncMeta({'k': key, 'v': value}, synced: synced),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- KvStore ----
  @override
  String? get(String key) => _kv[key];

  @override
  Future<void> set(String key, String value) async {
    await _putKv(key, value);
    final u = _kvUser.firstMatch(key)?.group(1);
    if (u != null) {
      _up(
        u,
        'nutrition_kv',
        key,
        {'v': value},
        onSynced: () => _db.update(
          NutritionTables.tableKv,
          {kColSynced: 1},
          where: 'k = ?',
          whereArgs: [key],
        ),
      );
    }
  }

  @override
  Future<void> remove(String key) async {
    _kv.remove(key);
    await _db.delete(NutritionTables.tableKv, where: 'k = ?', whereArgs: [key]);
    final u = _kvUser.firstMatch(key)?.group(1);
    if (u != null) {
      await _recordTombstone(u, 'nutrition_kv', key);
      _down(u, 'nutrition_kv', key);
    }
  }

  // ---- NutritionStore ----
  @override
  Future<List<FoodItem>> catalog() async {
    final rows = await _db.query(NutritionTables.tableFoodItems);
    if (rows.isEmpty) return List.unmodifiable(_catalog);
    final byId = <String, FoodItem>{
      for (final f in _catalog) f.id: f,
    };
    for (final r in rows) {
      try {
        final item = FoodItem.fromMap(r);
        byId[item.id] = item;
      } catch (_) {}
    }
    _catalog
      ..clear()
      ..addAll(byId.values);
    return List.unmodifiable(_catalog);
  }

  @override
  Future<FoodItem?> findFood(String foodId) async {
    for (final food in _catalog) {
      if (food.id == foodId) return food;
    }
    final rows = await _db.query(
      NutritionTables.tableFoodItems,
      where: 'id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final item = FoodItem.fromMap(rows.first);
      _catalog.add(item);
      return item;
    } catch (_) {
      return null;
    }
  }

  Future<int> _putFood(
    FoodItem food, {
    String? userId,
    ConflictAlgorithm c = ConflictAlgorithm.replace,
    bool synced = false,
  }) async {
    await _clearTombstone('food_items', food.id);
    _catalog.removeWhere((f) => f.id == food.id);
    _catalog.add(food);
    return _db.insert(
      NutritionTables.tableFoodItems,
      withSyncMeta({...food.toMap(), 'user_id': userId ?? ''}, synced: synced),
      conflictAlgorithm: c,
    );
  }

  @override
  Future<void> saveFoodItem(FoodItem food, {String? userId}) async {
    await _putFood(food, userId: userId);
    if (userId != null) {
      _up(
        userId,
        'food_items',
        food.id,
        food.toMap(),
        onSynced: () => _db.update(
          NutritionTables.tableFoodItems,
          {kColSynced: 1},
          where: 'id = ? AND user_id = ?',
          whereArgs: [food.id, userId],
        ),
      );
    }
  }

  @override
  Future<void> deleteFoodItem(String foodId, {String? userId}) async {
    final deleted = await _db.transaction<int>((txn) async {
      final n = await txn.delete(
        NutritionTables.tableFoodItems,
        where: userId != null ? 'id = ? AND user_id = ?' : 'id = ?',
        whereArgs: userId != null ? [foodId, userId] : [foodId],
      );
      if (n > 0 && userId != null) {
        await txn.insert(
          NutritionTables.tableDeletions,
          {
            'id': foodId,
            'user_id': userId,
            'col': 'food_items',
            'deleted_at': nowEpochMs(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      return n;
    });
    if (deleted > 0) {
      _catalog.removeWhere((f) => f.id == foodId);
      if (userId != null) {
        _down(userId, 'food_items', foodId);
      }
    }
  }

  List<MealEntry> _entries(List<Map<String, Object?>> rows) {
    final out = <MealEntry>[];
    for (final r in rows) {
      try {
        out.add(MealEntry.fromMap(r));
      } catch (_) {}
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
  Future<List<MealEntry>> allEntries(String userId) async => _entries(
        await _db.query(
          NutritionTables.tableMealEntries,
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'eaten_at DESC',
        ),
      );

  Future<int> _putMeal(
    MealEntry e, {
    ConflictAlgorithm c = ConflictAlgorithm.replace,
    bool synced = false,
  }) async {
    await _clearTombstone('meal_entries', e.id);
    return _db.insert(
      NutritionTables.tableMealEntries,
      withSyncMeta(e.toMap(), synced: synced),
      conflictAlgorithm: c,
    );
  }

  @override
  Future<void> insertEntry(MealEntry entry) async {
    await _putMeal(entry);
    _up(
      entry.userId,
      'meal_entries',
      entry.id,
      entry.toCloudMap(),
      onSynced: () => _db.update(
        NutritionTables.tableMealEntries,
        {kColSynced: 1},
        where: 'id = ?',
        whereArgs: [entry.id],
      ),
    );
  }

  @override
  Future<void> updateEntry(MealEntry entry) async {
    final n = await _db.update(
      NutritionTables.tableMealEntries,
      withSyncMeta(entry.toMap()),
      where: 'id = ? AND user_id = ?',
      whereArgs: [entry.id, entry.userId],
    );
    if (n > 0) {
      _up(
        entry.userId,
        'meal_entries',
        entry.id,
        entry.toCloudMap(),
        onSynced: () => _db.update(
          NutritionTables.tableMealEntries,
          {kColSynced: 1},
          where: 'id = ? AND user_id = ?',
          whereArgs: [entry.id, entry.userId],
        ),
      );
    }
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    final ownerId = await _db.transaction<String?>((txn) async {
      final rows = await txn.query(
        NutritionTables.tableMealEntries,
        columns: ['user_id'],
        where: 'id = ?',
        whereArgs: [entryId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final u = rows.first['user_id'] as String;
      await txn.delete(
        NutritionTables.tableMealEntries,
        where: 'id = ? AND user_id = ?',
        whereArgs: [entryId, u],
      );
      await txn.insert(
        NutritionTables.tableDeletions,
        {
          'id': entryId,
          'user_id': u,
          'col': 'meal_entries',
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return u;
    });
    if (ownerId != null) {
      _down(ownerId, 'meal_entries', entryId);
    }
  }

  Map<String, Object?> _comboRow(MealCombo c) {
    final m = c.toMap();
    return {
      'id': c.id,
      'user_id': c.userId,
      'name': c.name,
      'items_json': jsonEncode(m['items']),
    };
  }

  Future<int> _putCombo(
    MealCombo c, {
    ConflictAlgorithm a = ConflictAlgorithm.replace,
    bool synced = false,
  }) async {
    await _clearTombstone('meal_combos', c.id);
    return _db.insert(
      NutritionTables.tableMealCombos,
      withSyncMeta(_comboRow(c), synced: synced),
      conflictAlgorithm: a,
    );
  }

  @override
  Future<List<MealCombo>> combos(String userId) async {
    final rows = await _db.query(
      NutritionTables.tableMealCombos,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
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
    _up(
      combo.userId,
      'meal_combos',
      combo.id,
      combo.toMap(),
      onSynced: () => _db.update(
        NutritionTables.tableMealCombos,
        {kColSynced: 1},
        where: 'id = ?',
        whereArgs: [combo.id],
      ),
    );
  }

  @override
  Future<void> deleteCombo(String comboId) async {
    final ownerId = await _db.transaction<String?>((txn) async {
      final rows = await txn.query(
        NutritionTables.tableMealCombos,
        columns: ['user_id'],
        where: 'id = ?',
        whereArgs: [comboId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final u = rows.first['user_id'] as String;
      await txn.delete(
        NutritionTables.tableMealCombos,
        where: 'id = ? AND user_id = ?',
        whereArgs: [comboId, u],
      );
      await txn.insert(
        NutritionTables.tableDeletions,
        {
          'id': comboId,
          'user_id': u,
          'col': 'meal_combos',
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return u;
    });
    if (ownerId != null) {
      _down(ownerId, 'meal_combos', comboId);
    }
  }

  @override
  Future<int> waterMl(String userId, DateTime day) async {
    final rows = await _db.query(
      NutritionTables.tableWaterLogs,
      columns: ['ml'],
      where: 'user_id = ? AND day_key = ?',
      whereArgs: [userId, _day(day)],
    );
    return rows.isEmpty ? 0 : rows.first['ml'] as int;
  }

  Future<void> _putWater(
    String userId,
    String dayKey,
    int ml, {
    bool synced = false,
  }) =>
      _db.insert(
        NutritionTables.tableWaterLogs,
        withSyncMeta({'user_id': userId, 'day_key': dayKey, 'ml': ml}, synced: synced),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<void> setWaterMl(String userId, DateTime day, int ml) async {
    final dayKey = _day(day);
    await _putWater(userId, dayKey, ml);
    _up(
      userId,
      'water_logs',
      dayKey,
      {'user_id': userId, 'day_key': dayKey, 'ml': ml},
      onSynced: () => _db.update(
        NutritionTables.tableWaterLogs,
        {kColSynced: 1},
        where: 'user_id = ? AND day_key = ?',
        whereArgs: [userId, dayKey],
      ),
    );
  }

  @override
  Future<Map<DateTime, int>> allWater(String userId) async {
    final rows = await _db.query(
      NutritionTables.tableWaterLogs,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return {
      for (final r in rows)
        () {
          final p = (r['day_key'] as String).split('-').map(int.parse).toList();
          return DateTime(p[0], p[1], p[2]);
        }(): r['ml'] as int,
    };
  }

  @override
  Future<int?> waterCupMl(String userId) async =>
      int.tryParse(_kv['$_cupKey$userId'] ?? '');

  @override
  Future<void> setWaterCupMl(String userId, int ml) =>
      set('$_cupKey$userId', '$ml');

  /// Đẩy bù toàn bộ bản ghi dinh dưỡng/nước có `synced = 0` và các lệnh xóa
  /// trong bảng tombstone `nutrition_deletions` khi có mạng lại.
  Future<int> syncPending(String userId) async {
    final cloud = _cloud;
    if (cloud == null) return 0;
    var count = 0;

    final foods = await _db.query(
      NutritionTables.tableFoodItems,
      where: 'user_id = ? AND $kColSynced = 0',
      whereArgs: [userId],
    );
    for (final row in foods) {
      try {
        final item = FoodItem.fromMap(row);
        await cloud.put(userId, 'food_items', item.id, item.toMap());
        await _db.update(
          NutritionTables.tableFoodItems,
          {kColSynced: 1},
          where: 'id = ? AND user_id = ?',
          whereArgs: [item.id, userId],
        );
        count++;
      } catch (_) {}
    }

    final meals = await _db.query(
      NutritionTables.tableMealEntries,
      where: 'user_id = ? AND $kColSynced = 0',
      whereArgs: [userId],
    );
    for (final row in meals) {
      try {
        final entry = MealEntry.fromMap(row);
        await cloud.put(userId, 'meal_entries', entry.id, entry.toCloudMap());
        await _db.update(
          NutritionTables.tableMealEntries,
          {kColSynced: 1},
          where: 'id = ? AND user_id = ?',
          whereArgs: [entry.id, userId],
        );
        count++;
      } catch (_) {}
    }

    final comboRows = await _db.query(
      NutritionTables.tableMealCombos,
      where: 'user_id = ? AND $kColSynced = 0',
      whereArgs: [userId],
    );
    for (final row in comboRows) {
      try {
        final combo = MealCombo.fromMap({
          'id': row['id'],
          'user_id': row['user_id'],
          'name': row['name'],
          'items': jsonDecode(row['items_json'] as String),
        });
        await cloud.put(userId, 'meal_combos', combo.id, combo.toMap());
        await _db.update(
          NutritionTables.tableMealCombos,
          {kColSynced: 1},
          where: 'id = ? AND user_id = ?',
          whereArgs: [combo.id, userId],
        );
        count++;
      } catch (_) {}
    }

    final waterRows = await _db.query(
      NutritionTables.tableWaterLogs,
      where: 'user_id = ? AND $kColSynced = 0',
      whereArgs: [userId],
    );
    for (final row in waterRows) {
      try {
        final dayKey = row['day_key'] as String;
        final ml = (row['ml'] as num).toInt();
        await cloud.put(
          userId,
          'water_logs',
          dayKey,
          {'user_id': userId, 'day_key': dayKey, 'ml': ml},
        );
        await _db.update(
          NutritionTables.tableWaterLogs,
          {kColSynced: 1},
          where: 'user_id = ? AND day_key = ?',
          whereArgs: [userId, dayKey],
        );
        count++;
      } catch (_) {}
    }

    final kvRows = await _db.query(
      NutritionTables.tableKv,
      where: '$kColSynced = 0',
    );
    for (final row in kvRows) {
      final k = row['k'] as String;
      final u = _kvUser.firstMatch(k)?.group(1);
      if (u != userId) continue;
      try {
        await cloud.put(userId, 'nutrition_kv', k, {'v': row['v'] as String});
        await _db.update(
          NutritionTables.tableKv,
          {kColSynced: 1},
          where: 'k = ?',
          whereArgs: [k],
        );
        count++;
      } catch (_) {}
    }

    final deletions = await _db.query(
      NutritionTables.tableDeletions,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    for (final row in deletions) {
      try {
        final id = row['id'] as String;
        final col = row['col'] as String;
        await cloud.remove(userId, col, id);
        await _clearTombstone(col, id);
        count++;
      } catch (_) {}
    }

    return count;
  }

  // ---- khôi phục từ mây (máy mới / cài lại app / nút "Khôi phục") ----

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
          if ((await _db.query(t, where: 'user_id = ?', whereArgs: [userId], limit: 1))
              .isNotEmpty) {
            return false;
          }
        }
      }
      final tombstoneRows = await _db.query(
        NutritionTables.tableDeletions,
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      final pendingDeleted = {
        for (final r in tombstoneRows) '${r['col']}:${r['id']}',
      };

      final data = await cloud.pull(userId);
      var any = false;
      for (final d in (data['food_items'] ?? {}).values) {
        final item = FoodItem.fromMap(d);
        if (pendingDeleted.contains('food_items:${item.id}')) continue;
        if (await _putFood(
              item,
              userId: userId,
              c: ConflictAlgorithm.ignore,
              synced: true,
            ) >
            0) {
          any = true;
        }
      }
      for (final d in (data['meal_entries'] ?? {}).values) {
        final entry = MealEntry.fromMap({...d, 'photo_path': null});
        if (pendingDeleted.contains('meal_entries:${entry.id}')) continue;
        if (await _putMeal(entry, c: ConflictAlgorithm.ignore, synced: true) > 0) {
          any = true;
        }
      }
      for (final d in (data['meal_combos'] ?? {}).values) {
        final combo = MealCombo.fromMap(d);
        if (pendingDeleted.contains('meal_combos:${combo.id}')) continue;
        if (await _putCombo(combo, a: ConflictAlgorithm.ignore, synced: true) > 0) {
          any = true;
        }
      }
      for (final e in (data['water_logs'] ?? {}).entries) {
        final ml = (e.value['ml'] as num).toInt();
        if (force || await waterMl(userId, _parse(e.key)) == 0) {
          await _putWater(userId, e.key, ml, synced: true);
          any = true;
        }
      }
      for (final e in (data['nutrition_kv'] ?? {}).entries) {
        if (pendingDeleted.contains('nutrition_kv:${e.key}')) continue;
        final v = e.value['v'];
        if (v is String && (force ? !_kv.containsKey(e.key) : true)) {
          await _putKv(e.key, v, synced: true);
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
      final i = e.key.lastIndexOf('|');
      if (i > 0) {
        await _putWater(e.key.substring(0, i), e.key.substring(i + 1), (e.value as num).toInt());
      }
    }
    for (final e in map('hf_water_cup_v1').entries) {
      await _putKv('$_cupKey${e.key}', '${(e.value as num).toInt()}');
    }
    const moved = {'hf_meals_v1', 'hf_combos_v1', 'hf_water_v1', 'hf_water_cup_v1'};
    for (final k in prefs.getKeys()) {
      final v = prefs.get(k);
      if (k.startsWith('hf_') && !moved.contains(k) && v is String) await _putKv(k, v);
    }
    await _putKv(_migratedKey, '1', synced: true);
  }
}
