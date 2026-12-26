import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/models/models.dart';

/// A form field bound to a database column (`field()` entries of the legacy
/// `editors` object, with the column they write to).
class EditorField {
  const EditorField(this.spec, this.column);
  final FieldSpec spec;
  final String column;
}

/// One entry of the legacy `editors` config.
class EditorConf {
  const EditorConf({
    required this.title,
    required this.table,
    required this.fields,
    this.defaults,
    this.validate,
    this.fileKind,
  });
  final String title;
  final String table;
  final List<EditorField> Function(Services s) fields;
  final Rec Function(Services s)? defaults;

  /// Returns an error message to toast, or null.
  final String? Function(Rec x, Rec? old, bool hasFile)? validate;

  /// prepareUpload kind when the form has a file field.
  final String? fileKind;
}

EditorField _f(
  String name,
  String label,
  String column, {
  FieldType type = FieldType.text,
  List<(String, String)> options = const [],
  bool required = true,
}) => EditorField(FieldSpec(name, label, type: type, options: options, required: required), column);

List<(String, String)> _opts(List<String> xs) => [for (final x in xs) (x, x)];

/// `subjectOptions()`.
List<(String, String)> subjectOptions(Services s) => [
  ('', 'General'),
  for (final x in s.store.subjects) (x.id, x.name),
];

EditorField _subject(Services s, {bool required = false}) =>
    _f('subject', 'Subject', 'subject_id', type: FieldType.select, options: subjectOptions(s), required: required);

const _file = 'file';

