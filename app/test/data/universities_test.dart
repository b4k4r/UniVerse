import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:universe/data/models/universities.dart';

void main() {
  test('app university list mirrors the database seed', () {
    final sql = File('../supabase/migrations/20261226165108_init.sql').readAsStringSync();
    final ids = RegExp(r"\('([\w-]+)',\s*'(?:[^']|'')+',\s*'(?:[^']|'')+',\s*\d+\)")
        .allMatches(sql)
        .map((m) => m.group(1))
        .toList();
    expect(universities.map((u) => u.id).toList(), ids);
    expect(universities.any((u) => u.shortName == 'UCP BS Campus'), isTrue);
  });
}
