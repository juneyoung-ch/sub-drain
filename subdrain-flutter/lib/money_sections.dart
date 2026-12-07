import 'package:flutter/material.dart';

import 'widgets/toss_ui.dart';

import 'domain.dart';
import 'money_book.dart';

Widget _panel(String title, List<Widget> children) => Card(
  child: Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  ),
);

Widget _summary(String title, int amount) => Card(
  color: Colors.white,
  margin: EdgeInsets.zero,
  child: Padding(
    padding: const EdgeInsets.all(22),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title),
      const SizedBox(height: 12),
      TossRollingNumber(amount, style: const TextStyle(
        fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xff3182f6),
      )),
    ]),
  ),
);

Widget _recordTile(MoneyRecord record, DateTime month, VoidCallback onTap) {
  final due = record.occurrence(month)!;
  return Column(children: [
    TossListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(record.name, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text([
        record.category,
        record.kind == MoneyKind.fixedExpense
            ? '매월 ${DateTime.parse(record.date).day}일 · 이번 달 ${dateKey(due)}'
            : dateKey(due),
        if (record.account.isNotEmpty) record.account,
        if (record.memo.isNotEmpty) record.memo,
      ].join('\n')),
        TossRollingNumber(record.amount),
      ]),
      trailing: const Icon(Icons.edit_outlined),
      onTap: onTap,
    ),
    const Divider(),
  ]);
}

class FixedExpensesSection extends StatelessWidget {
  const FixedExpensesSection({
    super.key, required this.book, required this.month,
    required this.onAdd, required this.onEdit,
  });
  final MoneyBook book;
  final DateTime month;
  final void Function(String? category) onAdd;
  final void Function(MoneyRecord record) onEdit;

  @override
  Widget build(BuildContext context) {
    final records = book.forMonth(MoneyKind.fixedExpense, month);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tossStaggered([
      _summary('이달 고정지출 · 구독료 제외',
          book.total(MoneyKind.fixedExpense, month)),
      const SizedBox(height: 16),
      TossButton.icon(
        onPressed: () => onAdd(null),
        icon: const Icon(Icons.add),
        label: const Text('고정지출 추가'),
      ),
      const SizedBox(height: 16),
      _panel('매월 나가는 생활비', [
        if (records.isEmpty)
          const Text('등록된 고정지출이 없어요. 보험료나 통신요금부터 기록해 보세요.'),
        ...records.indexed.map((entry) => TossStaggeredItem(key: ValueKey(entry.$2.id), index: entry.$1, child: _recordTile(entry.$2, month, () => onEdit(entry.$2)))),
        if (records.isNotEmpty)
          const Text('항목을 누르면 금액·시작일·결제 수단을 수정하거나 삭제할 수 있어요.'),
      ]),
      _panel('어떤 지출을 등록할까요?', [
        const Text('추천 항목을 누르면 입력 화면이 열려요. 금액은 직접 입력해 주세요.'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final category in expenseCategories)
            TossButton.outlined(child: Text(category), onPressed: () => onAdd(category)),
        ]),
      ]),
    ]));
  }
}

class SalarySection extends StatelessWidget {
  const SalarySection({
    super.key, required this.book, required this.month,
    required this.onAdd, required this.onEdit,
  });
  final MoneyBook book;
  final DateTime month;
  final void Function(MoneyKind kind) onAdd;
  final void Function(MoneyRecord record) onEdit;

  @override
  Widget build(BuildContext context) {
    final income = book.total(MoneyKind.income, month);
    final saved = book.total(MoneyKind.saving, month);
    final incomes = book.forMonth(MoneyKind.income, month);
    final savings = book.forMonth(MoneyKind.saving, month);
    final accounts = book.savingsByAccount(month);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tossStaggered([
      IntrinsicHeight(child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _summary('이달 받은 급여·수입', income)),
          const SizedBox(width: 12),
          Expanded(child: _summary('이달 저축한 금액', saved)),
        ],
      )),
      const SizedBox(height: 16),
      _panel('저축 후 남은 급여', [
        TossRollingNumber(income - saved, style: const TextStyle(
          fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xff3182f6),
        )),
        const SizedBox(height: 8),
        const Text('기록한 급여·수입에서 저축만 뺀 금액이에요. '
            '구독료·고정지출·생활비를 차감한 계좌 잔액은 아니에요.'),
        if (saved > income) ...[
          const SizedBox(height: 8),
          const Text('이달 저축액이 기록한 급여·수입보다 커요. 입력 내역을 확인해 주세요.'),
        ],
      ]),
      Wrap(spacing: 12, runSpacing: 8, children: [
        TossButton.icon(
          onPressed: () => onAdd(MoneyKind.income),
          icon: const Icon(Icons.payments_outlined),
          label: const Text('급여 기록'),
        ),
        TossButton.tonalIcon(
          onPressed: () => onAdd(MoneyKind.saving),
          icon: const Icon(Icons.savings_outlined),
          label: const Text('저축 기록'),
        ),
      ]),
      const SizedBox(height: 16),
      _panel('어느 계좌에 저축했나요?', [
        if (accounts.isEmpty)
          const Text('저축한 금액과 계좌 이름을 기록하면 여기에 모아 보여드려요.'),
        ...accounts.entries.map((entry) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(entry.key), TossRollingNumber(entry.value),
          ]),
        )),
      ]),
      _panel('급여·수입 내역', [
        if (incomes.isEmpty) const Text('선택한 달에 받은 급여를 기록해 주세요.'),
        ...incomes.indexed.map((entry) => TossStaggeredItem(key: ValueKey(entry.$2.id), index: entry.$1, child: _recordTile(entry.$2, month, () => onEdit(entry.$2)))),
      ]),
      _panel('저축 내역', [
        if (savings.isEmpty) const Text('아직 기록한 저축이 없어요.'),
        ...savings.indexed.map((entry) => TossStaggeredItem(key: ValueKey(entry.$2.id), index: entry.$1, child: _recordTile(entry.$2, month, () => onEdit(entry.$2)))),
      ]),
    ]));
  }
}
