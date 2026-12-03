import 'package:cloud_firestore/cloud_firestore.dart';

/// Result of [SyncMerge.merge].
class SyncMergeResult {
  /// The record both sides converge to (full JSON, clock keys from the newer side).
  final Map<String, dynamic> merged;

  /// Fields changed on both sides to different values since the base.
  final int conflicts;

  const SyncMergeResult(this.merged, this.conflicts);
}

/// Sync v2: field-level three-way merge of a record's local JSON, its server JSON and their
/// common base (the server state recorded locally after the previous sync).
///
/// * A field changed on one side only keeps that change, so edits of different fields
///   (title offline vs. a member joining on the server) never overwrite each other.
/// * A field changed on both sides goes to the side with the newer `updated_at`.
/// * `collaborators` merges per element and `memberRoles` per member, so a member added on
///   one side is never dropped by the other.
///
/// Without a base (a record's first sync) every differing field is a conflict, which is the
/// old record-level last-write-wins, except that membership is unioned.
class SyncMerge {
  SyncMerge._();

  /// Server commit time of the last write (`FieldValue.serverTimestamp()`); delta reads page on it.
  static const String serverStamp = 'server_updated_at';

  static const Set<String> _clockKeys = {
    'updated_at',
    'updatedAt',
    serverStamp,
  };
  // Ownership never changes once on the server (firestore.rules), so its value comes from there.
  static const Set<String> _serverOwnedKeys = {'user_id', 'userId'};
  // Device file paths differ per device; syncing them would make devices overwrite each other.
  static const Set<String> _deviceKeys = {'localImagePath', 'local_image_path'};
  static const String _members = 'collaborators';
  static const String _roles = 'memberRoles';

  /// Keys that never count as an edit: they are not compared, merged or re-sent.
  static bool _untracked(String key) =>
      _clockKeys.contains(key) ||
      _serverOwnedKeys.contains(key) ||
      _deviceKeys.contains(key);

  /// Fields only the trip owner may write (firestore.rules).
  static const Set<String> ownerOnlyFields = {_members, _roles};

  static int updatedAtOf(Map<String, dynamic>? json) =>
      (json?['updated_at'] as num?)?.toInt() ?? 0;

  static SyncMergeResult merge({
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
    Map<String, dynamic>? base,
  }) {
    final b = base ?? const <String, dynamic>{};
    final localNewer = updatedAtOf(local) > updatedAtOf(remote);
    final merged = <String, dynamic>{};
    var conflicts = 0;
    for (final key in {...remote.keys, ...local.keys}) {
      if (_clockKeys.contains(key)) continue;
      final l = local[key], r = remote[key], o = b[key];
      if (_serverOwnedKeys.contains(key) || _deviceKeys.contains(key)) {
        merged[key] = _deviceKeys.contains(key) ? (l ?? r) : (r ?? l);
        continue;
      }
      if (!deepEquals(l, o) && !deepEquals(l, r)) {
        if (deepEquals(r, o)) {
          merged[key] = l;
          continue;
        }
        conflicts++;
        merged[key] = switch (key) {
          _members => _mergeSet(l, r, o),
          _roles => _mergeRoles(l, r, o, localNewer),
          _ => localNewer ? l : r,
        };
      } else {
        merged[key] = r;
      }
    }
    final clockSide = localNewer ? local : remote;
    for (final key in const ['updated_at', 'updatedAt']) {
      if (clockSide.containsKey(key)) merged[key] = clockSide[key];
    }
    return SyncMergeResult(merged, conflicts);
  }

  /// True when [a] and [b] differ in any non-clock field.
  static bool differs(Map<String, dynamic> a, Map<String, dynamic> b) => {
    ...a.keys,
    ...b.keys,
  }.any((k) => !_untracked(k) && !deepEquals(a[k], b[k]));

