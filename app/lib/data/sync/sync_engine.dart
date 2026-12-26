import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../store.dart';
import 'remote_api.dart';

enum SyncStatus { idle, syncing, offline, error }

/// Pushes local changes and pulls remote ones.
///
/// * Push: every pending row is upserted; on success the server copy replaces
///   the local one unless the row was edited again meanwhile.
/// * Pull: per table, rows with `updated_at` newer than the stored cursor
///   (minus a small overlap to tolerate clock skew / late commits).
/// * Conflicts: per row, last write wins; a pending local edit is never
///   overwritten by a pull — it is pushed instead.
class SyncEngine extends ChangeNotifier {
  SyncEngine(this.store, this.remote, {this.debounce = const Duration(milliseconds: 600)});

  final AppStore store;
  final RemoteApi remote;
  final Duration debounce;

  SyncStatus status = SyncStatus.idle;

  /// Reports queued operations that failed permanently.
  void Function(String kind, Object error)? onOpFailed;

  /// A pull brought new or changed rows (e.g. edits from another device), so
  /// work planned from local data, like phone reminders, must be redone.
  VoidCallback? onRemoteChanges;
  String? lastError;
  Timer? _timer;
  Future<void>? _running;
  bool _again = false;

  static const _overlap = Duration(seconds: 60);

  /// Debounced sync after local edits (the legacy app waited 450 ms).
  void schedule() {
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(sync()));
  }

  /// Runs a full push + pull. Concurrent calls coalesce into one extra run.
  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _run().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        unawaited(sync());
      }
    });
  }

  Future<void> _run() async {
    _set(SyncStatus.syncing);
    try {
      await _replayOps();
      await _push();
      await _pull();
      _set(SyncStatus.idle);
    } on SyncOffline {
      _set(SyncStatus.offline);
    } catch (e) {
      lastError = e.toString();
      _set(isNetworkError(e) ? SyncStatus.offline : SyncStatus.error);
    }
  }

  Future<void> _replayOps() async {
    for (final op in await store.db.ops()) {
      try {
        await remote.runOp(op.kind, op.payload);
      } catch (e) {
        if (e is SyncOffline || isNetworkError(e)) rethrow;
        // Permanent failure (e.g. storage quota): drop it so the queue is not
        // blocked forever, and let the UI tell the student.
        onOpFailed?.call(op.kind, e);
      }
      await store.db.removeOp(op.seq);
    }
  }

  Future<void> _push() async {
    // Files first, so rows referencing them never point at missing metadata.
    final pending = await store.db.pending();
    pending.sort((a, b) => (a.table == T.files ? 0 : 1).compareTo(b.table == T.files ? 0 : 1));
    for (final r in pending) {
      final Rec server;
      if (r.table == T.profiles) {
        final changes = {
          for (final k in profileWritableColumns)
            if (r.data.containsKey(k)) k: r.data[k],
        };
        server = {...r.data, ...await remote.updateProfile(changes)};
      } else {
        server = await remote.upsert(r.table, r.data);
      }
      if (await store.db.markSynced(r.table, r.data, server)) {
        store.replaceInMemory(r.table, server);
      }
    }
  }

  Future<void> _pull() async {
    var changed = false;
    final profile = await remote.fetchProfile();
    if (profile != null) changed |= await store.applyRemote(T.profiles, profile);
    for (final table in T.synced) {
      var cursor = await store.db.getMeta('cursor:$table');
      while (true) {
        final since = cursor == null ? null : DateTime.parse(cursor).subtract(_overlap).toUtc().toIso8601String();
        final rows = await remote.changedSince(table, since);
        String? newest = cursor;
        for (final row in rows) {
          changed |= await store.applyRemote(table, row);
          final u = row['updated_at'] as String?;
          if (u != null && (newest == null || DateTime.parse(u).isAfter(DateTime.parse(newest)))) newest = u;
        }
        if (newest != null && newest != cursor) await store.db.setMeta('cursor:$table', newest);
        // Stop when the page was not full or the cursor did not advance.
        if (rows.length < 500 || newest == cursor) break;
        cursor = newest;
      }
    }
    store.refresh();
    if (changed) onRemoteChanges?.call();
  }

  void _set(SyncStatus s) {
    status = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Thrown by a [RemoteApi] when there is no connection / no session.
class SyncOffline implements Exception {
  const SyncOffline();
}

bool isNetworkError(Object e) {
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('ClientException') ||
      s.contains('Failed host lookup') ||
      s.contains('Connection refused') ||
      s.contains('TimeoutException');
}
