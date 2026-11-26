import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/db/tables/workout_tables.dart';
import 'package:healthcare/data/sqflite_workout_store.dart';
import 'package:healthcare/models/workout.dart';

WorkoutLog _log(
  String id,
  String userId,
  DateTime at, {
  int minutes = 20,
  int kcal = 160,
  String category = 'Bụng',
  WorkoutFeedback feedback = WorkoutFeedback.justRight,
  String note = '',
}) {
  return WorkoutLog(
    id: id,
    userId: userId,
    workoutId: 'wk-abs',
    workoutName: 'Bụng Người bắt đầu',
    minutes: minutes,
    caloriesBurned: kcal,
    completedAt: at,
    durationSeconds: minutes * 60,
    category: category,
    intensity: WorkoutIntensity.light,
    exercisesCompleted: 4,
    feedback: feedback,
    note: note,
  );
}

CustomWorkoutPlan _plan(String id, String userId, {String name = 'Lộ trình A'}) {
  return CustomWorkoutPlan(
    id: id,
    userId: userId,
    name: name,
    category: 'Ngực',
    intensity: WorkoutIntensity.moderate,
    restSeconds: 35,
    createdAt: DateTime(2026, 11, 20),
    exercises: const [
      ConfiguredExercise(
        exerciseId: 'pushups',
        name: 'Chống đẩy cơ bản',
        reps: 'x12',
        imageAsset: 'assets/images/exercise/exercise_knee_pushups.png',
        muscleGroup: 'Ngực',
        met: 6.5,
      ),
    ],
  );
}

void main() {
  late Database db;
  late SqfliteWorkoutStore store;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => AppDatabase.createAllTables(db),
      ),
    );
    store = SqfliteWorkoutStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('thêm, đọc theo ngày/khoảng, sửa và xóa nhật ký tập luyện', () async {
    final l1 = _log('a', 'u1', DateTime(2026, 11, 20, 7, 30), note: 'buổi 1');
    final l2 = _log('b', 'u1', DateTime(2026, 11, 26, 18, 0), kcal: 240);
    await store.insertLog(l1);
    await store.insertLog(l2);

    final all = await store.logsByUser('u1');
    expect(all.map((e) => e.id), ['b', 'a']);
    expect(all.last.note, 'buổi 1');
    expect(all.first.feedback, WorkoutFeedback.justRight);

    final day26 = await store.logsByDay('u1', DateTime(2026, 11, 26));
    expect(day26.map((e) => e.id), ['b']);

    await store.updateLog(l2.copyWith(caloriesBurned: 300, note: 'tăng tốc'));
    final updated = (await store.logsByDay('u1', DateTime(2026, 11, 26))).single;
    expect(updated.caloriesBurned, 300);
    expect(updated.note, 'tăng tốc');

    await store.deleteLog('b');
    expect((await store.logsByUser('u1')).map((e) => e.id), ['a']);
  });

  test('tách biệt hoàn toàn nhật ký và chương trình tùy chỉnh giữa 2 người dùng', () async {
    await store.insertLog(_log('l1', 'u1', DateTime(2026, 11, 26)));
    await store.insertLog(_log('l2', 'u2', DateTime(2026, 11, 26)));
    await store.saveCustomPlan(_plan('p1', 'u1', name: 'Của U1'));
    await store.saveCustomPlan(_plan('p2', 'u2', name: 'Của U2'));
    await store.setSetting('u1', 'goal', '5|1|60|30|15');
    await store.setSetting('u2', 'goal', '3|7|45|30|15');

    expect((await store.logsByUser('u1')).map((l) => l.id), ['l1']);
    expect((await store.logsByUser('u2')).map((l) => l.id), ['l2']);
    expect((await store.customPlans('u1')).single.name, 'Của U1');
    expect((await store.customPlans('u2')).single.name, 'Của U2');
    expect(await store.getSetting('u1', 'goal'), '5|1|60|30|15');
    expect(await store.getSetting('u2', 'goal'), '3|7|45|30|15');
  });

  test('ensureSchema tự động nâng cấp bảng workout_logs cũ không mất dữ liệu', () async {
    final legacyDb = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      // Giả lập bảng workout_logs bản cũ chỉ có 9 cột ban đầu
      await legacyDb.execute('''
        CREATE TABLE workout_logs (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          workout_id TEXT NOT NULL,
          workout_name TEXT NOT NULL,
          minutes INTEGER NOT NULL,
          calories_burned INTEGER NOT NULL,
          completed_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          synced INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await legacyDb.insert('workout_logs', {
        'id': 'legacy-1',
        'user_id': 'u1',
        'workout_id': 'workout-yoga',
        'workout_name': 'Yoga',
        'minutes': 15,
        'calories_burned': 90,
        'completed_at': DateTime(2026, 11, 10).millisecondsSinceEpoch,
        'updated_at': 1000,
        'synced': 1,
      });

      await WorkoutTables.ensureSchema(legacyDb);
      final upgradedStore = SqfliteWorkoutStore(legacyDb);

      final existing = await upgradedStore.logsByUser('u1');
      expect(existing.single.id, 'legacy-1');
      expect(existing.single.effectiveSeconds, 15 * 60);

      // Ghi bản ghi mới có đầy đủ feedback & note không bị lỗi thiếu cột
      await upgradedStore.insertLog(
        _log('new-1', 'u1', DateTime(2026, 11, 26), note: 'mới'),
      );
      expect((await upgradedStore.logsByUser('u1')).length, 2);
    } finally {
      await legacyDb.close();
    }
  });

  test('xóa để lại dấu chờ xóa trên cloud, mergeRemoteLog tuân thủ bản mới hơn thắng', () async {
    final at = DateTime(2026, 11, 25);

    expect(
      await store.mergeRemoteLog(_log('a', 'u1', at, kcal: 150), 1000),
      isTrue,
    );
    expect(await store.unsyncedLogsByUser('u1'), isEmpty);

    // Bản cũ hơn bị bỏ qua, bản mới hơn ghi đè
    expect(
      await store.mergeRemoteLog(_log('a', 'u1', at, kcal: 120), 900),
      isFalse,
    );
    expect(
      await store.mergeRemoteLog(_log('a', 'u1', at, kcal: 220), 2000),
      isTrue,
    );
    expect((await store.logsByUser('u1')).single.caloriesBurned, 220);

    // Xóa trên máy tạo dấu vết pendingDeletes & ngăn bản cũ sống lại từ cloud
    await store.deleteLog('a');
    expect(
      await store.pendingDeletes('u1', entityType: SqfliteWorkoutStore.entityLog),
      ['a'],
    );
    expect(
      await store.mergeRemoteLog(_log('a', 'u1', at, kcal: 300), 999999999),
      isFalse,
    );
    expect(await store.logsByUser('u1'), isEmpty);
  });
}
