import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../files/file_service.dart';

import '../models/models.dart';
import '../sync/remote_api.dart';
import '../sync/sync_engine.dart';

/// [RemoteApi] backed by Supabase PostgREST + Storage. Row-level security
/// on the server scopes every query to the signed-in student.
class SupabaseRemote implements RemoteApi {
  SupabaseRemote(this.client, {required this.readCached});
  final SupabaseClient client;

  /// Reads a cached file for queued uploads (provided by FileService).
  final Future<Uint8List?> Function(String fileId) readCached;

  static const bucket = 'user-files';

  String get _uid {
    final id = client.auth.currentUser?.id;
    if (id == null) throw const SyncOffline();
    return id;
  }

  @override
  Future<Rec> upsert(String table, Rec row) async {
    _uid;
    final clean = Map<String, dynamic>.of(row)..remove('updated_at');
    final res = await client.from(table).upsert(clean).select().single();
    return res;
  }

  @override
  Future<Rec> updateProfile(Rec changes) async {
    final res = await client.from(T.profiles).update(changes).eq('id', _uid).select().single();
    return res;
  }

  @override
  Future<List<Rec>> changedSince(String table, String? sinceIso, {int limit = 500}) async {
    _uid;
    var q = client.from(table).select();
    if (sinceIso != null) q = q.gt('updated_at', sinceIso);
    final res = await q.order('updated_at', ascending: true).limit(limit);
    return List<Rec>.from(res);
  }

  @override
  Future<Rec?> fetchProfile() async {
    return client.from(T.profiles).select().eq('id', _uid).maybeSingle();
  }

  @override
  Future<void> runOp(String kind, Map<String, dynamic> payload) async {
    _uid;
    switch (kind) {
      case 'storage.upload':
        final bytes = await readCached(payload['file_id'] as String);
        if (bytes == null) return; // cache cleared: nothing left to upload
        await client.storage
            .from(bucket)
            .uploadBinary(
              payload['path'] as String,
              bytes,
              fileOptions: FileOptions(contentType: payload['mime'] as String, upsert: true),
            );
      case 'storage.remove':
        await client.storage.from(bucket).remove([payload['path'] as String]);
      case 'feed.unpublish':
        await client
            .from('feed_posts')
            .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
            .eq('kind', payload['kind'] as String)
            .eq('ref_id', payload['ref_id'] as String);
      default:
        // Unknown op from a newer app version: drop it rather than block the queue.
        break;
    }
  }
}

/// [BlobStore] on the `user-files` bucket.
class SupabaseBlobStore implements BlobStore {
  SupabaseBlobStore(this.client);
  final SupabaseClient client;

  @override
  Future<void> upload(String path, Uint8List bytes, String mime) => client.storage
      .from(SupabaseRemote.bucket)
      .uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime, upsert: true));

  @override
  Future<Uint8List> download(String path) => client.storage.from(SupabaseRemote.bucket).download(path);
}
