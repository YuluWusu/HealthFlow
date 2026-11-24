import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/health_remote.dart';
import 'package:healthcare/data/sqflite_health_store.dart';
import 'package:healthcare/data/synced_health_store.dart';
import 'package:healthcare/models/health_metric.dart';

/// Cloud giả: lưu trong bộ nhớ, có thể giả lập mất mạng hoặc lỗi một lần.
class FakeRemote implements HealthRemote {
  bool available = true;
  bool failNext = false;
  final Map<String, TimedMetric> docs = {};

  @override
  bool get isAvailable => available;

  void _maybeFail() {
    if (failNext) {
      failNext = false;
      throw Exception('network error');
    }
  }

  @override
  Future<void> upsertAll(List<TimedMetric> items) async {
    _maybeFail();
    for (final item in items) {
      docs[item.metric.id] = item;
    }
  }

  @override
  Future<void> deleteAll(List<String> ids) async {
    _maybeFail();
    ids.forEach(docs.remove);
  }

  @override
  Future<List<TimedMetric>> fetchAll() async {
    _maybeFail();
    return docs.values.toList();
  }
}

HealthMetric _metric(
  String id, {
  String userId = 'u1',
  HealthMetricType type = HealthMetricType.weight,
  double value = 56.5,
}) {
  return HealthMetric(
    id: id,
    userId: userId,
    type: type,
    value: value,
    recordedAt: DateTime(2026, 11, 1),
  );
}

