import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';

/// Shows an uploaded image (`data-file-img` + `hydrateImages()` in app.js).
/// Bytes are cached in memory so page re-renders do not flicker.
class StoredImage extends StatefulWidget {
  const StoredImage(this.fileId, {super.key, this.maxHeight = 220, this.fit = BoxFit.contain, this.photo = true});
  final String fileId;
  final double maxHeight;
  final BoxFit fit;

  /// `.photo-item` styling (grey backdrop, rounded, 9px margins).
  final bool photo;

  static final Map<String, Uint8List> _cache = {};

  @override
  State<StoredImage> createState() => _StoredImageState();
}

class _StoredImageState extends State<StoredImage> {
  Uint8List? bytes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(StoredImage old) {
    super.didUpdateWidget(old);
    if (old.fileId != widget.fileId) _load();
  }

  Future<void> _load() async {
    final cached = StoredImage._cache[widget.fileId];
    if (cached != null) {
      bytes = cached;
      return;
    }
    final b = await context.svc.files.bytes(widget.fileId);
    if (b == null || !mounted) return;
    StoredImage._cache[widget.fileId] = b;
    setState(() => bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final img = bytes == null
        ? const SizedBox(height: 120)
        : Image.memory(bytes!, fit: widget.fit, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox());
    if (!widget.photo) return img;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      margin: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(color: UvColors.photoBg, borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: img,
    );
  }
}
