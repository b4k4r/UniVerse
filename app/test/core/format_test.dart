import 'package:flutter_test/flutter_test.dart';
import 'package:universe/core/utils/format.dart';

void main() {
  setUp(() => clock = () => DateTime(2026, 12, 26, 9, 30)); // a Saturday
  tearDown(() => clock = DateTime.now);

  test('dates match legacy app.js output', () {
    expect(today(), '2026-12-26');
    expect(offsetDate(9), '2027-01-04');
    expect(nowDay(), 'Sat');
    expect(fmtDate('2026-12-26'), 'Dec 26, 2026');
    expect(fmtDate(null), 'No date');
    expect(fmtDate(''), 'No date');
    expect(longToday(), 'Saturday, December 26');
    expect(monthTitle('2026-12'), 'December 2026');
    expect(daysUntil('2027-01-04'), 9);
    expect(daysUntil('2026-12-01'), 0);
  });

  test('time formatting', () {
    expect(fmtTime('09:00'), '9:00 AM');
    expect(fmtTime('12:30'), '12:30 PM');
    expect(fmtTime('00:05'), '12:05 AM');
    expect(fmtTime('13:05:00'), '1:05 PM');
    expect(hhmm('09:00:00'), '09:00');
  });

  test('money and numbers', () {
    expect(money(15000), 'Rs. 15,000');
    expect(money(1234.5), 'Rs. 1,234.5');
    expect(money(null), 'Rs. 0');
    expect(jsNum(17), '17');
    expect(jsNum(17.5), '17.5');
    expect(humanBytes(1536), '1.5 KB');
  });

  test('greeting by hour', () {
    expect(greeting(), 'Good morning');
    clock = () => DateTime(2026, 1, 1, 13);
    expect(greeting(), 'Good afternoon');
    clock = () => DateTime(2026, 1, 1, 18);
    expect(greeting(), 'Good evening');
    clock = () => DateTime(2026, 1, 1, 23);
    expect(greeting(), 'Good night');
  });

  test('weekday mapping', () {
    expect(weekdayIndex('Mon'), 1);
    expect(weekdayIndex('Sun'), 7);
    expect(weekdayName(3), 'Wed');
  });
}
