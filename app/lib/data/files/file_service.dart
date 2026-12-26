import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../models/models.dart';
import '../store.dart';
import '../sync/sync_engine.dart';
import 'upload_rules.dart';

/// Remote blob storage (Supabase Storage bucket `user-files`).
abstract class BlobStore {
  Future<void> upload(String path, Uint8List bytes, String mime);
  Future<Uint8List> download(String path);
}

/// Stores, caches, opens and shares the student's files.
///
/// Files are uploaded to the bucket at `<user_id>/<file_id>` (the replacement
/// for the legacy IndexedDB / server DATA_DIR) and cached on the device so
/// each file is downloaded at most once. When offline, an upload is queued
/// and retried by the sync engine.
class FileService {
  FileService({
    required this.store,
    required this.blobs,
    required this.cacheDir,
    required this.userId,
    ImageCodec? codec,
  }) : codec = codec ?? PlatformImageCodec();

  final AppStore store;
  final BlobStore blobs;
  final Directory cacheDir;
  final String? Function() userId;
  final ImageCodec codec;

  File _cached(String fileId) => File(p.join(cacheDir.path, fileId));

  /// Validates/compresses [picked], caches it, uploads it (or queues the
  /// upload when offline) and records its metadata. Returns the file id.
  Future<String> put(PickedFile picked, String kind, {String? replaceId}) async {
    final uid = userId();
    if (uid == null) throw const UserError('Sign in to upload files.');
    final prepared = await prepareUpload(picked, kind, codec);
    final id = replaceId ?? newId();
    final path = '$uid/$id';
    await cacheDir.create(recursive: true);
    await _cached(id).writeAsBytes(prepared.bytes, flush: true);
    try {
      await blobs.upload(path, prepared.bytes, prepared.mime);
    } catch (e) {
      if (!isNetworkError(e)) {
        await _cached(id).delete().catchError((_) => File(''));
        throw UserError(_uploadMessage(e));
      }
      await store.db.addOp('storage.upload', {'path': path, 'file_id': id, 'mime': prepared.mime});
    }
    await store.save(T.files, {
      'id': id,
      'path': path,
      'name': prepared.name,
      'mime': prepared.mime,
      'size': prepared.size,
      'kind': kind,
    });
    return id;
  }

  /// Local copy of a file, downloading it if needed. Null when unavailable.
  Future<File?> local(String? fileId) async {
    final meta = store.file(fileId);
    if (meta == null) return null;
    final f = _cached(meta.id);
    if (await f.exists()) return f;
    try {
      final bytes = await blobs.download(meta.path);
      await cacheDir.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
      return f;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> bytes(String? fileId) async => (await local(fileId))?.readAsBytes();

  /// `openFile(key)`: opens in the system viewer (PDF reader, gallery…).
  Future<void> open(String? fileId) async {
    final meta = store.file(fileId);
    final f = await local(fileId);
    if (meta == null || f == null) {
      toast('File not available on this device.');
      return;
    }
    // Open a copy with the original file name so viewers show it nicely.
    final named = File(p.join(cacheDir.path, 'open', meta.name));
    await named.parent.create(recursive: true);
    await f.copy(named.path);
    final res = await OpenFilex.open(named.path, type: meta.mime);
    if (res.type != ResultType.done) toast('Unable to open file');
  }

  /// `shareFile(key)`: Android share sheet.
  Future<void> share(String? fileId) async {
    final meta = store.file(fileId);
    final f = await local(fileId);
    if (meta == null || f == null) {
      toast('Upload a file first.');
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path, mimeType: meta.mime, name: meta.name)],
          title: meta.name,
        ),
      );
    } catch (_) {
      toast("Sharing isn't available here.");
    }
  }

  /// `fileDelete(key)`: removes metadata, the cached copy and the stored blob.
  Future<void> delete(String? fileId) async {
    final meta = store.file(fileId);
    if (meta == null) return;
    await store.delete(T.files, meta.id);
    await store.db.addOp('storage.remove', {'path': meta.path});
    final f = _cached(meta.id);
    if (await f.exists()) await f.delete();
  }

  /// Wipes the on-device cache (logout).
  Future<void> clearCache() async {
    if (await cacheDir.exists()) await cacheDir.delete(recursive: true);
  }

  static String _uploadMessage(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('row-level security') || s.contains('403') || s.contains('unauthorized')) {
      return 'Storage limit reached. Delete some files to upload more.';
    }
    if (s.contains('413') || s.contains('too large') || s.contains('maximum allowed size')) {
      return 'PDF and text files must be 12 MB or smaller.';
    }
    if (s.contains('mime') || s.contains('415')) return 'Use a JPG, PNG or WebP image, PDF or plain text file.';
    return 'Upload failed. Please try again.';
  }
}

/// [ImageCodec] using the platform image decoder + Android WebP encoder.
class PlatformImageCodec implements ImageCodec {
  @override
  Future<({int width, int height})> size(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    final r = (width: desc.width, height: desc.height);
    desc.dispose();
    buffer.dispose();
    return r;
  }

  @override
  Future<Uint8List> webp(Uint8List bytes, {required int width, required int height, required double quality}) {
    // The plugin scales by min(w/minWidth, h/minHeight), so passing the exact
    // target size yields exactly that size.
    return FlutterImageCompress.compressWithList(
      bytes,
      minWidth: width,
      minHeight: height,
      quality: (quality * 100).round(),
      format: CompressFormat.webp,
    );
  }
}
