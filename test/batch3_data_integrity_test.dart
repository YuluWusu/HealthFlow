import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/db/db_conventions.dart';
import 'package:healthcare/data/db/tables/nutrition_tables.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/health_store.dart';
import 'package:healthcare/data/nutrition_cloud.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/nutrition_store.dart';
import 'package:healthcare/data/sqflite_account_store.dart';
import 'package:healthcare/data/sqflite_health_store.dart';
import 'package:healthcare/data/sqflite_nutrition_store.dart';
import 'package:healthcare/data/step_accumulator.dart';
import 'package:healthcare/data/step_tracker.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/services/open_food_facts_service.dart';
import 'package:healthcare/services/smart_health_cadence_service.dart';

class _FakeNutritionCloud implements NutritionCloud {
  final List<String> puts = [];
  final List<String> removes = [];

  @override
  Future<void> put(
    String userId,
    String col,
    String id,
    Map<String, Object?> data,
  ) async {
    puts.add('$userId/$col/$id');
  }

  @override
  Future<void> remove(String userId, String col, String id) async {
    removes.add('$userId/$col/$id');
  }

  @override
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(
    String userId,
  ) async =>
      {for (final c in NutritionCloud.cols) c: {}};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
    LocalBarcodeStore.kv = null;
  });

  group('SQLite migration v4 -> v5 & food_items isolation', () {
    test('nâng cấp từ v4 giữ nguyên dữ liệu seed & món ăn hiện có và tạo đủ index', () async {
      final v4Db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, v) async {
            // Tạo bảng food_items kiểu cũ (chưa có cột user_id).
            await db.execute('''
              CREATE TABLE food_items (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                category TEXT NOT NULL,
                calories INTEGER NOT NULL,
                protein REAL NOT NULL,
                carbs REAL NOT NULL,
                fat REAL NOT NULL,
                serving_label TEXT NOT NULL DEFAULT '1 phần',
                sugar REAL NOT NULL DEFAULT 0,
                sodium REAL NOT NULL DEFAULT 0,
                fiber REAL NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL,
                synced INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.insert('food_items', {
              'id': 'seed_pho',
              'name': 'Phở bò',
              'category': 'viet',
              'calories': 450,
              'protein': 25.0,
              'carbs': 55.0,
              'fat': 12.0,
              'serving_label': '1 tô',
              'sugar': 2.0,
              'sodium': 900.0,
              'fiber': 1.5,
              'updated_at': 1000,
              'synced': 2,
            });
          },
        ),
      );

      // Giả lập upgrade v4 -> v5 giống khi người dùng cập nhật app.
      await AppDatabase.upgradeTables(v4Db, 4, kDbVersion);
      // Chạy lại lần 2 để xác nhận idempotent.
      await AppDatabase.upgradeTables(v4Db, 4, kDbVersion);

      expect(kDbVersion, 5);
      final cols = await v4Db.rawQuery('PRAGMA table_info(${NutritionTables.tableFoodItems})');
      expect(cols.any((c) => c['name'] == 'user_id'), isTrue);

      final rows = await v4Db.query(NutritionTables.tableFoodItems);
      expect(rows, hasLength(1));
      expect(rows.first['id'], 'seed_pho');
      expect(rows.first['user_id'], '');
      expect(rows.first['synced'], 2);

      final idxRows = await v4Db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index'",
      );
      final idxNames = idxRows.map((r) => r['name'] as String).toSet();
      expect(idxNames, contains('idx_health_metrics_user_type_time'));
      expect(idxNames, contains('idx_food_items_user'));
      expect(idxNames, contains('idx_meal_combos_user'));

      await v4Db.close();
    });

    test('syncPending(userB) không đẩy món tự tạo của userA hay món seed', () async {
      final db = await AppDatabase.instance.openCustom(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final cloud = _FakeNutritionCloud();
      final store = await SqfliteNutritionStore.open(db, cloud: cloud);

      const userA = 'user_a';
      const userB = 'user_b';
      const foodA = FoodItem(
        id: 'custom_a_1',
        name: 'Ức gà sốt tiêu user A',
        category: FoodCategory.vietnamese,
        calories: 320,
        protein: 40,
        carbs: 10,
        fat: 8,
        servingLabel: '1 phần',
      );
      const foodB = FoodItem(
        id: 'custom_b_1',
        name: 'Yến mạch chuối user B',
        category: FoodCategory.asian,
        calories: 280,
        protein: 12,
        carbs: 48,
        fat: 5,
        servingLabel: '1 tô',
      );

      // Chèn trực tiếp bản ghi synced = 0 vào SQLite để mô phỏng offline.
      await db.insert(
        NutritionTables.tableFoodItems,
        withSyncMeta({...foodA.toMap(), 'user_id': userA}, synced: false),
      );
      await db.insert(
        NutritionTables.tableFoodItems,
        withSyncMeta({...foodB.toMap(), 'user_id': userB}, synced: false),
      );
      // Thêm một món seed synced = 0 giả định để xác nhận vẫn bị bỏ qua.
      await db.insert(
        NutritionTables.tableFoodItems,
        withSyncMeta({
          'id': 'legacy_seed_unsynced',
          'user_id': '',
          'name': 'Món seed chung',
          'category': 'viet',
          'calories': 200,
          'protein': 5.0,
          'carbs': 30.0,
          'fat': 4.0,
          'serving_label': '1 phần',
          'sugar': 0.0,
          'sodium': 0.0,
          'fiber': 0.0,
        }, synced: false),
      );

      final pushedB = await store.syncPending(userB);
      expect(pushedB, 1);
      expect(cloud.puts, ['user_b/food_items/custom_b_1']);

      // userB không thể xóa món của userA.
      await store.deleteFoodItem('custom_a_1', userId: userB);
      final stillThere = await db.query(
        NutritionTables.tableFoodItems,
        where: 'id = ?',
        whereArgs: ['custom_a_1'],
      );
      expect(stillThere, hasLength(1));

      await AppDatabase.instance.close();
    });
  });

  group('StepTracker & Weight sync integrity', () {
    test('StepTracker(prefs) giữ nguyên số bước, mục tiêu & trạng thái công tắc sau restart', () async {
      final todayKey = StepAccumulator.dayKeyOf(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'steps_day_u1': todayKey,
        'steps_today_u1': 3450,
        'steps_goal_u1': 10000,
        'steps_auto_sensor_u1': false,
      });
      final prefs = await SharedPreferences.getInstance();
      final health = HealthRepository(store: InMemoryHealthStore());
      final tracker = StepTracker(prefs: prefs);

      await tracker.start(userId: 'u1', health: health);
      expect(tracker.todaySteps, 3450);
      expect(tracker.goal, 10000);
      expect(tracker.autoSensorEnabled, isFalse);
      expect(tracker.status, StepTrackerStatus.pausedByUser);
      tracker.dispose();
    });

    test('updateProfile(syncToHealthStore: false) không tạo bản ghi cân nặng trùng lặp', () async {
      final db = await AppDatabase.instance.openCustom(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final healthStore = SqfliteHealthStore(db);
      final auth = AuthRepository(
        accountStore: SqfliteAccountStore(db),
        healthStore: healthStore,
      );
      await auth.register(
        email: 'weight_test@healthflow.vn',
        password: 'Password123!',
        confirmPassword: 'Password123!',
        fullName: 'Người Dùng Test',
      );
      await auth.login(
        email: 'weight_test@healthflow.vn',
        password: 'Password123!',
      );
      await auth.updateProfile(heightCm: 170, weightKg: 65);
      final uid = auth.currentUser!.id;
      final before = (await healthStore.byUser(uid))
          .where((m) => m.type == HealthMetricType.weight)
          .length;

      await auth.updateProfile(weightKg: 66.5, syncToHealthStore: false);
      final after = (await healthStore.byUser(uid))
          .where((m) => m.type == HealthMetricType.weight)
          .length;

      expect(auth.currentUser!.weightKg, 66.5);
      expect(after, before);

      await AppDatabase.instance.close();
    });
  });

  group('Nutrition todaySummary vs selectedDay & Demo cleanup', () {
    test('chuyển ngày đang xem sang hôm qua không làm đổi todaySummary/todayWaterMl', () async {
      final store = InMemoryNutritionStore();
      final repo = NutritionRepository(store: store);
      await repo.loadCatalog();

      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1, 12, 0);
      const uid = 'u_summary';

      await store.insertEntry(MealEntry(
        id: 'm_today',
        userId: uid,
        foodId: 'f1',
        foodName: 'Cơm gà',
        slot: MealSlot.lunch,
        portion: 1,
        calories: 600,
        protein: 35,
        carbs: 65,
        fat: 18,
        eatenAt: now,
      ));
      await store.insertEntry(MealEntry(
        id: 'm_yest',
        userId: uid,
        foodId: 'f2',
        foodName: 'Phở sáng',
        slot: MealSlot.breakfast,
        portion: 1,
        calories: 350,
        protein: 20,
        carbs: 45,
        fat: 9,
        eatenAt: yesterday,
      ));
      await store.setWaterMl(uid, now, 1500);
      await store.setWaterMl(uid, yesterday, 400);

      await repo.loadDay(userId: uid, calorieGoal: 2000);
      expect(repo.summary.calories, 600);
      expect(repo.todaySummary.calories, 600);
      expect(repo.todayWaterMl, 1500);

      await repo.selectDay(DateTime(now.year, now.month, now.day - 1));
      expect(repo.summary.calories, 350);
      expect(repo.waterMl, 400);
      expect(repo.todaySummary.calories, 600);
      expect(repo.todayWaterMl, 1500);
    });

    test('HealthRepository nhận diện và xóa cả demo_ lẫn demo-', () async {
      final repo = HealthRepository(store: InMemoryHealthStore());
      final now = DateTime.now();
      await repo.addAll([
        HealthMetric(
          id: 'demo_weight_1',
          userId: 'u_demo',
          type: HealthMetricType.weight,
          value: 70,
          recordedAt: now,
        ),
        HealthMetric(
          id: 'demo-hr-1',
          userId: 'u_demo',
          type: HealthMetricType.heartRate,
          value: 72,
          recordedAt: now,
        ),
        HealthMetric(
          id: 'real_sleep_1',
          userId: 'u_demo',
          type: HealthMetricType.sleep,
          value: 7.5,
          recordedAt: now,
        ),
      ]);

      expect(repo.hasDemoData, isTrue);
      final removed = await repo.removeDemo('u_demo');
      expect(removed, 2);
      expect(repo.hasDemoData, isFalse);
      expect(repo.metrics.map((m) => m.id).toList(), ['real_sleep_1']);
    });
  });

  group('SharedPreferences user isolation', () {
    test('LocalBarcodeStore & SmartHealthCadenceService cô lập theo userId và fallback khóa cũ', () async {
      SharedPreferences.setMockInitialValues({
        'smart_cadence_bed_hour': 22,
      });
      final prefs = await SharedPreferences.getInstance();
      final cadence = SmartHealthCadenceService.instance;

      await cadence.init(prefs, 'alice');
      expect(cadence.bedHour, 22); // fallback 1 lần từ khóa cũ

      await cadence.setSleepSchedule(
        bedHour: 23,
        bedMinute: 30,
        wakeHour: 6,
        wakeMinute: 0,
      );
      await cadence.setUser('bob');
      expect(cadence.bedHour, 22); // bob không thấy giờ ngủ 23h của alice

      const productA = BarcodeProduct(
        code: '893000123456',
        name: 'Sữa hạt A',
        brand: 'Brand A',
        servingGrams: 180,
        kcalPer100: 60,
        proteinPer100: 3,
        carbsPer100: 7,
        fatPer100: 2,
        fiberPer100: 1,
        sugarPer100: 3,
        sodiumMgPer100: 40,
      );
      await LocalBarcodeStore.save(productA, userId: 'alice');
      expect((await LocalBarcodeStore.find('893000123456', userId: 'alice'))?.name, 'Sữa hạt A');
      expect(await LocalBarcodeStore.find('893000123456', userId: 'bob'), isNull);
    });
  });
}
