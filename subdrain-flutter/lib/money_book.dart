import 'dart:convert';

import 'domain.dart';

enum MoneyKind { fixedExpense, income, saving }

const expenseCategories = [
  '보험', '계모임/회비', '통신요금', '월세/주거비', '관리비', '전기/가스/수도',
  '대출 상환', '교통/주차', '교육/돌봄', '가족 생활비', '기부/후원', '기타',
];
const incomeCategories = ['급여', '상여금', '부수입', '기타'];
const savingCategories = ['적금', '예금', '비상금', '청약', '기타'];

class MoneyRecord {
  const MoneyRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.amount,
    required this.date,
    required this.category,
    this.account = '',
    this.memo = '',
  });

  final String id, name, date, category, account, memo;
  final MoneyKind kind;
  final int amount;

  factory MoneyRecord.fromJson(Json j) {
    final kind = MoneyKind.values.where((v) => v.name == j['kind']).firstOrNull;
    final amount = j['amount'];
    bool text(String key, int max, {bool required = false}) {
      final value = j[key];
      return value is String &&
          value.runes.length <= max &&
          (!required || value.trim().isNotEmpty);
    }
    if (kind == null || amount is! int || amount < 1 || amount > 100000000 ||
        !text('id', 100, required: true) ||
        !text('name', 40, required: true) ||
        !text('category', 40, required: true) ||
        !text('account', 60, required: kind == MoneyKind.saving) ||
        !text('memo', 120) ||
        j['date'] is! String || parseDate(j['date'] as String) == null) {
      throw const FormatException('잘못된 급여·저축·고정지출 기록');
    }
    return MoneyRecord(
      id: j['id'] as String,
      kind: kind,
      name: (j['name'] as String).trim(),
      amount: amount,
      date: j['date'] as String,
      category: (j['category'] as String).trim(),
      account: (j['account'] as String).trim(),
      memo: j['memo'] as String,
    );
  }

  Json toJson() => {
    'id': id, 'kind': kind.name, 'name': name, 'amount': amount,
    'date': date, 'category': category, 'account': account, 'memo': memo,
  };

  DateTime? occurrence(DateTime month) {
    final anchor = DateTime.parse(date);
    final delta = (month.year - anchor.year) * 12 + month.month - anchor.month;
    if (kind == MoneyKind.fixedExpense) {
      return delta < 0 ? null : addMonthsClamped(anchor, delta);
    }
    return delta == 0 ? anchor : null;
  }
}

class MoneyBook {
  MoneyBook({List<MoneyRecord>? records})
      : records = List.unmodifiable(records ?? []);
  static const storageKey = 'subdrain-money-v1';
  final List<MoneyRecord> records;

  factory MoneyBook.decode(String raw) {
    final j = jsonDecode(raw) as Json;
    if (j['version'] != 1 || j['records'] is! List) {
      throw const FormatException('지원하지 않는 가계 기록');
    }
    final records = objects(j['records']).map(MoneyRecord.fromJson).toList();
    if (records.map((r) => r.id).toSet().length != records.length) {
      throw const FormatException('중복 기록 ID');
    }
    return MoneyBook(records: records);
  }
  Json toJson() => {
    'version': 1, 'records': records.map((r) => r.toJson()).toList(),
  };
  String encode() => jsonEncode(toJson());
  MoneyBook upsert(MoneyRecord record) => MoneyBook(records: [
    ...records.where((r) => r.id != record.id), record,
  ]);
  MoneyBook remove(String id) =>
      MoneyBook(records: records.where((r) => r.id != id).toList());

  List<MoneyRecord> forMonth(MoneyKind kind, DateTime month) =>
      records.where((r) => r.kind == kind && r.occurrence(month) != null).toList()
        ..sort((a, b) => a.occurrence(month)!.compareTo(b.occurrence(month)!));
  int total(MoneyKind kind, DateTime month) =>
      forMonth(kind, month).fold(0, (sum, r) => sum + r.amount);
  Map<String, int> savingsByAccount(DateTime month) {
    final totals = <String, int>{};
    for (final record in forMonth(MoneyKind.saving, month)) {
      totals.update(record.account, (v) => v + record.amount,
          ifAbsent: () => record.amount);
    }
    return totals;
  }
}
