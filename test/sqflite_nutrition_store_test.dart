import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/nutrition_cloud.dart';
import 'package:healthcare/data/sqflite_nutrition_store.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeCloud implements NutritionCloud {
  bool offline = false;
  final docs = <String, Map<String, Map<String, Object?>>>{};

  @override
  Future<void> put(String u, String col, String id, Map<String, Object?> d) async {
    if (offline) throw Exception('offline');
    (docs['$u/$col'] ??= {})[id] = {'id': id, ...d};
  }

  @override
  Future<void> remove(String u, String col, String id) async {
    if (offline) throw Exception('offline');
    docs['$u/$col']?.remove(id);
  }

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

  test('bảng food_items đọc/ghi trực tiếp và hàng đợi tombstone nutrition_deletions xóa bù khi có mạng lại', () async {
    final cloud = _FakeCloud();
    final s = await _open(cloud: cloud);

    // 1. Bảng food_items được seed và ghi/đọc trực tiếp
    const customFood = FoodItem(
      id: 'custom-bun-bo-1',
      name: 'Bún bò Huế đặc biệt',
      category: FoodCategory.vietnamese,
      calories: 520,
      protein: 28,
      carbs: 62,
      fat: 16,
      servingLabel: '1 tô',
    );
    await s.saveFoodItem(customFood, userId: 'u1');
    final found = await s.findFood('custom-bun-bo-1');
    expect(found?.name, 'Bún bò Huế đặc biệt');
    expect(cloud.docs['u1/food_items']?['custom-bun-bo-1']?['name'], 'Bún bò Huế đặc biệt');

    final day = DateTime(2026, 11, 15, 12);
    await s.insertEntry(_meal('m-offline-del', day));
    expect(cloud.docs['u1/meal_entries']?.containsKey('m-offline-del'), isTrue);

    // 2. Mất mạng khi xóa món ăn & xóa bữa ăn -> ghi vào bảng tombstone nutrition_deletions
    cloud.offline = true;
    await s.deleteEntry('m-offline-del');
    await s.deleteFoodItem('custom-bun-bo-1', userId: 'u1');

    // Trên máy đã xóa ngay, trên mây chưa xóa vì đang offline
    expect(
      (await s.allEntries('u1')).any((e) => e.id == 'm-offline-del'),
      isFalse,
    );
    expect(cloud.docs['u1/meal_entries']?.containsKey('m-offline-del'), isTrue);
    expect(cloud.docs['u1/food_items']?.containsKey('custom-bun-bo-1'), isTrue);

    // 3. Có mạng lại -> syncPending tự đẩy lệnh xóa từ nutrition_deletions lên Firestore
    cloud.offline = false;
    final syncedCount = await s.syncPending('u1');
    expect(syncedCount, greaterThanOrEqualTo(2));
    expect(cloud.docs['u1/meal_entries']?.containsKey('m-offline-del'), isFalse);
    expect(cloud.docs['u1/food_items']?.containsKey('custom-bun-bo-1'), isFalse);
  });
}
