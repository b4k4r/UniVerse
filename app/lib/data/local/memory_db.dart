import 'dart:convert';

import '../models/models.dart';
import 'local_db.dart';

/// In-memory [LocalDb] with the same semantics as [SqliteLocalDb].
/// Used by widget tests (real SQLite I/O cannot complete inside the test
/// framework's fake-async zone).
class MemoryLocalDb implements LocalDb {
  final Map<String, ({String data, bool pending})> _rows = {};
  final Map<String, String> _meta = {};
  final List<({int seq, String kind, String payload})> _ops = [];
  int _seq = 0;

  String _k(String table, Object? id) => '$table\u0000$id';

  LocalRow _row(String key, ({String data, bool pending}) v) =>
      LocalRow(key.split('\u0000').first, jsonDecode(v.data) as Rec, pending: v.pending);

  @override
  Future<List<LocalRow>> loadAll() async => [for (final e in _rows.entries) _row(e.key, e.value)];

  @override
  Future<void> putLocal(String table, Rec data) async =>
      _rows[_k(table, data['id'])] = (data: jsonEncode(data), pending: true);

  @override
  Future<bool> putRemote(String table, Rec data) async {
    final k = _k(table, data['id']);
    if (_rows[k]?.pending == true) return false;
    _rows[k] = (data: jsonEncode(data), pending: false);
    return true;
  }

  @override
  Future<List<LocalRow>> pending() async =>
      [for (final e in _rows.entries) if (e.value.pending) _row(e.key, e.value)];

  @override
  Future<bool> markSynced(String table, Rec sent, Rec server) async {
    final k = _k(table, sent['id']);
    if (_rows[k]?.data != jsonEncode(sent)) return false;
    _rows[k] = (data: jsonEncode(server), pending: false);
    return true;
  }

  @override
  Future<String?> getMeta(String key) async => _meta[key];

  @override
  Future<void> setMeta(String key, String value) async => _meta[key] = value;

  @override
  Future<void> addOp(String kind, Map<String, dynamic> payload) async =>
      _ops.add((seq: ++_seq, kind: kind, payload: jsonEncode(payload)));

  @override
  Future<List<({int seq, String kind, Map<String, dynamic> payload})>> ops() async => [
        for (final o in _ops)
          (seq: o.seq, kind: o.kind, payload: jsonDecode(o.payload) as Map<String, dynamic>),
      ];

  @override
  Future<void> removeOp(int seq) async => _ops.removeWhere((o) => o.seq == seq);

  @override
  Future<void> clear() async {
    _rows.clear();
    _meta.clear();
    _ops.clear();
  }

  @override
  Future<int> pendingCount() async => _rows.values.where((v) => v.pending).length;

  @override
  Future<void> close() async {}
}
