import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/widgets/dialogs.dart';

/// Encodes images; the app uses the platform encoder, tests use a fake.
abstract class ImageCodec {
  /// Pixel size of an encoded image.
  Future<({int width, int height})> size(Uint8List bytes);

  /// Re-encodes as WebP at [quality] (0–1), scaled to exactly [width]×[height].
  Future<Uint8List> webp(Uint8List bytes, {required int width, required int height, required double quality});
}

/// A file ready to store: possibly compressed, with its final name and type.
class PreparedFile {
  PreparedFile(this.name, this.mime, this.bytes);
  final String name;
  final String mime;
  final Uint8List bytes;
  int get size => bytes.length;
}

const _mb = 1024 * 1024;
const _kb = 1024;

/// Upload kinds whose file must be a photo (`imageOnly` in upgrade.js).
const imageOnlyKinds = {'profile', 'lost', 'memories', 'doubts'};

/// Port of `prepareUpload(file, kind)` from legacy upgrade.js: same limits,
/// same targets, same messages.
Future<PreparedFile> prepareUpload(PickedFile file, String kind, ImageCodec codec) async {
  const images = {'image/jpeg', 'image/png', 'image/webp'};
  final isImage = images.contains(file.mime);
  final imageOnly = imageOnlyKinds.contains(kind);
  if (!isImage) {
    if (imageOnly || !{'application/pdf', 'text/plain'}.contains(file.mime)) {
      throw UserError('Use a JPG, PNG or WebP image${imageOnly ? '.' : ', PDF or plain text file.'}');
    }
    if (file.size > 12 * _mb) throw const UserError('PDF and text files must be 12 MB or smaller.');
    return PreparedFile(file.name, file.mime, await file.read());
  }
  if (file.size > 35 * _mb) throw const UserError('Original photo must be under 35 MB.');

  final text = kind == 'notes' || kind == 'doubts';
  final target = switch (kind) {
    'profile' => 180 * _kb,
    'lost' => 500 * _kb,
    'memories' => 900 * _kb,
    _ => 2 * _mb,
  };
  final maxDim = text
      ? 2800
      : switch (kind) {
          'profile' => 512,
          'lost' => 1400,
          _ => 1800,
        };
  final hard = text
      ? 8 * _mb
      : switch (kind) {
          'profile' => 350 * _kb,
          'lost' => 800 * _kb,
          _ => 2 * _mb,
        };

  final original = await file.read();
  final dims = await codec.size(original);
  final scale = math.min(1.0, maxDim / math.max(dims.width, dims.height));
  var w = math.max(1, (dims.width * scale).round());
  var h = math.max(1, (dims.height * scale).round());

  Future<Uint8List> make(double q) => codec.webp(original, width: w, height: h, quality: q);

  var b = await make(text ? .94 : .85);
  if (!text) {
    for (var q = .78; b.length > target && q >= .46; q -= .08) {
      b = await make(q);
    }
    if (b.length > hard) {
      final f = math.sqrt(target / b.length);
      w = math.max(1, (w * f).floor());
      h = math.max(1, (h * f).floor());
      b = await make(.75);
    }
  } else if (file.size < b.length && file.size <= hard) {
    // Readable study images: keep the original when it is already smaller.
    return PreparedFile(file.name, file.mime, original);
  }
  if (b.length > hard) {
    throw const UserError(
      'Image is too large to preserve readable quality. Split the notes into separate pages or upload a PDF.',
    );
  }
  final base = file.name.contains('.') ? file.name.substring(0, file.name.lastIndexOf('.')) : file.name;
  return PreparedFile('$base.webp', 'image/webp', b);
}
