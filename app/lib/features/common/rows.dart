import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/uv.dart';
import '../../data/models/models.dart';
import '../editors/editors.dart';

/// Row builders shared by several pages (`rowTask`, `rowClass`,
/// `modActions` in app.js).

List<Widget> modActions(BuildContext context, String collection, String id) => [
      MiniButton('Edit', () => openEditor(context, collection, id: id)),
      MiniButton('Delete', () => removeItem(context, collection, id)),
    ];

class TaskRow extends StatelessWidget {
  const TaskRow(this.task, {super.key});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return ItemRow(
      title: task.title,
      done: task.done,
      leading: CheckBox(done: task.done, onTap: () => toggleDone(context, T.tasks, task.id)),
      details: [Small('${s.store.subjectName(task.subjectId)} · ${task.type} · ${fmtDate(task.date)}')],
      actions: modActions(context, 'tasks', task.id),
    );
  }
}

class ClassRow extends StatelessWidget {
  const ClassRow(this.slot, {super.key, this.actions});
  final ClassSlot slot;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return ItemRow(
      title: s.store.subjectName(slot.subjectId),
      tone: UvTone.parse(s.store.subjectColor(slot.subjectId)).color,
      icon: '▤',
      details: [Small('${fmtTime(slot.start)} – ${fmtTime(slot.end)}${slot.room.isNotEmpty ? ' · ${slot.room}' : ''}')],
      actions: actions ?? modActions(context, 'classes', slot.id),
    );
  }
}
