import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// Formatting and date helpers, ported from the top of legacy app.js so that
/// every label renders exactly as it did on the web.

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Days in timetable order (`days` in app.js).
const weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Injectable clock so tests can pin "now".
DateTime Function() clock = DateTime.now;

/// `localDate()` → 'YYYY-MM-DD' in local time.
String localDate([DateTime? d]) => DateFormat('yyyy-MM-dd').format(d ?? clock());

String today() => localDate();

/// `offset(n)` → date string n days from today.
String offsetDate(int n) {
  final now = clock();
  return localDate(DateTime(now.year, now.month, now.day + n));
}

/// `nowDay()` → 'Mon'..'Sun'.
String nowDay() => weekDays[clock().weekday - 1];

/// Weekday name ('Mon'..'Sun') ⇄ ISO weekday (1..7), stored in the database.
int weekdayIndex(String day) => weekDays.indexOf(day) + 1;
String weekdayName(int iso) => weekDays[(iso - 1).clamp(0, 6)];

final _money = NumberFormat('#,##0.##', 'en_US');

/// `money(n)` → 'Rs. 15,000'.
String money(num? n) => 'Rs. ${_money.format(n ?? 0)}';

/// `fmt(d)` → 'Dec 26, 2026', or 'No date'.
String fmtDate(String? d) {
  if (d == null || d.isEmpty) return 'No date';
  final parsed = DateTime.tryParse('${d}T12:00:00');
  return parsed == null ? 'No date' : DateFormat('MMM d, y').format(parsed);
}

/// `time('13:05')` → '1:05 PM'. Accepts 'HH:MM' or 'HH:MM:SS'.
String fmtTime(String? t) {
  if (t == null || t.isEmpty) return '';
  final parts = t.split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = parts.length > 1 ? parts[1] : '00';
  return '${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? 'AM' : 'PM'}';
}

/// Normalises Postgres `time` values ('09:00:00') to the app's 'HH:MM'.
String hhmm(String? t) => (t == null || t.length < 5) ? (t ?? '') : t.substring(0, 5);

/// `greeting()` from app.js.
String greeting() {
  final h = clock().hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  if (h >= 17 && h < 21) return 'Good evening';
  return 'Good night';
}

/// Home hero date: 'Saturday, December 26'.
String longToday() => DateFormat('EEEE, MMMM d').format(clock());

/// Budget header: 'December 2026' from 'YYYY-MM'.
String monthTitle(String month) => DateFormat('MMMM y').format(DateTime.parse('$month-01T12:00:00'));

/// Whole days between today and [date] ('YYYY-MM-DD'), never negative.
int daysUntil(String date) {
  final target = DateTime.parse('${date}T12:00:00');
  final now = DateTime.parse('${today()}T12:00:00');
  final d = (target.difference(now).inHours / 24).round();
  return d < 0 ? 0 : d;
}

/// Human file size, as in owner.js `human()`.
String humanBytes(num n) {
  if (n >= 1073741824) return '${(n / 1073741824).toStringAsFixed(1)} GB';
  if (n >= 1048576) return '${(n / 1048576).toStringAsFixed(1)} MB';
  if (n >= 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  return '$n B';
}

/// Formats numbers the way JS prints them (17 not 17.0, 17.5 stays).
String jsNum(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();