  /// Firestore writes that bring the server copy [reference] to [target], each to be applied in
  /// order with `SetOptions(merge: true)`. Only differing fields are sent; inside a map field
  /// (memberRoles, splitAmounts) only the changed keys, plus `FieldValue.delete()` for removed
  /// ones, so no stale key survives and a concurrent change to another key is kept.
  /// `collaborators` changes go out as arrayUnion / arrayRemove so a server-side join survives.
  /// Every write carries [serverStamp]. A `null` [reference] (not on the server yet) sends all.
  static List<Map<String, Object?>> writes(
    Map<String, dynamic> target,
    Map<String, dynamic>? reference, {
    Set<String> exclude = const {},
  }) {
    final fields = <String, Object?>{};
    for (final entry in target.entries) {
      if (_clockKeys.contains(entry.key) || exclude.contains(entry.key)) {
        continue;
      }
      if (reference != null &&
          (_untracked(entry.key) ||
              deepEquals(entry.value, reference[entry.key]))) {
        continue;
      }
      final before = reference?[entry.key];
      fields[entry.key] = entry.value is Map && before is Map
          ? _mapPatch(entry.value as Map, before)
          : entry.value;
    }
    if (fields.isEmpty) return const [];

    final out = <Map<String, Object?>>[];
    if (reference != null && fields.containsKey(_members)) {
      final now = _list(target[_members]), before = _list(reference[_members]);
      final added = now.where((e) => !before.contains(e)).toList();
      final removed = before.where((e) => !now.contains(e)).toList();
      if (removed.isNotEmpty && added.isNotEmpty) {
        // One write cannot both add and remove array elements; the batch applies both in order.
        out.add({
          _members: FieldValue.arrayRemove(removed),
          serverStamp: FieldValue.serverTimestamp(),
        });
      }
      fields[_members] = added.isEmpty
          ? FieldValue.arrayRemove(removed)
          : FieldValue.arrayUnion(added);
    }
    for (final key in const ['updated_at', 'updatedAt']) {
      if (target.containsKey(key)) fields[key] = target[key];
    }
    fields[serverStamp] = FieldValue.serverTimestamp();
    out.add(fields);
    return out;
  }

  /// The JSON form of a stored record with [serverStamp] dropped (it is not JSON-encodable and
  /// never part of a merge).
  static Map<String, dynamic> withoutStamp(Map<String, dynamic> json) =>
      Map.of(json)..remove(serverStamp);

  static Map<String, Object?> _mapPatch(Map after, Map before) => {
    for (final e in after.entries)
      if (!deepEquals(e.value, before[e.key]))
        '${e.key}': e.value is Map && before[e.key] is Map
            ? _mapPatch(e.value as Map, before[e.key] as Map)
            : e.value,
    for (final key in before.keys)
      if (!after.containsKey(key)) '$key': FieldValue.delete(),
  };

  static List<dynamic> _mergeSet(dynamic l, dynamic r, dynamic o) {
    final local = _list(l), remote = _list(r), base = _list(o);
    final removedLocally = base.where((e) => !local.contains(e)).toSet();
    return [
      ...remote.where((e) => !removedLocally.contains(e)),
      ...local.where((e) => !base.contains(e) && !remote.contains(e)),
    ];
  }

  static Map<String, dynamic> _mergeRoles(
    dynamic l,
    dynamic r,
    dynamic o,
    bool localNewer,
  ) {
    final local = _map(l), remote = _map(r), base = _map(o);
    final out = Map<String, dynamic>.of(remote);
    for (final member in {...local.keys, ...base.keys}) {
      final mine = local[member], before = base[member];
      if (mine == before) continue; // unchanged locally
      if (remote[member] != before && !localNewer) {
        continue; // both changed: remote is newer
      }
      mine == null ? out.remove(member) : out[member] = mine;
    }
    return out;
  }

  static List<dynamic> _list(dynamic v) => v is List ? v : const [];
  static Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : const {};

  /// Structural equality for JSON values (`1 == 1.0`, lists by order, maps by key).
  static bool deepEquals(dynamic a, dynamic b) {
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      return a.keys.every((k) => b.containsKey(k) && deepEquals(a[k], b[k]));
    }
    return a == b;
  }
}
