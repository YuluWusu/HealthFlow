/// Quy ước chung cho toàn bộ cơ sở dữ liệu SQLite (`healthflow.db`)
/// của cả 4 thành viên trong nhóm.
library;

const String kDbName = 'healthflow.db';
const int kDbVersion = 5; // v5: thêm user_id vào food_items + index đa người dùng

const String kColId = 'id';
const String kColUserId = 'user_id';
const String kColCreatedAt = 'created_at';
const String kColUpdatedAt = 'updated_at';
const String kColSynced = 'synced';

/// Thời gian chuẩn lưu xuống SQLite (epoch milliseconds).
int nowEpochMs() => DateTime.now().millisecondsSinceEpoch;

/// Bổ sung 2 cột phục vụ đồng bộ Firebase (`updated_at`, `synced`) vào map
/// trước khi `insert` / `update` vào SQLite.
Map<String, Object?> withSyncMeta(
  Map<String, Object?> row, {
  bool synced = false,
  int? updatedAt,
}) {
  return {
    ...row,
    kColUpdatedAt: updatedAt ?? nowEpochMs(),
    kColSynced: synced ? 1 : 0,
  };
}

/// Loại bỏ các cột nội bộ của SQLite (ví dụ `synced`) trước khi đẩy lên Firestore
/// hoặc convert về Model.
Map<String, Object?> stripSyncMeta(Map<String, Object?> row) {
  final copy = Map<String, Object?>.from(row);
  copy.remove(kColSynced);
  return copy;
}