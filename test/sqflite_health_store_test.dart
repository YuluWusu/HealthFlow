import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/sqflite_health_store.dart';
import 'package:healthcare/models/health_metric.dart';

HealthMetric _metric(
  String id,
  String userId,
  DateTime at, {
  HealthMetricType type = HealthMetricType.weight,
  double value = 56.5,
  double? secondary,
  String note = '',
}) {
  return HealthMetric(
    id: id,
    userId: userId,
    type: type,
    value: value,
    valueSecondary: secondary,
    recordedAt: at,
    note: note,
  );
}

void main() {
  late Database db;
  late SqfliteHealthStore store;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Dùng đúng schema dùng chung của ứng dụng (có updated_at, synced).
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => AppDatabase.createAllTables(db),
      ),
    );
    store = SqfliteHealthStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('thêm rồi đọc lại đủ các trường, mới nhất xếp trước', () async {
    final old = _metric('a', 'u1', DateTime(2026, 11, 1), value: 57);
    final recent = _metric(
      'b',
      'u1',
      DateTime(2026, 11, 8),
      type: HealthMetricType.bloodPressure,
      value: 120,
      secondary: 80,
      note: 'sau khi ngủ dậy',
    );
    await store.insert(old);
    await store.insert(recent);

    final result = await store.byUser('u1');

    expect(result.map((m) => m.id), ['b', 'a']);
    expect(result.first.type, HealthMetricType.bloodPressure);
    expect(result.first.valueSecondary, 80);
    expect(result.first.note, 'sau khi ngủ dậy');
    expect(result.last.recordedAt, DateTime(2026, 11, 1));
  });

  test('chỉ trả chỉ số của đúng người dùng', () async {
    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1)));
    await store.insert(_metric('b', 'u2', DateTime(2026, 11, 2)));

    expect((await store.byUser('u1')).map((m) => m.id), ['a']);
    expect((await store.byUser('u2')).map((m) => m.id), ['b']);
  });

  test('sửa và xóa chỉ số', () async {
    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1), value: 57));
    await store.update(_metric('a', 'u1', DateTime(2026, 11, 1), value: 55.5));
    expect((await store.byUser('u1')).single.value, 55.5);

    await store.delete('a');
    expect(await store.byUser('u1'), isEmpty);
  });

  test('seedIfEmpty chỉ tạo dữ liệu một lần và không trùng khóa giữa 2 người', () async {
    await store.seedIfEmpty('u1');
    final first = await store.byUser('u1');
    expect(first, isNotEmpty);

    await store.seedIfEmpty('u1');
    expect((await store.byUser('u1')).length, first.length);

    await store.seedIfEmpty('u2');
    expect((await store.byUser('u2')).length, first.length);
    expect((await store.byUser('u1')).length, first.length);
  });

  test('người dùng đã có dữ liệu thì seedIfEmpty không thêm gì', () async {
    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1)));
    await store.seedIfEmpty('u1');
    expect((await store.byUser('u1')).length, 1);
  });

  test('ghi mới đặt synced = 0, markAllSynced đánh dấu đã đồng bộ', () async {
    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1)));
    await store.insert(_metric('b', 'u2', DateTime(2026, 11, 2)));
    expect((await store.unsyncedByUser('u1')).map((m) => m.id), ['a']);

    await store.markAllSynced('u1');
    expect(await store.unsyncedByUser('u1'), isEmpty);
    // Người dùng khác không bị ảnh hưởng.
    expect((await store.unsyncedByUser('u2')).map((m) => m.id), ['b']);

    // Sửa lại thì thành chưa đồng bộ.
    await store.update(_metric('a', 'u1', DateTime(2026, 11, 1), value: 60));
    expect((await store.unsyncedByUser('u1')).map((m) => m.id), ['a']);
  });

  test('số liệu mẫu không bị tính là chưa đồng bộ', () async {
    await store.seedIfEmpty('u1');
    expect(await store.unsyncedByUser('u1'), isEmpty);

    // Người dùng sửa một số liệu mẫu thì nó mới cần đẩy lên cloud.
    final first = (await store.byUser('u1')).first;
    await store.update(first.copyWith(value: first.value + 1));
    expect((await store.unsyncedByUser('u1')).map((m) => m.id), [first.id]);
  });

  test('xóa để lại dấu chờ xóa trên cloud, ghi lại cùng id thì bỏ dấu', () async {
    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1)));
    await store.delete('a');
    expect(await store.pendingDeletes('u1'), ['a']);
    expect(await store.pendingDeletes('u2'), isEmpty);

    await store.insert(_metric('a', 'u1', DateTime(2026, 11, 1)));
    expect(await store.pendingDeletes('u1'), isEmpty);

    await store.clearPendingDeletes(['a']);
    // BMI là chỉ số dẫn xuất nên không cần xóa trên cloud.
    await store.insert(_metric('bmi_a', 'u1', DateTime(2026, 11, 1),
        type: HealthMetricType.bmi, value: 21));
    await store.delete('bmi_a');
    expect(await store.pendingDeletes('u1'), isEmpty);
  });

  test('mergeRemote: bản mới hơn thắng, bản đang chờ đẩy và bản đã xóa thì giữ', () async {
    final at = DateTime(2026, 11, 1);

    // Chưa có trên máy: ghi vào, coi như đã đồng bộ.
    expect(await store.mergeRemote(_metric('a', 'u1', at, value: 50), 1000),
        isTrue);
    expect((await store.byUser('u1')).single.value, 50);
    expect(await store.unsyncedByUser('u1'), isEmpty);

    // Bản trên cloud cũ hơn hoặc bằng: bỏ qua. Mới hơn: ghi đè.
    expect(await store.mergeRemote(_metric('a', 'u1', at, value: 40), 900),
        isFalse);
    expect(await store.mergeRemote(_metric('a', 'u1', at, value: 60), 2000),
        isTrue);
    expect((await store.byUser('u1')).single.value, 60);

    // Máy có thay đổi chưa đẩy: máy thắng.
    await store.update(_metric('a', 'u1', at, value: 70));
    expect(await store.mergeRemote(_metric('a', 'u1', at, value: 80), 9999999999999),
        isFalse);
    expect((await store.byUser('u1')).single.value, 70);

    // Đã xóa trên máy, chưa kịp xóa trên cloud: không được sống lại.
    await store.delete('a');
    expect(await store.mergeRemote(_metric('a', 'u1', at), 9999999999999),
        isFalse);
    expect(await store.byUser('u1'), isEmpty);
  });
}