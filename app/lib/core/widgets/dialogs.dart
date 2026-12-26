import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import 'uv.dart';

// ───────────────────────────── toast ─────────────────────────────

/// Message currently shown by the toast layer (`#toast` in index.html).
final toastMessage = ValueNotifier<String?>(null);
Timer? _toastTimer;

/// `toast(msg)` — shows for 2.4 s like the web app.
void toast(String msg) {
  toastMessage.value = msg;
  _toastTimer?.cancel();
  _toastTimer = Timer(const Duration(milliseconds: 2400), () => toastMessage.value = null);
}

class ToastLayer extends StatelessWidget {
  const ToastLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final bottom = 86 + MediaQuery.paddingOf(context).bottom;
    return ValueListenableBuilder<String?>(
      valueListenable: toastMessage,
      builder: (context, msg, _) => Positioned(
        left: 0,
        right: 0,
        bottom: bottom,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: msg == null ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Center(
              child: Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .9),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 18),
                decoration: BoxDecoration(color: UvColors.toast, borderRadius: BorderRadius.circular(13)),
                child: Text(
                  msg ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16, decoration: TextDecoration.none),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── confirm ─────────────────────────────

/// Replacement for the browser `confirm()` prompts.
Future<bool> confirmDialog(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierColor: UvColors.backdrop,
    builder: (ctx) => AlertDialog(
      backgroundColor: UvColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Text(message, style: UvText.body),
      actions: [
        UvButton.secondary('Cancel', () => Navigator.pop(ctx, false)),
        UvButton('OK', () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  return ok ?? false;
}

// ───────────────────────────── picked files ─────────────────────────────

/// A file chosen by the student, before it is processed/uploaded.
class PickedFile {
  PickedFile({required this.name, required this.mime, required this.size, required this.read});
  final String name;
  final String mime;
  final int size;
  final Future<Uint8List> Function() read;
}

/// Same accept list as the legacy `<input type=file>`.
const acceptedExtensions = ['jpg', 'jpeg', 'png', 'webp', 'pdf', 'txt'];

String mimeFor(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'txt' => 'text/plain',
    _ => 'application/octet-stream',
  };
}

/// Opens the system picker. Replaceable in tests.
Future<PickedFile?> Function() pickFile = () async {
  final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: acceptedExtensions);
  if (f == null) return null;
  return PickedFile(name: f.name, mime: mimeFor(f.name), size: await f.length() ?? 0, read: f.readAsBytes);
};

// ───────────────────────────── form modal ─────────────────────────────

enum FieldType { text, textarea, select, date, time, number, tel, file }

/// `field(name, label, type, options, required)` from app.js.
class FieldSpec {
  const FieldSpec(this.name, this.label, {this.type = FieldType.text, this.options = const [], this.required = true});
  final String name;
  final String label;
  final FieldType type;

  /// (value, label) pairs for selects.
  final List<(String, String)> options;
  final bool required;
}

/// Values entered in a [showFormModal]; files arrive as [PickedFile].
typedef FormValues = Map<String, Object?>;

/// `showModal(title, fields, values, callback)`. [onSubmit] returns false to
/// keep the dialog open (validation failed); thrown errors become toasts.
Future<void> showFormModal(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  Map<String, Object?> values = const {},
  required Future<bool> Function(FormValues values) onSubmit,
  Widget? body,
  bool showActions = true,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: UvColors.backdrop,
    builder: (_) => _FormModal(
      title: title,
      fields: fields,
      values: values,
      onSubmit: onSubmit,
      body: body,
      showActions: showActions,
    ),
  );
}

/// Modal with custom content and no Save button (calculator history, install info…).
Future<void> showInfoModal(BuildContext context, {required String title, required Widget body}) =>
    showFormModal(context, title: title, fields: const [], body: body, onSubmit: (_) async => true);

class _FormModal extends StatefulWidget {
  const _FormModal({
    required this.title,
    required this.fields,
    required this.values,
    required this.onSubmit,
    this.body,
    required this.showActions,
  });
  final String title;
  final List<FieldSpec> fields;
  final Map<String, Object?> values;
  final Future<bool> Function(FormValues) onSubmit;
  final Widget? body;
  final bool showActions;

  @override
  State<_FormModal> createState() => _FormModalState();
}

class _FormModalState extends State<_FormModal> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, String?> _choice = {};
  PickedFile? _file;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final v = widget.values[f.name];
      final s = v == null ? '' : (v is num ? jsNum(v) : v.toString());
      switch (f.type) {
        case FieldType.select:
          final valid = f.options.any((o) => o.$1 == s);
          _choice[f.name] = valid ? s : (f.options.isEmpty ? null : f.options.first.$1);
        case FieldType.date:
        case FieldType.time:
          _choice[f.name] = s.isEmpty ? null : (f.type == FieldType.time ? hhmm(s) : s);
        case FieldType.file:
          break;
        default:
          _text[f.name] = TextEditingController(text: s);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  FormValues _collect() => {
    for (final f in widget.fields)
      f.name: switch (f.type) {
        FieldType.select || FieldType.date || FieldType.time => _choice[f.name] ?? '',
        FieldType.file => _file,
        _ => _text[f.name]!.text,
      },
  };

  Future<void> _submit() async {
    // HTML `required` attributes blocked submission on the web.
    for (final f in widget.fields) {
      if (!f.required || f.type == FieldType.file) continue;
      final v = _collect()[f.name];
      if (v == null || v.toString().trim().isEmpty) {
        toast('Please complete ${f.label}');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      final ok = await widget.onSubmit(_collect());
      if (ok && mounted) Navigator.of(context).pop();
    } catch (e) {
      toast(e is UserError ? e.message : 'Could not save');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: UvColors.cream,
      insetPadding: EdgeInsets.symmetric(horizontal: size.width * .04, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 490, maxHeight: size.height * .85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.title, style: UvText.h2)),
                  _CloseButton(onTap: () => Navigator.of(context).pop()),
                ],
              ),
              for (final f in widget.fields) ...[FieldLabel(f.label), _input(f)],
              ?widget.body,
              if (widget.showActions)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      UvButton.secondary('Cancel', () => Navigator.of(context).pop()),
                      const SizedBox(width: 10),
                      UvButton('Save', _busy ? null : _submit),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(FieldSpec f) {
    switch (f.type) {
      case FieldType.select:
        return DropdownButtonFormField<String>(
          initialValue: _choice[f.name],
          isExpanded: true,
          dropdownColor: UvColors.paper,
          items: [for (final o in f.options) DropdownMenuItem(value: o.$1, child: Text(o.$2))],
          onChanged: (v) => setState(() => _choice[f.name] = v),
        );
      case FieldType.textarea:
        return TextField(controller: _text[f.name], minLines: 3, maxLines: 8, keyboardType: TextInputType.multiline);
      case FieldType.number:
        return TextField(controller: _text[f.name], keyboardType: const TextInputType.numberWithOptions(decimal: true));
      case FieldType.tel:
        return TextField(controller: _text[f.name], keyboardType: TextInputType.phone);
      case FieldType.date:
        final v = _choice[f.name];
        return _PickerField(
          text: v == null || v.isEmpty ? 'mm/dd/yyyy' : _usDate(v),
          placeholder: v == null || v.isEmpty,
          onTap: () async {
            final init = DateTime.tryParse(v ?? '') ?? DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: init,
              firstDate: DateTime(1900),
              lastDate: DateTime(2100),
            );
            if (d != null) setState(() => _choice[f.name] = localDate(d));
          },
          onClear: f.required || v == null ? null : () => setState(() => _choice[f.name] = null),
        );
      case FieldType.time:
        final v = _choice[f.name];
        return _PickerField(
          text: v == null || v.isEmpty ? '--:-- --' : fmtTime(v),
          placeholder: v == null || v.isEmpty,
          onTap: () async {
            final parts = (v ?? '09:00').split(':');
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
            );
            if (t != null) {
              setState(
                () => _choice[f.name] = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
              );
            }
          },
        );
      case FieldType.file:
        return Row(
          children: [
            UvButton.secondary('Choose file', () async {
              final picked = await pickFile();
              if (picked != null) setState(() => _file = picked);
            }),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_file?.name ?? 'No file chosen', style: UvText.small, overflow: TextOverflow.ellipsis),
            ),
          ],
        );
      case FieldType.text:
        return TextField(controller: _text[f.name]);
    }
  }

  String _usDate(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[1]}/${p[2]}/${p[0]}' : iso;
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({required this.text, required this.onTap, this.placeholder = false, this.onClear});
  final String text;
  final VoidCallback onTap;
  final bool placeholder;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: UvColors.paper,
          border: Border.all(color: UvColors.inputBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(child: Text(text, style: placeholder ? UvText.small : UvText.body)),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Text('×', style: TextStyle(fontSize: 20, color: UvColors.muted)),
              ),
          ],
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Close',
      child: Material(
        color: UvColors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: UvColors.line),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: const SizedBox(
            width: 42,
            height: 42,
            child: Center(child: Text('×', style: TextStyle(fontSize: 21))),
          ),
        ),
      ),
    );
  }
}

/// An error whose message is meant for the student (shown as a toast).
class UserError implements Exception {
  const UserError(this.message);
  final String message;
  @override
  String toString() => message;
}
