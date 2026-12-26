/// Typed, zero-cost views over the row maps stored locally and in Supabase.
///
/// Keys are exactly the Postgres column names (see supabase/migrations), so a
/// row can be synced without any mapping layer. Every user-owned row also has
/// `id`, `user_id`, `created_at`, `updated_at` and `deleted_at`.
library;

typedef Rec = Map<String, dynamic>;

/// Remote/local table names.
abstract final class T {
  static const subjects = 'subjects';
  static const classes = 'classes';
  static const tasks = 'tasks';
  static const doubts = 'doubts';
  static const notes = 'notes';
  static const marks = 'marks';
  static const expenses = 'expenses';
  static const budgets = 'budgets';
  static const events = 'events';
  static const groups = 'study_groups';
  static const polls = 'polls';
  static const lost = 'lost_items';
  static const friends = 'friends';
  static const bucket = 'bucket_items';
  static const memories = 'memories';
  static const sessions = 'focus_sessions';
  static const suggestions = 'suggestions';
  static const files = 'files';
  static const profiles = 'profiles';

  /// Tables synced with the generic upsert path (profiles is special-cased).
  static const synced = [
    subjects,
    classes,
    tasks,
    files,
    doubts,
    notes,
    marks,
    expenses,
    budgets,
    events,
    groups,
    polls,
    lost,
    friends,
    bucket,
    memories,
    sessions,
    suggestions,
  ];
}

String _s(Object? v) => v?.toString() ?? '';
String? _ns(Object? v) => (v == null || v.toString().isEmpty) ? null : v.toString();
num _n(Object? v) => v is num ? v : num.tryParse(_s(v)) ?? 0;
bool _b(Object? v) => v == true || v == 1 || v == 'true';

extension type Subject(Rec m) {
  String get id => m['id'];
  String get name => _s(m['name']);
  String get teacher => _s(m['teacher']);
  String get color => _s(m['color']).isEmpty ? 'lav' : _s(m['color']);
}

extension type ClassSlot(Rec m) {
  String get id => m['id'];
  String? get subjectId => _ns(m['subject_id']);
  int get weekday => _n(m['weekday']).toInt();
  String get start => _s(m['start_time']);
  String get end => _s(m['end_time']);
  String get room => _s(m['room']);
}

/// Task categories, in the order the legacy UI lists them.
const taskTypes = ['Class', 'Assignment', 'Quiz', 'Exam', 'Preparation'];

extension type Task(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String get type => _s(m['type']);
  String? get subjectId => _ns(m['subject_id']);
  String? get date => _ns(m['due_date']);
  String get details => _s(m['details']);
  bool get done => _b(m['done']);
}

extension type Doubt(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String? get subjectId => _ns(m['subject_id']);
  String get answer => _s(m['answer']);
  bool get done => _b(m['done']);
  String? get date => _ns(m['asked_on']);
  String? get fileId => _ns(m['file_id']);
}

extension type Note(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String? get subjectId => _ns(m['subject_id']);
  String get details => _s(m['details']);
  String? get fileId => _ns(m['file_id']);
}

extension type Mark(Rec m) {
  String get id => m['id'];
  String? get subjectId => _ns(m['subject_id']);
  String get title => _s(m['title']);
  String get type => _s(m['type']);
  num get earned => _n(m['earned']);
  num get total => _n(m['total']);
}

const expenseCategories = ['Food & drinks', 'Transport', 'Study materials', 'Utilities', 'Other'];

extension type Expense(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String get category => _s(m['category']);
  num get amount => _n(m['amount']);
  String get date => _s(m['spent_on']);
}

extension type Budget(Rec m) {
  String get id => m['id'];
  String get month => _s(m['month']);
  num get amount => _n(m['amount']);
}

extension type Event(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String? get date => _ns(m['event_date']);
  String get location => _s(m['location']);
  String get details => _s(m['details']);
}

extension type StudyGroup(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String? get subjectId => _ns(m['subject_id']);
  String get members => _s(m['members']);
  String? get date => _ns(m['meet_date']);
  String get details => _s(m['details']);
}

extension type Poll(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String get optionsText => _s(m['options_text']);
  List<String> get options => optionsText.split('\n').map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
  Map<String, dynamic> get votes => (m['votes'] as Map?)?.cast<String, dynamic>() ?? {};
  int votesFor(int i) => _n(votes['$i']).toInt();
}

extension type LostItem(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String get status => _s(m['status']);
  String get location => _s(m['location']);
  String get details => _s(m['details']);
  String get contact => _s(m['contact']);
  String? get date => _ns(m['item_date']);
  String? get fileId => _ns(m['file_id']);
}

extension type Friend(Rec m) {
  String get id => m['id'];
  String get name => _s(m['name']);
  String get details => _s(m['details']);
}

extension type BucketItem(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String get details => _s(m['details']);
  bool get done => _b(m['done']);
}

extension type Memory(Rec m) {
  String get id => m['id'];
  String get title => _s(m['title']);
  String? get date => _ns(m['memory_date']);
  String get caption => _s(m['caption']);
  String? get fileId => _ns(m['file_id']);
}

extension type FocusSession(Rec m) {
  String get date => _s(m['session_date']);
  int get minutes => _n(m['minutes']).toInt();
}

extension type Suggestion(Rec m) {
  String get id => m['id'];
  String get category => _s(m['category']);
  String get message => _s(m['message']);
  String get status => _s(m['status']);
  String get date => _s(m['created_at']).length >= 10 ? _s(m['created_at']).substring(0, 10) : '';
}

extension type StoredFile(Rec m) {
  String get id => m['id'];
  String get path => _s(m['path']);
  String get name => _s(m['name']);
  String get mime => _s(m['mime']);
  int get size => _n(m['size']).toInt();
  String get kind => _s(m['kind']);
  bool get isImage => mime.startsWith('image/');
}

/// Notification categories (`data.preferences` in upgrade.js).
const notificationPrefLabels = {
  'tasks': 'Tasks and deadlines',
  'events': 'Events and classes',
  'notes': 'New shared notes',
  'lost': 'Lost and found updates',
  'timetable': 'Timetable updates',
};

extension type Profile(Rec m) {
  String get id => _s(m['id']);
  String get name => _s(m['name']).isEmpty ? 'Student' : _s(m['name']);
  String get email => _s(m['email']);
  String get semester => _s(m['semester']);
  String get degree => _s(m['degree']);
  String? get universityId => _ns(m['university_id']);
  String get phone => _s(m['phone']);
  String? get birthday => _ns(m['birthday']);
  String? get avatarFileId => _ns(m['avatar_path']);
  Map<String, dynamic> get prefs => (m['prefs'] as Map?)?.cast<String, dynamic>() ?? {};

  /// Per-category notification switches; all enabled by default.
  bool notify(String key) => (prefs['notifications'] as Map?)?[key] != false;

  /// Fallback monthly budget (`data.budget`), used when a month has none.
  num get defaultBudget => _n(prefs['default_budget']);
}
