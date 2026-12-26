import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/db/tables/core_tables.dart';
import 'package:healthcare/data/db/tables/health_tables.dart';
import 'package:healthcare/data/db/tables/nutrition_tables.dart';
import 'package:healthcare/data/db/tables/workout_tables.dart';
import 'package:healthcare/data/sqflite_account_store.dart';
import 'package:healthcare/models/user.dart';

void main() {
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  group('Batch 2 — Security & Auth Lifecycle', () {
    test('C-2: signInWithGoogle demoEmail không được chiếm tài khoản mật khẩu đã tồn tại',
        () async {
      final store = InMemoryAccountStore();
      final auth = AuthRepository(accountStore: store);

      await auth.register(
        fullName: 'Người Dùng Thật',
        email: 'victim@gmail.com',
        password: 'strongPassword1',
        confirmPassword: 'strongPassword1',
      );

      expect(
        () => auth.signInWithGoogle(
          demoEmail: 'victim@gmail.com',
          demoName: 'Attacker',
        ),
        throwsA(isA<AuthException>()),
      );
      expect(auth.isLoggedIn, isFalse);
    });

    test('C-3: Quên mật khẩu offline bị chặn (không sinh OTP cục bộ)', () async {
      final store = InMemoryAccountStore();
      final auth = AuthRepository(accountStore: store);
      await auth.register(
        fullName: 'Offline User',
        email: 'offline@gmail.com',
        password: 'password123',
        confirmPassword: 'password123',
      );

      expect(
        () => auth.sendPasswordResetLink('offline@gmail.com'),
        throwsA(isA<AuthException>()),
      );
    });

    test('M-2: purgeUserData & deleteCurrentAccount xóa sạch dữ liệu user, giữ nguyên user khác',
        () async {
      final db = await AppDatabase.instance.openCustom(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(() async {
        await AppDatabase.instance.close();
      });

      final accountStore = SqfliteAccountStore(db);
      final userA = User(
        id: 'user-a',
        fullName: 'User A',
        email: 'usera@gmail.com',
        passwordHash: hashPassword('pass1234', 'usera@gmail.com'),
        onboardingDone: true,
        authProvider: 'password',
        createdAt: DateTime(2026, 1, 1),
      );
      final userB = User(
        id: 'user-b',
        fullName: 'User B',
        email: 'userb@gmail.com',
        passwordHash: hashPassword('pass1234', 'userb@gmail.com'),
        onboardingDone: true,
        authProvider: 'password',
        createdAt: DateTime(2026, 1, 1),
      );
      await accountStore.insert(userA);
      await accountStore.insert(userB);

      const now = 1767225600000;
      await db.insert(CoreTables.tableAppSettings, {
        'user_id': 'user-a',
        'setting_key': 'interactive_tour_status_v1',
        'setting_value': 'done',
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(HealthTables.tableHealthMetrics, {
        'id': 'hm-a',
        'user_id': 'user-a',
        'type': 'weight',
        'value': 65.0,
        'recorded_at': now,
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(HealthTables.tableHealthMetrics, {
        'id': 'hm-b',
        'user_id': 'user-b',
        'type': 'weight',
        'value': 70.0,
        'recorded_at': now,
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(NutritionTables.tableMealEntries, {
        'id': 'meal-a',
        'user_id': 'user-a',
        'food_id': 'vn-001',
        'food_name': 'Phở bò',
        'slot': 'breakfast',
        'portion': 1.0,
        'calories': 450,
        'protein': 24.0,
        'carbs': 55.0,
        'fat': 14.0,
        'eaten_at': now,
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(NutritionTables.tableWaterLogs, {
        'user_id': 'user-a',
        'day_key': '2026-12-22',
        'ml': 1500,
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(NutritionTables.tableKv, {
        'k': 'hf_water_goal_v1_user-a',
        'v': '2200',
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(NutritionTables.tableKv, {
        'k': 'hf_water_goal_v1_user-b',
        'v': '2000',
        'updated_at': now,
        'synced': 0,
      });
      await db.insert(WorkoutTables.tableWorkoutLogs, {
        'id': 'wl-a',
        'user_id': 'user-a',
        'workout_id': 'w1',
        'workout_name': 'Push-up',
        'minutes': 20,
        'calories_burned': 160,
        'completed_at': now,
        'updated_at': now,
        'synced': 0,
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_complete_user-a', true);
      await prefs.setInt('steps_today_user-a', 4500);
      await prefs.setInt('steps_today_user-b', 3200);

      final auth = AuthRepository(accountStore: accountStore);
      await auth.login(email: 'usera@gmail.com', password: 'pass1234');
      await auth.deleteCurrentAccount(confirmPassword: 'pass1234');

      expect(await accountStore.findById('user-a'), isNull);
      expect(await accountStore.findById('user-b'), isNotNull);

      expect(
        await db.query(HealthTables.tableHealthMetrics,
            where: 'user_id = ?', whereArgs: ['user-a']),
        isEmpty,
      );
      expect(
        await db.query(HealthTables.tableHealthMetrics,
            where: 'user_id = ?', whereArgs: ['user-b']),
        hasLength(1),
      );
      expect(
        await db.query(NutritionTables.tableMealEntries,
            where: 'user_id = ?', whereArgs: ['user-a']),
        isEmpty,
      );
      expect(
        await db.query(NutritionTables.tableWaterLogs,
            where: 'user_id = ?', whereArgs: ['user-a']),
        isEmpty,
      );
      expect(
        await db.query(NutritionTables.tableKv,
            where: 'k = ?', whereArgs: ['hf_water_goal_v1_user-a']),
        isEmpty,
      );
      expect(
        await db.query(NutritionTables.tableKv,
            where: 'k = ?', whereArgs: ['hf_water_goal_v1_user-b']),
        hasLength(1),
      );
      expect(
        await db.query(WorkoutTables.tableWorkoutLogs,
            where: 'user_id = ?', whereArgs: ['user-a']),
        isEmpty,
      );

      expect(prefs.getBool('onboarding_complete_user-a'), isNull);
      expect(prefs.getInt('steps_today_user-a'), isNull);
      expect(prefs.getInt('steps_today_user-b'), 3200);
    });
  });
}
