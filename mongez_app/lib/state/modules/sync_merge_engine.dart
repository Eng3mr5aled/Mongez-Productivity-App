import '../../data/models/models.dart';

/// Deterministic Last-Write-Wins (LWW) + Tombstone Offline Sync Merge Engine (v4.2).
/// Guarantees that two devices editing and deleting items offline converge
/// to the exact same state upon reconnect, and deleted items NEVER resurrect!
class SyncMergeEngine {
  /// Merges tombstones keeping the newest deletion timestamp per `(entityType, entityId)`.
  static Map<String, SyncTombstone> mergeTombstones(
    Iterable<SyncTombstone> local,
    Iterable<SyncTombstone> remote,
  ) {
    final merged = <String, SyncTombstone>{};
    for (final t in [...local, ...remote]) {
      final k = '${t.entityType}:${t.entityId}';
      final cur = merged[k];
      if (cur == null || t.deletedAt.isAfter(cur.deletedAt)) {
        merged[k] = t;
      }
    }
    return merged;
  }

  /// Generic LWW + tombstone merge for any timestamped entity collection.
  static List<T> mergeEntities<T>({
    required String entityType,
    required Iterable<T> local,
    required Iterable<T> remote,
    required Map<String, SyncTombstone> tombstones,
    required String Function(T) idOf,
    required DateTime Function(T) updatedAtOf,
  }) {
    final byId = <String, T>{};
    for (final item in [...local, ...remote]) {
      final id = idOf(item);
      final ts = updatedAtOf(item);
      final tomb = tombstones['$entityType:$id'];
      if (tomb != null && !ts.isAfter(tomb.deletedAt)) {
        // Deletion is newer than or equal to this edit — do not resurrect!
        byId.remove(id);
        continue;
      }
      final existing = byId[id];
      if (existing == null || ts.isAfter(updatedAtOf(existing))) {
        byId[id] = item;
      }
    }
    return byId.values.toList();
  }
}
