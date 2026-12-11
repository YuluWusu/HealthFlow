import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/sqflite_workout_store.dart';
import 'package:healthcare/data/synced_workout_store.dart';
import 'package:healthcare/data/workout_remote.dart';
import 'package:healthcare/models/workout.dart';

class FakeWorkoutRemote implements WorkoutRemote {
  bool available = true;
  bool failNext = false;

  final Map<String, TimedWorkoutLog> logs = {};
  final Map<String, TimedWorkoutPlan> plans = {};
  final Map<String, TimedWorkoutKv> settings = {};

  @override
  bool get isAvailable => available;

  void _check() {
    if (failNext) {
      failNext = false;
      throw Exception('network error');
    }
  }

  @override
  Future<void> upsertLogs(List<TimedWorkoutLog> items) async {
    _check();
    for (final i in items) {
      logs[i.log.id] = i;
    }
  }

  @override
  Future<void> deleteLogs(List<String> ids) async {
    _check();
    ids.forEach(logs.remove);
  }

  @override
  Future<List<TimedWorkoutLog>> fetchAllLogs() async {
    _check();
    return logs.values.toList();
  }

  @override
  Future<void> upsertPlans(List<TimedWorkoutPlan> items) async {
    _check();
    for (final i in items) {
      plans[i.plan.id] = i;
    }
  }

  @override
  Future<void> deletePlans(List<String> ids) async {
    _check();
    ids.forEach(plans.remove);
  }

  @override
  Future<List<TimedWorkoutPlan>> fetchAllPlans() async {
    _check();
    return plans.values.toList();
  }

  @override
  Future<void> upsertSettings(List<TimedWorkoutKv> items) async {
    _check();
    for (final i in items) {
      settings[i.key] = i;
    }
  }

  @override
  Future<List<TimedWorkoutKv>> fetchAllSettings() async {
    _check();
    return settings.values.toList();
  }
}

WorkoutLog _log(String id, {String userId = 'u1', int kcal = 180}) {
  return WorkoutLog(
    id: id,
    userId: userId,
    workoutId: 'workout-cardio-nhe',
    workoutName: 'Cardio nhẹ',
    minutes: 20,
    caloriesBurned: kcal,
    completedAt: DateTime(2026, 11, 26, 7, 0),
    category: 'Đốt mỡ',
  );
}

CustomWorkoutPlan _plan(String id, {String userId = 'u1', String name = 'HIIT'}) {
  return CustomWorkoutPlan(
    id: id,
    userId: userId,
    name: name,
    createdAt: DateTime(2026, 11, 26),
    exercises: const [
      ConfiguredExercise(
        exerciseId: 'plank',
        name: 'Plank',
        reps: '00:30',
        imageAsset: 'assets/images/exercise/exercise_plank.png',
      ),
    ],
  );
}

void main() {
  late Database db;
  late SqfliteWorkoutStore local;
  late FakeWorkoutRemote remote;
  late SyncedWorkoutStore store;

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
    local = SqfliteWorkoutStore(db);
    remote = FakeWorkoutRemote();
    store = SyncedWorkoutStore(
      local: local,
      remote: remote,
      timeout: const Duration(seconds: 2),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('ghi buổi tập & chương trình tự đẩy lên cloud và đánh dấu clean', () async {
    await store.insertLog(_log('l1'));
    await store.saveCustomPlan(_plan('p1'));
    await store.setSetting('u1', 'goal_settings_v1', '5|1|60|30|15');

    expect(await store.syncUp('u1'), isTrue);
    expect(remote.logs.keys, ['l1']);
    expect(remote.plans.keys, ['p1']);
    expect(remote.settings['goal_settings_v1']?.value, '5|1|60|30|15');
    expect(await local.unsyncedLogsByUser('u1'), isEmpty);
  });

  test('mất mạng vẫn lưu bình thường vào SQLite, có mạng lại tự đẩy bù cả thao tác xóa', () async {
    await store.insertLog(_log('a'));
    await store.insertLog(_log('b'));
    await store.syncUp('u1');
    expect(remote.logs.keys.toSet(), {'a', 'b'});

    // Mất mạng: thêm 'c' và xóa 'a'
    remote.available = false;
    await store.insertLog(_log('c'));
    await store.deleteLog('a');
    expect(await store.syncUp('u1'), isFalse);
    expect((await store.logsByUser('u1')).map((e) => e.id).toSet(), {'b', 'c'});

    // Có mạng lại: đồng bộ bù
    remote.available = true;
    expect(await store.syncUp('u1'), isTrue);
    expect(remote.logs.keys.toSet(), {'b', 'c'});
  });

  test('syncDown gộp dữ liệu từ thiết bị khác và thay thế dữ liệu seed mẫu', () async {
    await store.seedIfEmpty('u1');
    expect(await store.logsByUser('u1'), isNotEmpty);

    remote.logs['cloud-1'] =
        TimedWorkoutLog(_log('cloud-1', userId: 'old-uid', kcal: 320), 5000);
    remote.plans['cloud-plan'] =
        TimedWorkoutPlan(_plan('cloud-plan', name: 'Từ máy khác'), 5000);

    final changed = await store.syncDown('u1');
    expect(changed, greaterThan(0));

    final logs = await store.logsByUser('u1');
    expect(logs.map((l) => l.id), ['cloud-1']);
    expect(logs.single.userId, 'u1');
    expect(logs.single.caloriesBurned, 320);

    final plans = await store.customPlans('u1');
    expect(plans.any((p) => p.id == 'cloud-plan' && p.name == 'Từ máy khác'), isTrue);
  });
}