void main() {
  late Database db;
  late SqfliteHealthStore local;
  late FakeRemote remote;
  late SyncedHealthStore store;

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
    local = SqfliteHealthStore(db);
    remote = FakeRemote();
    store = SyncedHealthStore(
      local: local,
      remote: remote,
      timeout: const Duration(seconds: 2),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('thêm chỉ số thì tự đẩy lên cloud và đánh dấu đã đồng bộ', () async {
    await store.insert(_metric('a'));
    expect(await store.syncUp('u1'), isTrue);

    expect(remote.docs.keys, ['a']);
    expect(await local.unsyncedByUser('u1'), isEmpty);
  });

  test('mất mạng thì giữ lại, có mạng lại thì tự đẩy bù', () async {
    remote.available = false;
    await store.insert(_metric('a'));
    expect(await store.syncUp('u1'), isFalse);
    expect(remote.docs, isEmpty);
    expect((await local.unsyncedByUser('u1')).map((m) => m.id), ['a']);
    // Dữ liệu vẫn đọc được bình thường khi offline.
    expect((await store.byUser('u1')).map((m) => m.id), ['a']);

    remote.available = true;
    expect(await store.syncUp('u1'), isTrue);
    expect(remote.docs.keys, ['a']);
    expect(await local.unsyncedByUser('u1'), isEmpty);
  });

  test('lỗi mạng giữa chừng thì lần sau thử lại và không mất dữ liệu', () async {
    remote.available = false;
    await store.insert(_metric('a'));
    await store.syncUp('u1');

    remote.available = true;
    remote.failNext = true;
    expect(await store.syncUp('u1'), isFalse);
    expect((await local.unsyncedByUser('u1')).map((m) => m.id), ['a']);

    expect(await store.syncUp('u1'), isTrue);
    expect(remote.docs.keys, ['a']);
  });

  test('sửa chỉ số thì cập nhật lên cloud', () async {
    await store.insert(_metric('a', value: 57));
    await store.syncUp('u1');
    await store.update(_metric('a', value: 55));
    await store.syncUp('u1');

    expect(remote.docs['a']!.metric.value, 55);
    expect(await local.unsyncedByUser('u1'), isEmpty);
  });

  test('xóa chỉ số thì xóa luôn trên cloud, kể cả khi xóa lúc offline', () async {
    await store.insert(_metric('a'));
    await store.insert(_metric('b'));
    await store.syncUp('u1');
    expect(remote.docs.keys.toSet(), {'a', 'b'});

    remote.available = false;
    await store.delete('a');
    await store.syncUp('u1');
    expect(remote.docs.keys.toSet(), {'a', 'b'});
    expect(await local.pendingDeletes('u1'), ['a']);

    remote.available = true;
    await store.syncUp('u1');
    expect(remote.docs.keys, ['b']);
    expect(await local.pendingDeletes('u1'), isEmpty);
  });

  test('BMI là chỉ số dẫn xuất nên không đẩy lên cloud', () async {
    await store.insert(_metric('bmi_a', type: HealthMetricType.bmi, value: 21));
    await store.insert(_metric('a'));
    await store.syncUp('u1');

    expect(remote.docs.keys, ['a']);
    expect(await local.unsyncedByUser('u1'), isEmpty);
  });

  test('số liệu mẫu không bị đẩy lên cloud', () async {
    await store.seedIfEmpty('u1');
    await store.syncUp('u1');
    expect(remote.docs, isEmpty);
  });

  test('chỉ đẩy dữ liệu của đúng người dùng đang đăng nhập', () async {
    remote.available = false;
    await store.insert(_metric('a', userId: 'u1'));
    await store.insert(_metric('b', userId: 'u2'));
    await store.syncUp('u1');
    await store.syncUp('u2');
    remote.available = true;
    await store.syncUp('u1');

    expect(remote.docs.keys, ['a']);
    expect((await local.unsyncedByUser('u2')).map((m) => m.id), ['b']);
  });

  test('syncDown kéo dữ liệu từ thiết bị khác và gắn vào người dùng hiện tại', () async {
    remote.docs['x'] = TimedMetric(_metric('x', userId: 'other-device-id', value: 60), 5000);

    expect(await store.syncDown('u1'), 1);
    final result = await store.byUser('u1');
    expect(result.single.id, 'x');
    expect(result.single.userId, 'u1');
    expect(result.single.value, 60);
    expect(await local.unsyncedByUser('u1'), isEmpty);
  });

  test('syncDown thay số liệu mẫu bằng dữ liệu thật trên cloud', () async {
    await store.seedIfEmpty('u1');
    expect(await store.byUser('u1'), isNotEmpty);

    remote.docs['x'] = TimedMetric(_metric('x', value: 60), 5000);
    await store.syncDown('u1');

    expect((await store.byUser('u1')).map((m) => m.id), ['x']);
  });

  test('syncDown xóa chỉ số đã bị xóa ở thiết bị khác, giữ bản đang chờ đẩy', () async {
    await store.insert(_metric('a'));
    await store.syncUp('u1');
    remote.available = false;
    await store.insert(_metric('b')); // chưa lên cloud
    await store.syncUp('u1'); // chờ lần đẩy tự động (thất bại vì offline)
    remote.available = true;

    remote.docs.remove('a'); // thiết bị khác đã xóa 'a'
    expect(await store.syncDown('u1'), 1);

    expect((await store.byUser('u1')).map((m) => m.id), ['b']);
  });

  test('syncDown không ghi đè thay đổi trên máy chưa kịp đẩy', () async {
    remote.available = false;
    await store.insert(_metric('a', value: 70));
    await store.syncUp('u1');
    remote.available = true;
    remote.docs['a'] = TimedMetric(_metric('a', value: 99), 9999999999999);

    await store.syncDown('u1');
    expect((await store.byUser('u1')).single.value, 70);
  });

  test('lỗi mạng khi kéo về không làm mất dữ liệu trên máy', () async {
    await store.insert(_metric('a'));
    await store.syncUp('u1');
    remote.failNext = true;

    expect(await store.syncDown('u1'), 0);
    expect((await store.byUser('u1')).map((m) => m.id), ['a']);
  });

  test('chưa đăng nhập Firebase thì syncDown/syncUp không làm gì', () async {
    remote.available = false;
    expect(store.canSync, isFalse);
    expect(await store.syncDown('u1'), 0);
    expect(await store.syncUp('u1'), isFalse);
  });
}