/// Editor definitions, keyed like the legacy `editors` object.
final Map<String, EditorConf> editors = {
  'subjects': EditorConf(
    title: 'subject',
    table: T.subjects,
    fields: (s) => [
      _f('name', 'Subject name', 'name'),
      _f('teacher', 'Teacher', 'teacher', required: false),
      _f(
        'color',
        'Subject colour',
        'color',
        type: FieldType.select,
        options: [for (final t in UvTone.values) (t.name, t.label)],
      ),
    ],
  ),
  'classes': EditorConf(
    title: 'class',
    table: T.classes,
    fields: (s) => [
      _subject(s),
      _f('day', 'Day', 'weekday', type: FieldType.select, options: _opts(weekDays)),
      _f('start', 'Start time', 'start_time', type: FieldType.time),
      _f('end', 'End time', 'end_time', type: FieldType.time),
      _f('room', 'Room', 'room', required: false),
    ],
    defaults: (s) => {'weekday': weekdayIndex(s.nav.day), 'start_time': '09:00', 'end_time': '10:00'},
    validate: (x, _, _) =>
        (x['start_time'] as String).compareTo(x['end_time'] as String) >= 0 ? 'End time must follow start time.' : null,
  ),
  'tasks': EditorConf(
    title: 'task',
    table: T.tasks,
    fields: (s) => [
      _f('title', 'Task name', 'title'),
      _f('type', 'Category', 'type', type: FieldType.select, options: _opts(taskTypes)),
      _subject(s),
      _f('date', 'Deadline', 'due_date', type: FieldType.date),
      _f('details', 'Details', 'details', type: FieldType.textarea, required: false),
    ],
    defaults: (s) => {
      'type': (s.nav.taskFilter == 'All' || s.nav.taskFilter == 'Completed') ? 'Assignment' : s.nav.taskFilter,
      'due_date': today(),
      'done': false,
    },
  ),
  'doubts': EditorConf(
    title: 'question',
    table: T.doubts,
    fileKind: 'doubts',
    fields: (s) => [
      _f('title', 'Question', 'title', type: FieldType.textarea),
      _subject(s),
      _f('answer', 'Explanation / notes', 'answer', type: FieldType.textarea, required: false),
      _f(_file, 'Attach image', 'file_id', type: FieldType.file, required: false),
    ],
    defaults: (s) => {'done': false, 'asked_on': today()},
  ),
  'notes': EditorConf(
    title: 'note',
    table: T.notes,
    fileKind: 'notes',
    fields: (s) => [
      _f('title', 'Note title', 'title'),
      _subject(s),
      _f('details', 'Text note or description', 'details', type: FieldType.textarea, required: false),
      _f(_file, 'Upload document or picture', 'file_id', type: FieldType.file, required: false),
    ],
    defaults: (s) => {'subject_id': s.nav.noteFilter},
    validate: (x, _, hasFile) =>
        !hasFile && (x['details'] as String? ?? '').isEmpty ? 'Upload a file or write a note.' : null,
  ),
  'marks': EditorConf(
    title: 'marks',
    table: T.marks,
    fields: (s) => [
      _subject(s),
      _f('title', 'Assessment name', 'title'),
      _f(
        'type',
        'Assessment type',
        'type',
        type: FieldType.select,
        options: _opts(['Quiz', 'Assignment', 'Midterm', 'Final', 'Other']),
      ),
      _f('earned', 'Marks earned', 'earned', type: FieldType.number),
      _f('total', 'Maximum marks', 'total', type: FieldType.number),
    ],
    defaults: (s) => {'subject_id': s.nav.markFilter, 'earned': 0, 'total': 20},
    validate: (x, _, _) {
      final earned = x['earned'] as num, total = x['total'] as num;
      return (x['subject_id'] == null || !(total > 0) || earned > total)
          ? 'Choose a subject and enter valid marks.'
          : null;
    },
  ),
  'expenses': EditorConf(
    title: 'expense',
    table: T.expenses,
    fields: (s) => [
      _f('title', 'Expense name', 'title'),
      _f('category', 'Category', 'category', type: FieldType.select, options: _opts(expenseCategories)),
      _f('amount', 'Amount (PKR)', 'amount', type: FieldType.number),
      _f('date', 'Date', 'spent_on', type: FieldType.date),
    ],
    defaults: (s) => {'spent_on': today()},
    validate: (x, _, _) => (x['amount'] as num) > 0 ? null : 'Enter a positive amount.',
  ),
  'events': EditorConf(
    title: 'event',
    table: T.events,
    fields: (s) => [
      _f('title', 'Event name', 'title'),
      _f('date', 'Date', 'event_date', type: FieldType.date),
      _f('location', 'Location', 'location'),
      _f('details', 'Details', 'details', type: FieldType.textarea, required: false),
    ],
    defaults: (s) => {'event_date': today()},
  ),
  'groups': EditorConf(
    title: 'study group / assignment',
    table: T.groups,
    fields: (s) => [
      _f('title', 'Group or assignment name', 'title'),
      _subject(s),
      _f('members', 'Members (names)', 'members', type: FieldType.textarea, required: false),
      _f('date', 'Meeting or due date', 'meet_date', type: FieldType.date),
      _f('details', 'Agenda / responsibilities', 'details', type: FieldType.textarea, required: false),
    ],
    defaults: (s) => {'meet_date': today()},
  ),
  'polls': EditorConf(
    title: 'poll',
    table: T.polls,
    fields: (s) => [
      _f('title', 'Question', 'title'),
      _f('optionsText', 'Options (one per line)', 'options_text', type: FieldType.textarea),
    ],
    defaults: (s) => {'votes': <String, dynamic>{}},
    validate: (x, _, _) => Poll(x).options.length < 2 ? 'Enter at least two options.' : null,
  ),
  'lost': EditorConf(
    title: 'lost or found item',
    table: T.lost,
    fileKind: 'lost',
    fields: (s) => [
      _f('title', 'Item', 'title'),
      _f('type', 'Status', 'status', type: FieldType.select, options: _opts(['Lost', 'Found', 'Recovered'])),
      _f('location', 'Location', 'location'),
      _f('details', 'Description', 'details', type: FieldType.textarea, required: false),
      _f('contact', 'Contact details (optional)', 'contact', required: false),
      _f('date', 'Date', 'item_date', type: FieldType.date),
      _f(_file, 'Upload item photo', 'file_id', type: FieldType.file, required: false),
    ],
    defaults: (s) => {'item_date': today()},
  ),
  'friends': EditorConf(
    title: 'friend',
    table: T.friends,
    fields: (s) => [
      _f('title', 'Name', 'name'),
      _f('details', 'Contact or notes', 'details', type: FieldType.textarea, required: false),
    ],
  ),
  'bucket': EditorConf(
    title: 'bucket list goal',
    table: T.bucket,
    fields: (s) => [
      _f('title', 'Experience or goal', 'title'),
      _f('details', 'Notes', 'details', type: FieldType.textarea, required: false),
    ],
    defaults: (s) => {'done': false},
  ),
  'memories': EditorConf(
    title: 'memory',
    table: T.memories,
    fileKind: 'memories',
    fields: (s) => [
      _f('title', 'Memory title', 'title'),
      _f('date', 'Date', 'memory_date', type: FieldType.date),
      _f('details', 'Caption', 'caption', type: FieldType.textarea, required: false),
      _f(_file, 'Photo', 'file_id', type: FieldType.file, required: false),
    ],
    defaults: (s) => {'memory_date': today()},
  ),
};

