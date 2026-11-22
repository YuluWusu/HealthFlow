import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_settings_store.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/sqflite_account_store.dart';
import 'package:healthcare/models/user.dart';
import 'package:healthcare/services/firebase_bootstrap.dart';
import 'package:healthcare/services/sync_service.dart';

void main() {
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

  group('SQLite Foundation (AppDatabase)', () {
    test('tạo đủ tất cả bảng cho cả 4 module', () async {
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = rows.map((r) => r['name'] as String).toSet();

      expect(names, containsAll([
        'users',
        'app_settings',
        'sync_logs',
        'health_metrics',
        'workouts',
        'workout_logs',
        'food_items',
        'meal_entries',
        'meal_combos',
        'water_logs',
      ]));
    });
  });

  group('SqfliteAccountStore', () {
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

    test('insert, update, markSynced và delete hoạt động đúng', () async {
      final user = User(
        id: 'u-sql-1',
        fullName: 'Lê Hoàng',
        email: 'hoang@gmail.com',
        passwordHash: hashPassword('123456', 'hoang@gmail.com'),
        createdAt: DateTime(2026, 11, 22),
      );
      await accountStore.insert(user);
      expect((await accountStore.unsynced()).length, 1);

      await accountStore.update(user.copyWith(
        fullName: 'Lê Hoàng Updated',
        onboardingDone: true,
      ));
      final loaded = await accountStore.findById('u-sql-1');
      expect(loaded?.fullName, 'Lê Hoàng Updated');
      expect(loaded?.onboardingDone, isTrue);

      await accountStore.markSynced('u-sql-1');
      expect(await accountStore.unsynced(), isEmpty);

      await accountStore.delete('u-sql-1');
      expect(await accountStore.findById('u-sql-1'), isNull);
    });
  });

  group('AppSettingsStore (SQLite app_settings)', () {
    test('lưu và đọc bool/string, xuất map và nạp lại', () async {
      await settingsStore.setBool(AppSettingsStore.keySoundEnabled, false);
      await settingsStore.setString('meal_reminder_breakfast', '1|7|30', userId: 'u1');

      expect(await settingsStore.getBool(AppSettingsStore.keySoundEnabled), isFalse);
      final all = await settingsStore.getAllForUser('u1');
      expect(all['sound_enabled'], '0');
      expect(all['meal_reminder_breakfast'], '1|7|30');

      await settingsStore.applyMap({'theme': 'light'}, userId: 'u1');
      expect(await settingsStore.getString('theme', userId: 'u1'), 'light');
    });
  });

  group('AuthRepository với SQLite (Onboarding, Quên MK, Google, Xóa TK)', () {
    test('đăng ký -> hoàn tất onboarding được lưu bền vững vào SQLite', () async {
      final auth1 = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );

      final created = await auth1.register(
        fullName: 'Phạm Long',
        email: 'long@gmail.com',
        password: 'password123',
        confirmPassword: 'password123',
      );
      expect(auth1.isLoggedIn, isTrue);
      expect(auth1.needsOnboarding, isTrue);

      await auth1.completeOnboarding();
      expect(auth1.needsOnboarding, isFalse);

      // Mở một AuthRepository mới cùng SQLite db để giả lập mở lại app.
      final auth2 = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );
      await auth2.login(email: 'long@gmail.com', password: 'password123');
      expect(auth2.currentUser?.id, created.id);
      expect(auth2.needsOnboarding, isFalse);
    });

    test('quên mật khẩu đặt lại mật khẩu cục bộ thành công', () async {
      final auth = AuthRepository(
        accountStore: accountStore,
        syncService: syncService,
      );
      await accountStore.ensureDemoSeeded();

      final check = await auth.resetPassword(email: InMemoryAccountStore.demoEmail);
      expect(check.canResetLocally, isTrue);

      await auth.resetPassword(
        email: InMemoryAccountStore.demoEmail,
        newOfflinePassword: 'newpass999',
      );

      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: 'newpass999',
      );
      expect(auth.isLoggedIn, isTrue);
    });

    test('đăng nhập Google ở chế độ demo SQLite và xóa tài khoản', () async {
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

      await auth.deleteCurrentAccount();
      expect(auth.isLoggedIn, isFalse);
      expect(await accountStore.findByEmail('leader.google@gmail.com'), isNull);
    });
  });

  group('SyncService (SQLite sync_logs)', () {
    test('sao lưu cục bộ ghi nhật ký vào bảng sync_logs', () async {
      await accountStore.ensureDemoSeeded();
      final demo = (await accountStore.findByEmail(InMemoryAccountStore.demoEmail))!;
      await settingsStore.setBool(AppSettingsStore.keySoundEnabled, true);

      final result = await syncService.syncAllForUser(
        demo,
        accountStore: accountStore,
      );

      expect(result.success, isTrue);
      expect(result.cloudSynced, isFalse);
      expect(result.itemCount, greaterThanOrEqualTo(2));

      final logs = await syncService.recentLogs(demo.id);
      expect(logs, isNotEmpty);
      expect(logs.first.action, 'backup');
      expect(logs.first.status, 'local_only');
    });
  });
}
