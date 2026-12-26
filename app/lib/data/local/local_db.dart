import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// A locally stored row plus its sync bookkeeping.
class LocalRow {
  LocalRow(this.table, this.data, {required this.pending});
  final String table;
  final Rec data;
  final bool pending;
  String get id => data['id'] as String;
}

/// On-device store: the source of truth for the UI (offline-first).
///
/// Every user row is kept as JSON keyed by (table, id), with a `pending`
/// flag for unsynced edits, plus a key/value `meta` area and an ordered
/// queue of remote operations. Data volumes per student are small (hundreds
/// of rows), so filtering happens in memory and one generic sync path serves
/// all tables.
abstract interface class LocalDb {
  /// Opens the on-device SQLite database.
  static Future<LocalDb> open({DatabaseFactory? factory, String? path, bool singleInstance = true}) =>
      SqliteLocalDb.open(factory: factory, path: path, singleInstance: singleInstance);

  Future<List<LocalRow>> loadAll();

  /// Writes a row changed on this device; it will be pushed on next sync.
  Future<void> putLocal(String table, Rec data);

  /// Writes a row received from the server unless a local edit is pending.
  /// Returns true if the row was applied.
  Future<bool> putRemote(String table, Rec data);

  Future<List<LocalRow>> pending();

  /// Marks a pushed row as synced with the server's copy, unless it was
  /// edited again while the push was in flight. Returns true if applied.
  Future<bool> markSynced(String table, Rec sent, Rec server);

  Future<String?> getMeta(String key);
  Future<void> setMeta(String key, String value);

  Future<void> addOp(String kind, Map<String, dynamic> payload);
  Future<List<({int seq, String kind, Map<String, dynamic> payload})>> ops();
  Future<void> removeOp(int seq);

  /// Wipes everything (logout / account deletion).
  Future<void> clear();
  Future<int> pendingCount();
  Future<void> close();
}

/// [LocalDb] on SQLite (sqflite).
class SqliteLocalDb implements LocalDb {
  SqliteLocalDb._(this._db);
  final Database _db;

  static const _schemaVersion = 1;

  /// Opens (or creates) the database. Pass [factory] / [path] in tests
  /// (e.g. sqflite_common_ffi with `inMemoryDatabasePath`).
  static Future<SqliteLocalDb> open({DatabaseFactory? factory, String? path, bool singleInstance = true}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'universe.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        singleInstance: singleInstance,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE records(
              tbl TEXT NOT NULL,
              id TEXT NOT NULL,
              data TEXT NOT NULL,
              pending INTEGER NOT NULL DEFAULT 0,
              PRIMARY KEY (tbl, id))''');
          await db.execute('CREATE INDEX records_pending ON records(pending) WHERE pending = 1');
          await db.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
          // Remote operations that are not plain row upserts (storage deletes,
          // feed unpublish…), replayed in order when online.
          await db.execute('''
            CREATE TABLE ops(
              seq INTEGER PRIMARY KEY AUTOINCREMENT,
              kind TEXT NOT NULL,
              payload TEXT NOT NULL)''');
        },
      ),
    );
    return SqliteLocalDb._(db);
  }

  @override
  Future<List<LocalRow>> loadAll() async {
    final rows = await _db.query('records');
    return rows
        .map((r) => LocalRow(r['tbl'] as String, jsonDecode(r['data'] as String) as Rec, pending: r['pending'] == 1))
        .toList();
  }

  /// Writes a row changed on this device; it will be pushed on next sync.
  @override
  Future<void> putLocal(String table, Rec data) => _db.insert('records', {
    'tbl': table,
    'id': data['id'],
    'data': jsonEncode(data),
    'pending': 1,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Writes a row received from the server, unless a local edit is pending
  /// (the local edit wins and will overwrite the server on push).
  /// Returns true if the row was applied.
  @override
  Future<bool> putRemote(String table, Rec data) async {
    return _db.transaction((txn) async {
      final existing = await txn.query(
        'records',
        columns: ['pending'],
        where: 'tbl = ? AND id = ?',
        whereArgs: [table, data['id']],
      );
      if (existing.isNotEmpty && existing.first['pending'] == 1) return false;
      await txn.insert('records', {
        'tbl': table,
        'id': data['id'],
        'data': jsonEncode(data),
        'pending': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return true;
    });
  }

  @override
  Future<List<LocalRow>> pending() async {
    final rows = await _db.query('records', where: 'pending = 1');
    return rows
        .map((r) => LocalRow(r['tbl'] as String, jsonDecode(r['data'] as String) as Rec, pending: true))
        .toList();
  }

  /// Marks a pushed row as synced, storing the server's version — but only
  /// if it was not edited again while the push was in flight.
  @override
  Future<bool> markSynced(String table, Rec sent, Rec server) async {
    return _db.transaction((txn) async {
      final cur = await txn.query(
        'records',
        columns: ['data'],
        where: 'tbl = ? AND id = ?',
        whereArgs: [table, sent['id']],
      );
      if (cur.isEmpty || cur.first['data'] != jsonEncode(sent)) return false;
      await txn.update(
        'records',
        {'data': jsonEncode(server), 'pending': 0},
        where: 'tbl = ? AND id = ?',
        whereArgs: [table, sent['id']],
      );
      return true;
    });
  }

  @override
  Future<String?> getMeta(String key) async {
    final r = await _db.query('meta', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  @override
  Future<void> setMeta(String key, String value) =>
      _db.insert('meta', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> addOp(String kind, Map<String, dynamic> payload) =>
      _db.insert('ops', {'kind': kind, 'payload': jsonEncode(payload)});

  @override
  Future<List<({int seq, String kind, Map<String, dynamic> payload})>> ops() async {
    final r = await _db.query('ops', orderBy: 'seq');
    return r
        .map(
          (o) => (
            seq: o['seq'] as int,
            kind: o['kind'] as String,
            payload: jsonDecode(o['payload'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  @override
  Future<void> removeOp(int seq) => _db.delete('ops', where: 'seq = ?', whereArgs: [seq]);

  /// Wipes everything (logout / account deletion).
  @override
  Future<void> clear() async {
    await _db.delete('records');
    await _db.delete('meta');
    await _db.delete('ops');
  }

  @override
  Future<int> pendingCount() async =>
      Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM records WHERE pending = 1')) ?? 0;

  @override
  Future<void> close() => _db.close();
}
