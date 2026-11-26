import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/nutrition_cloud.dart';
import 'package:healthcare/data/sqflite_nutrition_store.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeCloud implements NutritionCloud {
  final docs = <String, Map<String, Map<String, Object?>>>{};

  @override
  Future<void> put(String u, String col, String id, Map<String, Object?> d) async =>
      (docs['$u/$col'] ??= {})[id] = {'id': id, ...d};

  @override
  Future<void> remove(String u, String col, String id) async => docs['$u/$col']?.remove(id);

  @override
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(String u) async => {
        for (final c in NutritionCloud.cols) c: docs['$u/$c'] ?? {},
      };
}

MealEntry _meal(String id, DateTime at) => MealEntry(
      id: id, userId: 'u1', foodId: 'f', foodName: 'Phở', slot: MealSlot.lunch,
      portion: 1, calories: 400, protein: 20, carbs: 50, fat: 10, eatenAt: at,
    );

Future<SqfliteNutritionStore> _open({SharedPreferences? legacy, NutritionCloud? cloud}) async =>
    SqfliteNutritionStore.open(
      await AppDatabase.instance.openCustom(factory: databaseFactoryFfi),
      legacy: legacy,
      cloud: cloud,
    );

void main() {
  sqfliteFfiInit();

  test('lưu/xóa món, nước, kv và đẩy lên mây', () async {
    final cloud = _FakeCloud();
    final s = await _open(cloud: cloud);
    final day = DateTime(2026, 11, 12, 8);
    await s.insertEntry(_meal('a', day));
    expect((await s.entriesByDay('u1', day)).single.id, 'a');
    expect(cloud.docs['u1/meal_entries']!.keys, ['a']);

    await s.setWaterMl('u1', day, 500);
    expect(await s.waterMl('u1', day), 500);
    await s.setWaterCupMl('u1', 300);
    expect(await s.waterCupMl('u1'), 300);
    await s.set('hf_fav_v1_u1', '["x"]');
    expect(cloud.docs['u1/nutrition_kv']!['hf_fav_v1_u1']!['v'], '["x"]');

    await s.deleteEntry('a');
    expect(await s.allEntries('u1'), isEmpty);
    expect(cloud.docs['u1/meal_entries'], isEmpty);
  });

  test('chuyển dữ liệu cũ từ shared_preferences', () async {
    final day = DateTime(2026, 11, 12, 8);
    SharedPreferences.setMockInitialValues({
      'hf_meals_v1': jsonEncode([_meal('old', day).toMap()]),
      'hf_water_v1': jsonEncode({'u1|2026-11-12': 750}),
      'hf_fav_v1_u1': '["y"]',
    });
    final s = await _open(legacy: await SharedPreferences.getInstance());
    expect((await s.allEntries('u1')).single.id, 'old');
    expect(await s.waterMl('u1', day), 750);
    expect(s.get('hf_fav_v1_u1'), '["y"]');
  });

  test('khôi phục từ mây khi máy trống', () async {
    final cloud = _FakeCloud();
    final day = DateTime(2026, 11, 12, 8);
    await (await _open(cloud: cloud)).insertEntry(_meal('a', day));
    // DB trong bộ nhớ của ffi dùng chung giữa các lần mở: xóa dữ liệu máy để giả lập máy mới.
    final db = await AppDatabase.instance.database;
    for (final t in ['meal_entries', 'meal_combos', 'water_logs', 'nutrition_kv']) {
      await db.delete(t);
    }
    final fresh = await _open(cloud: cloud);
    expect(await fresh.restoreFromCloud('u1'), isTrue);
    expect((await fresh.allEntries('u1')).single.id, 'a');
  });
}
