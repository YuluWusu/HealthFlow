import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_settings_store.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/health_store.dart';
import 'package:healthcare/data/nutrition_cloud.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/sqflite_account_store.dart';
import 'package:healthcare/data/sqflite_nutrition_store.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/models/nutrition_goals.dart';
import 'package:healthcare/models/user.dart';
import 'package:healthcare/services/firebase_bootstrap.dart';
import 'package:healthcare/services/sync_service.dart';
import 'package:healthcare/services/theme_service.dart';
import 'package:healthcare/utils/health_assessor.dart';

class _FakeNutritionCloud implements NutritionCloud {
  bool failNext = false;
  final Map<String, Map<String, Map<String, Object?>>> docs = {};

  @override
  Future<void> put(
    String userId,
    String col,
    String id,
    Map<String, Object?> data,
  ) async {
    if (failNext) throw Exception('offline');
    (docs['$userId/$col'] ??= {})[id] = {'id': id, ...data};
  }

  @override
  Future<void> remove(String userId, String col, String id) async {
    docs['$userId/$col']?.remove(id);
  }

  @override
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(
    String userId,
  ) async =>
      {
        for (final c in NutritionCloud.cols) c: docs['$userId/$c'] ?? {},
      };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late SqfliteAccountStore accountStore;
  late AppSettingsStore settingsStore;
  late SyncService syncService;