/// Converts a stored column value to what the form shows.
Object? _toForm(EditorField f, Object? v) {
  if (f.column == 'weekday' && v is num) return weekdayName(v.toInt());
  if (f.column == 'subject_id') return v ?? '';
  return v;
}

/// Converts a form value to the stored column value.
Object? _fromForm(EditorField f, Object? v) {
  final s = (v ?? '').toString().trim();
  if (f.column == 'weekday') return weekdayIndex(s);
  if (f.column == 'subject_id') return s.isEmpty ? null : s;
  switch (f.spec.type) {
    case FieldType.number:
      return num.tryParse(s) ?? 0; // JS Number('') === 0
    case FieldType.date:
      return s.isEmpty ? null : s;
    default:
      return s;
  }
}

/// `openEditor(collection, key, over)` / `edit(c, k)`.
Future<void> openEditor(BuildContext context, String collection, {String? id, Rec over = const {}}) {
  final s = context.svc;
  final conf = editors[collection]!;
  final old = s.store.row(conf.table, id);
  final base = <String, dynamic>{...?conf.defaults?.call(s), ...?old, ...over};
  final fields = conf.fields(s);
  return showFormModal(
    context,
    title: '${old != null ? 'Edit' : 'Add'} ${conf.title}',
    fields: [for (final f in fields) f.spec],
    values: {for (final f in fields) f.spec.name: _toForm(f, base[f.column])},
    onSubmit: (values) async {
      final x = <String, dynamic>{...base, 'id': old?['id'] ?? newId()};
      PickedFile? picked;
      for (final f in fields) {
        if (f.spec.type == FieldType.file) {
          picked = values[f.spec.name] as PickedFile?;
          continue;
        }
        x[f.column] = _fromForm(f, values[f.spec.name]);
      }
      final hasFile = picked != null || (x['file_id'] as String?) != null;
      final err = conf.validate?.call(x, old, hasFile);
      if (err != null) {
        toast(err);
        return false;
      }
      if (collection == 'polls' && old != null && x['options_text'] != old['options_text']) {
        x['votes'] = <String, dynamic>{};
      }
      if (picked != null && conf.fileKind != null) {
        final previous = x['file_id'] as String?;
        x['file_id'] = await s.files.put(picked, conf.fileKind!);
        if (previous != null) await s.files.delete(previous);
      }
      await s.store.save(conf.table, x);
      toast('Saved');
      return true;
    },
  );
}

/// Collections whose items can be published to the feed (upgrade.js remove()).
const _publishable = {'notes': 'notes', 'lost': 'lost', 'events': 'events', 'classes': 'classes'};

/// `remove(collection, key)`.
Future<void> removeItem(BuildContext context, String collection, String id) async {
  final s = context.svc;
  final conf = editors[collection]!;
  final shared = _publishable.containsKey(collection);
  final ok = await confirmDialog(
    context,
    shared ? 'Delete the item and remove its shared listing?' : 'Delete this item?',
  );
  if (!ok) return;
  final row = s.store.row(conf.table, id);
  if (row == null) return;
  if (shared) await s.store.db.addOp('feed.unpublish', {'kind': _publishable[collection], 'ref_id': id});
  if (row['file_id'] != null) await s.files.delete(row['file_id'] as String);
  await s.store.delete(conf.table, id);
  toast('Deleted');
}

/// `toggle(collection, key)` for `done` flags.
Future<void> toggleDone(BuildContext context, String table, String id) async {
  final s = context.svc;
  final row = s.store.row(table, id);
  if (row == null) return;
  final done = !(row['done'] == true);
  await s.store.save(table, {...row, 'done': done});
  toast(done ? 'Marked complete' : 'Marked pending');
}
