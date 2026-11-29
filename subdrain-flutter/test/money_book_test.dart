import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/money_book.dart';

MoneyRecord record(String id, MoneyKind kind, int amount, String date,
    {String account = ''}) => MoneyRecord(
  id: id, kind: kind, name: '기록', category: '기타',
  amount: amount, date: date, account: account,
);

void main() {
  test('fixed expense recurs from its start and clamps month ends', () {
    final r = record('f', MoneyKind.fixedExpense, 70000, '2026-01-31');
    expect(r.occurrence(DateTime(2025, 12)), isNull);
    expect(r.occurrence(DateTime(2026, 2)), DateTime(2026, 2, 28));
    expect(r.occurrence(DateTime(2026, 3)), DateTime(2026, 3, 31));
    expect(r.occurrence(DateTime(2028, 2)), DateTime(2028, 2, 29));
  });
  test('income and savings belong only to the recorded month', () {
    final book = MoneyBook(records: [
      record('i', MoneyKind.income, 3000000, '2026-01-25'),
      record('s', MoneyKind.saving, 500000, '2026-01-26', account: '국민 적금'),
      record('s2', MoneyKind.saving, 100000, '2026-01-27', account: '국민 적금'),
      record('s3', MoneyKind.saving, 200000, '2026-01-27', account: '카카오 비상금'),
      record('f', MoneyKind.fixedExpense, 70000, '2026-01-31'),
    ]);
    final january = DateTime(2026, 1);
    expect(book.total(MoneyKind.income, january), 3000000);
    expect(book.total(MoneyKind.saving, january), 800000);
    expect(book.total(MoneyKind.fixedExpense, january), 70000);
    expect(book.savingsByAccount(january), {'국민 적금': 600000, '카카오 비상금': 200000});
    expect(book.total(MoneyKind.income, DateTime(2026, 2)), 0);
    expect(book.total(MoneyKind.saving, DateTime(2026, 2)), 0);
    expect(book.total(MoneyKind.fixedExpense, DateTime(2026, 2)), 70000);
  });
  test('editing and deleting preserve other entries and round trip storage', () {
    final book = MoneyBook(records: [
      record('i', MoneyKind.income, 3000000, '2026-01-25'),
      record('f', MoneyKind.fixedExpense, 70000, '2026-01-31'),
    ]).upsert(record('f', MoneyKind.fixedExpense, 80000, '2026-01-31'));
    final restored = MoneyBook.decode(book.encode());
    expect(restored.total(MoneyKind.fixedExpense, DateTime(2026, 2)), 80000);
    expect(restored.remove('f').records.single.id, 'i');
  });
  test('corrupt money data is rejected rather than silently discarded', () {
    final r = record('s', MoneyKind.saving, 1000, '2026-01-01',
        account: '적금').toJson();
    for (final bad in [
      {...r, 'amount': -1},
      {...r, 'amount': 1.5},
      {...r, 'account': ''},
      {...r, 'date': '2026-02-30'},
      {...r, 'kind': 'unknown'},
    ]) {
      expect(() => MoneyRecord.fromJson(bad), throwsFormatException);
    }
    expect(() => MoneyBook.decode(jsonEncode({
      'version': 1, 'records': [r, r],
    })), throwsFormatException);
  });
}