  setUp(() async {
    AuthRepository.simulatedLatency = Duration.zero;
    FirebaseBootstrap.resetForTest();
    db = await AppDatabase.instance.openCustom(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    accountStore = SqfliteAccountStore(db);
    settingsStore = AppSettingsStore(database: db);
    syncService = SyncService(database: db, settingsStore: settingsStore);
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  group('SQLite Foundation (AppDatabase v4)', () {
    test('tạo đủ tất cả bảng cho cả 4 module và cột v4 của users', () async {
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = rows.map((r) => r['name'] as String).toSet();

      expect(names, containsAll([
        'users',
        'app_settings',
        'sync_logs',
        'health_metrics',
        'health_metric_deletions',
        'workouts',
        'workout_logs',
        'food_items',
        'meal_entries',
        'meal_combos',
        'water_logs',
        'nutrition_kv',
      ]));

      final cols = await db.rawQuery('PRAGMA table_info(users)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      expect(
        colNames,
        containsAll([
          'display_name',
          'birth_date',
          'age',
          'activity_level',
          'avatar_base64',
        ]),
      );
    });
  });

  group('SqfliteAccountStore, Ngày sinh, Tên hiển thị & Chuẩn BMI Châu Á', () {
    test('seed tài khoản mẫu minhanh@gmail.com không trùng lặp', () async {
      await accountStore.ensureDemoSeeded();
      await accountStore.ensureDemoSeeded();

      final all = await accountStore.all();
      expect(all.length, 1);
      final demo = await accountStore.findByEmail('MINHANH@GMAIL.COM');
      expect(demo, isNotNull);
      expect(demo!.fullName, 'Minh Anh');
      expect(demo.onboardingDone, isTrue);
    });

    test('tách riêng displayName và fullName, tính tuổi tự động từ birthDate',
        () async {
      final now = DateTime.now();
      final dob = DateTime(now.year - 23, 1, 1); // Đã qua sinh nhật -> đúng 23 tuổi
      final user = User(
        id: 'u-sql-1',
        fullName: 'Lê Hoàng Nam',
        displayName: 'Hoàng Nam',
        email: 'hoang@gmail.com',
        passwordHash: hashPassword('123456', 'hoang@gmail.com'),
        heightCm: 165,
        weightKg: 64, // BMI ~ 23.5 -> Thừa cân theo WHO Châu Á
        birthDate: dob,
        activityLevel: 'moderate',
        avatarBase64: 'ZmFrZV9iYXNlNjQ=',
        createdAt: DateTime(2026, 11, 22),
      );
      expect(user.effectiveDisplayName, 'Hoàng Nam');
      expect(user.fullName, 'Lê Hoàng Nam');
      expect(user.age, 23);
      expect(user.bmiLabel, HealthAssessor.bmi(user.bmi).label);
      expect(user.bmiLabel, 'Thừa cân');

      await accountStore.insert(user);
      final loaded = await accountStore.findById('u-sql-1');
      expect(loaded?.effectiveDisplayName, 'Hoàng Nam');
      expect(loaded?.fullName, 'Lê Hoàng Nam');
      expect(loaded?.birthDate, dob);
      expect(loaded?.age, 23);
      expect(loaded?.activityLevel, 'moderate');

      final calLight = suggestedCalorieGoal(
        mode: DietMode.maintain,
        weightKg: 64,
        heightCm: 165,
        gender: 'male',
        age: loaded!.age,
        activityMultiplier: 1.2,
      );
      final calActive = suggestedCalorieGoal(
        mode: DietMode.maintain,
        weightKg: 64,
        heightCm: 165,
        gender: 'male',
        age: loaded.age,
        activityMultiplier: 1.725,
      );
      expect(calActive, greaterThan(calLight));
    });
  });

  group('AppSettingsStore & ThemeService', () {
    test('lưu và đọc bool/string, xuất map và nạp lại', () async {
      await settingsStore.setBool(AppSettingsStore.keySoundEnabled, false);
      await settingsStore.setString(
        'meal_reminder_breakfast',
        '1|7|30',
        userId: 'u1',
      );

      expect(
        await settingsStore.getBool(AppSettingsStore.keySoundEnabled),
        isFalse,
      );
      final all = await settingsStore.getAllForUser('u1');
      expect(all['sound_enabled'], '0');
      expect(all['meal_reminder_breakfast'], '1|7|30');

      await settingsStore.applyMap({'theme': 'light'}, userId: 'u1');
      expect(await settingsStore.getString('theme', userId: 'u1'), 'light');

      await ThemeService.instance.setMode(ThemeMode.dark);
      await ThemeService.instance.init();
      expect(ThemeService.instance.mode, ThemeMode.dark);
    });
  });

  group('AuthRepository (Đăng ký -> Đăng nhập -> Onboarding, Đổi tên hiển thị, Quên MK)',
      () {
    test('đăng ký xong chưa tự đăng nhập; đăng nhập lần đầu mới vào onboarding',
        () async {
      final healthStore = InMemoryHealthStore();
      final auth = AuthRepository(
        accountStore: accountStore,
        healthStore: healthStore,
        syncService: syncService,
      );

      final created = await auth.register(
        fullName: 'Phạm Hoàng Long',
        displayName: 'Long',
        email: 'long@gmail.com',
        password: 'password123',
        confirmPassword: 'password123',
      );
      expect(auth.isLoggedIn, isFalse);
      expect(await healthStore.byUser(created.id), isEmpty);

      // Người dùng đăng nhập từ LoginScreen -> vào Onboarding
      await auth.login(email: 'long@gmail.com', password: 'password123');
      expect(auth.isLoggedIn, isTrue);
      expect(auth.needsOnboarding, isTrue);
      expect(auth.currentUser?.effectiveDisplayName, 'Long');
      expect(auth.currentUser?.fullName, 'Phạm Hoàng Long');

      // Đổi tên hiển thị không ghi đè họ và tên
      await auth.updateProfile(displayName: 'Hoàng Long');
      expect(auth.currentUser?.effectiveDisplayName, 'Hoàng Long');
      expect(auth.currentUser?.fullName, 'Phạm Hoàng Long');

      await auth.updateProfile(
        weightKg: 58.0,
        heightCm: 170,
        birthDate: DateTime(2003, 6, 15),
        activityLevel: 'moderate',
        dailyCalorieGoal: 2100,
        recordWeightMetric: true,
      );
      // Chặn calo quá thấp (10 kcal) hoặc quá cao (100000 kcal)
      expect(
        () => auth.updateProfile(dailyCalorieGoal: 10),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => auth.updateProfile(dailyCalorieGoal: 100000),
        throwsA(isA<AuthException>()),
      );
      await auth.completeOnboarding();
      expect(auth.needsOnboarding, isFalse);

      // Lần đăng nhập sau vào thẳng trang chủ, không hỏi lại onboarding
      final auth2 = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );
      await auth2.login(email: 'long@gmail.com', password: 'password123');
      expect(auth2.currentUser?.id, created.id);
      expect(auth2.needsOnboarding, isFalse);
    });

    test('quên mật khẩu xác minh đúng email đã tạo rồi mới cho đổi mật khẩu',
        () async {
      final auth = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );
      await accountStore.ensureDemoSeeded();

      // Email chưa đăng ký -> từ chối
      expect(
        () => auth.verifyRegisteredEmail('chuadangky@gmail.com'),
        throwsA(isA<AuthException>()),
      );

      // Email đã đăng ký -> xác minh thành công và cho đặt mật khẩu mới
      final verified =
          await auth.verifyRegisteredEmail(InMemoryAccountStore.demoEmail);
      expect(verified.email, InMemoryAccountStore.demoEmail);

      await auth.resetPasswordForVerifiedEmail(
        email: InMemoryAccountStore.demoEmail,
        newPassword: 'newpass999',
        confirmPassword: 'newpass999',
      );

      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: 'newpass999',
      );
      expect(auth.isLoggedIn, isTrue);
    });

    test('đăng nhập Google ở chế độ dùng thử và xóa tài khoản', () async {
      final auth = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );

      final googleUser = await auth.signInWithGoogle(
        demoEmail: 'leader.google@gmail.com',
        demoName: 'Nhóm Trưởng',
      );
      expect(googleUser.authProvider, 'google');
      expect(auth.isLoggedIn, isTrue);
      expect(auth.needsOnboarding, isTrue);

      await auth.deleteCurrentAccount();
      expect(auth.isLoggedIn, isFalse);
      expect(await accountStore.findByEmail('leader.google@gmail.com'), isNull);
    });
  });

  group('Món tự tạo (Custom Foods), Ước lượng Calo & Offline Sync Queue', () {
    test('tạo món 0 kcal (Coca Zero), món tự nấu 500 kcal và ước lượng thông minh',
        () async {
      final cloud = _FakeNutritionCloud();
      final store = await SqfliteNutritionStore.open(db, cloud: cloud);
      final repo = NutritionRepository(store: store, kv: store);
      await repo.loadCatalog();
      await repo.loadDay(userId: 'u1', calorieGoal: 2000);

      final cocaZero = await repo.saveCustomFood(
        userId: 'u1',
        name: 'Coca Zero',
        category: FoodCategory.drink,
        calories: 0,
        servingLabel: '1 lon 330ml',
      );
      expect(cocaZero.calories, 0);
      expect(repo.search(keyword: 'coca zero').single.id, cocaZero.id);

      final pho = await repo.saveCustomFood(
        userId: 'u1',
        name: 'Phở bò tự nấu',
        category: FoodCategory.vietnamese,
        calories: 500,
        servingLabel: '1 tô',
      );
      expect(pho.protein, greaterThan(0));
      expect(pho.carbs, greaterThan(0));
      expect(pho.fat, greaterThan(0));

      final zeroEst = repo.estimateCustomFood(
        name: 'Pepsi Zero không đường',
        category: FoodCategory.drink,
      );
      expect(zeroEst.calories, 0);

      final mealEst = repo.estimateCustomFood(
        name: 'Cơm sườn tự nấu',
        category: FoodCategory.vietnamese,
        portionSize: 'large',
      );
      expect(mealEst.calories, greaterThan(350));

      cloud.failNext = true;
      await repo.addFood(
        userId: 'u1',
        food: pho,
        slot: MealSlot.lunch,
        calorieGoal: 2000,
      );
      expect(cloud.docs['u1/meal_entries'] ?? {}, isEmpty);

      cloud.failNext = false;
      final synced = await repo.syncPending('u1');
      expect(synced, greaterThanOrEqualTo(1));
      expect(cloud.docs['u1/meal_entries'], isNotEmpty);
    });
  });

  group('SyncService câu chữ thân thiện người dùng', () {
    test('sao lưu không hiển thị thuật ngữ thô SQLite / healthflow.db', () async {
      await accountStore.ensureDemoSeeded();
      final demo =
          (await accountStore.findByEmail(InMemoryAccountStore.demoEmail))!;
      await settingsStore.setBool(AppSettingsStore.keySoundEnabled, true);

      final result = await syncService.syncAllForUser(
        demo,
        accountStore: accountStore,
      );

      expect(result.success, isTrue);
      expect(result.message.toLowerCase(), isNot(contains('sqlite')));
      expect(result.message.toLowerCase(), isNot(contains('healthflow.db')));

      final logs = await syncService.recentLogs(demo.id);
      expect(logs, isNotEmpty);
      expect(logs.first.action, 'backup');
    });
  });
}
