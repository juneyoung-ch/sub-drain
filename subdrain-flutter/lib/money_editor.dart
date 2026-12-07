import 'package:flutter/material.dart';

import 'widgets/toss_ui.dart';
import 'package:flutter/services.dart';

import 'domain.dart';
import 'money_book.dart';

class MoneyEditor extends StatefulWidget {
  const MoneyEditor({
    super.key,
    required this.kind,
    required this.month,
    required this.onSave,
    this.record,
    this.initialCategory,
    this.onDelete,
  });
  final MoneyKind kind;
  final DateTime month;
  final MoneyRecord? record;
  final String? initialCategory;
  final Future<bool> Function(MoneyRecord) onSave;
  final Future<bool> Function()? onDelete;

  @override
  State<MoneyEditor> createState() => _MoneyEditorState();
}

class _MoneyEditorState extends State<MoneyEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _account = TextEditingController();
  final _memo = TextEditingController();
  late DateTime _date;
  late String _category;
  bool _saving = false;
  String? _error;

  bool get _fixed => widget.kind == MoneyKind.fixedExpense;
  bool get _savingKind => widget.kind == MoneyKind.saving;
  String get _label => _fixed ? '고정지출' : _savingKind ? '저축' : '급여';
  List<String> get _categories => _fixed
      ? expenseCategories : _savingKind ? savingCategories : incomeCategories;

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _category = record?.category ?? widget.initialCategory ?? _categories.first;
    final now = DateTime.now();
    _date = record != null
        ? DateTime.parse(record.date)
        : addMonthsClamped(DateTime(now.year, now.month, now.day),
            (widget.month.year - now.year) * 12 + widget.month.month - now.month);
    _name.text = record?.name ?? (_fixed ? (_category == '기타' ? '' : _category) : _label);
    _amount.text = record?.amount.toString() ?? '';
    _account.text = record?.account ?? '';
    _memo.text = record?.memo ?? '';
  }

  @override
  void dispose() {
    for (final controller in [_name, _amount, _account, _memo]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _commit({bool delete = false}) async {
    if (_saving || (!delete && !_form.currentState!.validate())) return;
    if (delete) {
      final confirmed = await showTossBottomSheet<bool>(
        context: context,
        builder: (context) => TossSheetContent(
          title: Text('$_label 기록을 삭제할까요?'),
          content: Text(_fixed
              ? '이 항목의 과거·앞으로의 반복 일정이 모두 삭제됩니다.'
              : '이 기록만 삭제됩니다.'),
          actions: [
            TossButton.text(onPressed: () => Navigator.pop(context, false),
                child: const Text('돌아갈게요')),
            TossButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('삭제할게요')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final ok = delete
          ? await widget.onDelete!()
          : await widget.onSave(MoneyRecord(
              id: widget.record?.id ??
                  DateTime.now().microsecondsSinceEpoch.toString(),
              kind: widget.kind,
              name: _name.text.trim(),
              amount: int.parse(_amount.text),
              date: dateKey(_date),
              category: _category,
              account: _account.text.trim(),
              memo: _memo.text.trim(),
            ));
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context);
      } else {
        setState(() => _error = '저장하지 못했어요. 입력한 내용을 유지했으니 다시 시도해 주세요.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = '저장하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        leading: TossIconButton(tooltip: '뒤로 갈게요', onPressed: _saving ? null : () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_ios_new)),
        title: Text('$_label ${widget.record == null ? '기록' : '수정'}'),
      ),
      body: SafeArea(
        child: IgnorePointer(
          ignoring: _saving,
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_fixed) ...[
                  const Text('시작일부터 매월 반복되는 지출이에요. 금액·시작일을 수정하면 '
                      '반복 일정 전체에 적용됩니다. 구독료와는 따로 합산해요.'),
                  const SizedBox(height: 16),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '항목 구분'),
                  items: {..._categories, _category}.map((c) =>
                    DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (value) => setState(() => _category = value!),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('money-name'),
                  controller: _name,
                  maxLength: 40,
                  decoration: InputDecoration(labelText: '$_label 이름'),
                  validator: (v) => (v ?? '').trim().isEmpty ? '이름을 입력해 주세요.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('money-amount'),
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 9,
                  decoration: InputDecoration(
                    labelText: widget.kind == MoneyKind.income
                        ? '실수령액 (원)' : '금액 (원)',
                  ),
                  validator: (v) {
                    final amount = int.tryParse(v ?? '');
                    return amount == null || amount < 1 || amount > 100000000
                        ? '1원부터 1억 원까지 입력해 주세요.' : null;
                  },
                ),
                const SizedBox(height: 12),
                TossButton.outlinedIcon(
                  onPressed: () async {
                    final picked = await showTossDatePicker(
                      context: context, initialDate: _date,
                      firstDate: DateTime(2000), lastDate: DateTime(2100, 12, 31),
                    );
                    if (picked != null && mounted) setState(() => _date = picked);
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('${_fixed ? '시작일' : _savingKind ? '저축일' : '급여일'} · ${dateKey(_date)}'),
                ),
                if (_fixed)
                  const Text('31일처럼 해당 월에 없는 날짜는 그달 말일로 계산해요.'),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('money-account'),
                  controller: _account,
                  maxLength: 60,
                  decoration: InputDecoration(
                    labelText: _savingKind ? '저축 계좌 이름' : '계좌·결제 수단 (선택)',
                    hintText: _savingKind ? '예: 국민은행 적금 / 카카오뱅크 비상금' : null,
                  ),
                  validator: (v) => _savingKind && (v ?? '').trim().isEmpty
                      ? '어느 계좌에 저축했는지 입력해 주세요.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _memo, maxLength: 120, maxLines: 2,
                  decoration: const InputDecoration(labelText: '메모 (선택)'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(_error!, style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    )),
                  ),
                if (_saving) const LinearProgressIndicator(),
                TossButton(
                  onPressed: _saving ? null : () => _commit(),
                  child: Text('$_label 저장할게요'),
                ),
                if (widget.onDelete != null)
                  TossButton.text(
                    onPressed: _saving ? null : () => _commit(delete: true),
                    child: Text('$_label 삭제'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
