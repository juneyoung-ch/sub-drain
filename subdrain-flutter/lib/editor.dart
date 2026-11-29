import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'domain.dart';

import 'package:url_launcher/url_launcher.dart';

class EditorResult {
  final Subscription? subscription;
  final bool delete;
  const EditorResult(this.subscription) : delete = false;
  const EditorResult.delete()
      : subscription = null,
        delete = true;
}

class SubscriptionEditor extends StatefulWidget {
  final Catalog catalog;
  final Subscription? subscription;
  final List<Subscription> others;
  final Future<bool> Function(EditorResult) onSave;
  const SubscriptionEditor({
    super.key,
    required this.catalog,
    this.subscription,
    required this.others,
    required this.onSave,
  });
  @override
  State<SubscriptionEditor> createState() => _SubscriptionEditorState();
}

class _SubscriptionEditorState extends State<SubscriptionEditor> {
  final form = GlobalKey<FormState>();
  bool saving = false;
  late final TextEditingController name, amount, card, memo, seats;
  late DateTime start;
  String serviceId = '', planId = '', cycle = 'monthly', category = '기타';
  final choices = <String, String>{};
  final optional = <String, String>{};
  Json? get service => widget.catalog.service(serviceId);
  Json? get product => widget.catalog.product(serviceId);
  Json? get plan => Catalog.find(objects(service?['plans']), planId);
  int get seatCount => int.tryParse(seats.text) ?? 0;
  Json? get quote => widget.catalog.quote(serviceId, planId, cycle, seatCount);
  @override
  void initState() {
    super.initState();
    final s = widget.subscription;
    name = TextEditingController(text: s?.name ?? '');
    amount = TextEditingController(text: s?.amount.toString() ?? '');
    card = TextEditingController(text: s?.card ?? '');
    memo = TextEditingController(text: s?.memo ?? '');
    seats = TextEditingController(text: '${s?.plan?['seats'] ?? 1}');
    start = s == null ? dateOnly(DateTime.now()) : DateTime.parse(s.start);
    cycle = s?.cycle ?? 'monthly';
    category = s?.category ?? '기타';
    serviceId = s?.plan?['serviceId'] as String? ??
        s?.bundle?['productId'] as String? ??
        '';
    if (serviceId.isEmpty && s != null) {
      for (final service in widget.catalog.services) {
        if ((service['name'] as String).toLowerCase() == s.name.toLowerCase()) {
          serviceId = service['id'] as String;
        }
      }
    }
    if (service == null) serviceId = '';
    planId = s?.plan?['planId'] as String? ?? '';
    if (plan == null) planId = '';
    restoreBundle(s?.bundle);
    // Do not apply a catalog quote on editor open: saved actual KRW is authoritative.
  }

  void restoreBundle(Json? saved) {
    choices.clear();
    optional.clear();
    for (final group in objects(product?['groups'])) {
      final options = objects(group['options']);
      if (options.isEmpty) continue;
      final savedId = (saved?['choices'] as Map?)?[group['id']] as String?;
      choices[group['id'] as String] = (Catalog.find(options, savedId ?? '') ??
          options.first)['id'] as String;
    }
    final savedOptional = saved?['optional'] as Map? ?? {};
    for (final o in objects(product?['optional'])) {
      final entry = savedOptional[o['id']] as Map?;
      if (entry != null) {
        optional[o['id'] as String] = entry['start'] as String? ?? '';
      }
    }
  }

  @override
  void dispose() {
    for (final c in [name, amount, card, memo, seats]) {
      c.dispose();
    }
    super.dispose();
  }

  void applyPrice() {
    final q = quote;
    amount.text = q != null && q['currency'] == 'KRW'
        ? (q['total'] as num).round().toString()
        : '';
  }

  Future<DateTime?> pick(DateTime selected) => showDatePicker(
        context: context,
        initialDate: selected,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200, 12, 31),
        helpText: '날짜 선택',
      );
  String? requiredText(String? v) =>
      v == null || v.trim().isEmpty ? '입력해 주세요.' : null;
  Widget gap() => const SizedBox(height: 16);
  Widget section(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      );
  Json? previewBundle() {
    final valid = <String, String>{};
    for (final e in optional.entries) {
      if (parseDate(e.value) != null) valid[e.key] = e.value;
    }
    return widget.catalog.createBundle(serviceId, choices, valid);
  }

  Future<void> submit() async {
    if (saving) return;
    if (!form.currentState!.validate()) return;
    final p = plan;
    Json? bundle;
    try {
      bundle = widget.catalog.createBundle(serviceId, choices, optional);
    } on FormatException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    final s = Subscription(
      id: widget.subscription?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
      name: name.text.trim(),
      amount: int.parse(amount.text),
      start: dateKey(start),
      card: card.text.trim(),
      memo: memo.text.trim(),
      cycle: cycle,
      category: category,
      bundle: bundle,
      plan: p == null
          ? null
          : {
              'serviceId': serviceId,
              'planId': planId,
              'name': p['name'],
              if (p['capacity'] != null) 'capacity': p['capacity'],
              'seats': service?['seats'] == true ? seatCount : 1,
              'cycle': cycle,
              'currency': p['currency'] ?? 'KRW',
              'listPrice': quote?['total'],
              'checkedAt': widget.catalog.checkedAt,
              'source': service?['source'],
            },
    );
    setState(() => saving = true);
    final ok = await widget.onSave(EditorResult(s));
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('이 구독을 삭제할까요?'),
        content: Text(widget.subscription!.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => saving = true);
      final saved = await widget.onSave(const EditorResult.delete());
      if (!mounted) return;
      setState(() => saving = false);
      if (saved) Navigator.pop(context);
    }
  }

  Widget sourceLink(String label, String url) => TextButton.icon(
        onPressed: () async {
          try {
            if (!await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            )) {
              throw const FormatException('링크를 열 수 없습니다.');
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('링크를 열지 못했어요: $e')));
            }
          }
        },
        icon: const Icon(Icons.open_in_new, size: 18),
        label: Text(label),
      );
  @override
  Widget build(BuildContext context) {
    final q = quote;
    final bundle = previewBundle();
    final candidate = Subscription(
      id: widget.subscription?.id ?? 'preview',
      name: name.text,
      amount: int.tryParse(amount.text) ?? 0,
      start: dateKey(start),
      card: card.text,
      bundle: bundle,
    );
    final overlaps = findOverlaps([
      ...widget.others.where((s) => s.id != candidate.id),
      candidate,
    ], dateOnly(DateTime.now()))
        .where(
          (o) => o.owner.id == candidate.id || o.other.id == candidate.id,
        )
        .toList();
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.subscription == null ? '새 구독 추가' : '구독 정보 수정'),
          actions: [
            if (widget.subscription != null)
              IconButton(
                tooltip: '구독 삭제',
                onPressed: saving ? null : delete,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: IgnorePointer(
                ignoring: saving,
                child: Form(
                  key: form,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: serviceId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: '서비스 선택'),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('직접 입력'),
                          ),
                          ...widget.catalog.services.map(
                            (s) => DropdownMenuItem(
                              value: s['id'] as String,
                              child: Text(s['name'] as String),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          serviceId = v ?? '';
                          name.text = service?['name'] as String? ?? '';
                          category = service?['category'] as String? ?? '기타';
                          seats.text = '1';
                          planId = objects(service?['plans']).firstOrNull?['id']
                                  as String? ??
                              '';
                          restoreBundle(null);
                          applyPrice();
                        }),
                      ),
                      gap(),
                      TextFormField(
                        controller: name,
                        maxLength: 40,
                        decoration: const InputDecoration(labelText: '서비스 이름'),
                        validator: requiredText,
                      ),
                      gap(),
                      DropdownButtonFormField<String>(
                        initialValue: cycle,
                        decoration: const InputDecoration(labelText: '결제 주기'),
                        items: const [
                          DropdownMenuItem(value: 'monthly', child: Text('매월')),
                          DropdownMenuItem(
                            value: 'yearly',
                            child: Text('매년 · 1년 총액'),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          cycle = v!;
                          if (plan != null) applyPrice();
                        }),
                      ),
                      if (service != null) ...[
                        section('요금제 · 용량'),
                        DropdownButtonFormField<String>(
                          key: ValueKey('plan-$serviceId'),
                          initialValue: planId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: '요금제'),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('기존 / 사용자 지정 요금제'),
                            ),
                            ...objects(service?['plans']).map(
                              (p) => DropdownMenuItem(
                                value: p['id'] as String,
                                child: Text(
                                  p['name'] as String,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() {
                            planId = v!;
                            applyPrice();
                          }),
                        ),
                        if (service?['seats'] == true) ...[
                          gap(),
                          TextFormField(
                            controller: seats,
                            decoration: const InputDecoration(
                              labelText: '유료 멤버 / 좌석 수',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator: (v) {
                              final n = int.tryParse(v ?? '');
                              return n == null || n < 1 || n > 1000
                                  ? '1~1,000 사이 정수를 입력해 주세요.'
                                  : null;
                            },
                            onChanged: (_) => setState(applyPrice),
                          ),
                        ],
                        gap(),
                        Text(
                          q == null
                              ? '이 결제 주기의 공식 가격이 없습니다. 실제 원화 청구액을 입력하세요.'
                              : '${q['currency'] == 'KRW' ? '원화' : 'US\$'} 요금표: ${q['total']} ${q['currency']} / ${cycle == 'yearly' ? '년 총액' : '월'}${service?['seats'] == true ? ' · $seatCount명 합계' : ''}',
                        ),
                        if (q?['currency'] == 'KRW')
                          TextButton(
                            onPressed: () => setState(applyPrice),
                            child: const Text('공식 요금 적용'),
                          ),
                        if (q?['currency'] != 'KRW')
                          const Text('외화는 자동 환산하지 않습니다. 카드의 실제 원화 청구액을 입력하세요.'),
                        Text(service?['note'] as String? ?? ''),
                        Text('${widget.catalog.checkedAt} 확인 · 저장된 요금표'),
                        sourceLink(
                          '공식 요금표',
                          service?['source'] as String? ?? '',
                        ),
                      ],
                      gap(),
                      TextFormField(
                        controller: amount,
                        decoration: InputDecoration(
                          labelText: product == null
                              ? '실제 결제 금액 (KRW)'
                              : '묶음 전체 실제 결제 금액 (KRW)',
                          helperText: cycle == 'yearly'
                              ? '한 달 환산액이 아닌 1년 전체 결제액'
                              : '할인·세금 등을 반영한 실제 청구액',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          return n == null || n < 1 || n > 100000000
                              ? '1~100,000,000원 사이 정수를 입력해 주세요.'
                              : null;
                        },
                        onChanged: (_) => setState(() {}),
                      ),
                      gap(),
                      FormField<DateTime>(
                        initialValue: start,
                        validator: (_) => parseDate(dateKey(start)) == null
                            ? '올바른 날짜를 선택해 주세요.'
                            : null,
                        builder: (state) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                final d = await pick(start);
                                if (d != null) {
                                  setState(() {
                                    start = d;
                                    state.didChange(d);
                                  });
                                }
                              },
                              icon: const Icon(Icons.event),
                              label: Text('첫 결제일 · ${dateKey(start)}'),
                            ),
                            const Text(
                              '29~31일은 해당 월의 마지막 날짜로 보정됩니다. 연간 구독은 시작 월에만 결제됩니다.',
                            ),
                            if (state.hasError)
                              Text(
                                state.errorText!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                          ],
                        ),
                      ),
                      gap(),
                      DropdownButtonFormField<String>(
                        key: ValueKey('category-$serviceId'),
                        initialValue: category,
                        decoration: const InputDecoration(labelText: '카테고리'),
                        items: {
                          '엔터테인먼트',
                          '생산성',
                          '음악',
                          '클라우드',
                          '쇼핑',
                          '기타',
                          category,
                        }
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => category = v!),
                      ),
                      gap(),
                      TextFormField(
                        controller: card,
                        maxLength: 40,
                        decoration: const InputDecoration(
                          labelText: '결제 수단',
                          hintText: '현대카드 · 4821',
                        ),
                        validator: requiredText,
                      ),
                      gap(),
                      TextFormField(
                        controller: memo,
                        maxLength: 120,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: '메모 (선택)'),
                      ),
                      if (product != null) ...[
                        section('구독 하나, 함께 누리는 혜택'),
                        Text(product!['description'] as String? ?? ''),
                        ...objects(product!['included']).map(
                          (b) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.check_circle_outline),
                            title: Text(b['name'] as String),
                            subtitle: Text(b['detail'] as String? ?? ''),
                            trailing: const Text('포함'),
                          ),
                        ),
                        ...objects(product!['groups']).expand(
                          (g) => [
                            section(g['title'] as String),
                            Text(g['hint'] as String? ?? ''),
                            gap(),
                            DropdownButtonFormField<String>(
                              key: ValueKey('$serviceId-${g['id']}'),
                              initialValue: choices[g['id']],
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '하나만 선택',
                              ),
                              items: objects(g['options'])
                                  .map(
                                    (o) => DropdownMenuItem(
                                      value: o['id'] as String,
                                      child: Text(
                                        o['name'] as String,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() {
                                choices[g['id'] as String] = v!;
                                if (g['id'] == 'plan') amount.clear();
                              }),
                            ),
                          ],
                        ),
                        ...objects(product!['optional']).expand((o) {
                          final id = o['id'] as String;
                          final selected = optional.containsKey(id);
                          final date = parseDate(optional[id] ?? '');
                          return [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(o['name'] as String),
                              subtitle: Text(o['detail'] as String? ?? ''),
                              value: selected,
                              onChanged: (v) => setState(() {
                                if (v) {
                                  optional[id] = '';
                                } else {
                                  optional.remove(id);
                                }
                              }),
                            ),
                            if (selected)
                              FormField<String>(
                                key: ValueKey('optional-$serviceId-$id'),
                                validator: (_) =>
                                    parseDate(optional[id] ?? '') == null
                                        ? '실제 연동한 시작일을 선택해 주세요.'
                                        : null,
                                builder: (state) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () async {
                                        final d = await pick(
                                          date ?? dateOnly(DateTime.now()),
                                        );
                                        if (d != null) {
                                          setState(() {
                                            optional[id] = dateKey(d);
                                            state.didChange(optional[id]);
                                          });
                                        }
                                      },
                                      child: Text(
                                        '무료 혜택 시작일: ${optional[id]!.isEmpty ? '선택 필요' : optional[id]}',
                                      ),
                                    ),
                                    if (date != null)
                                      Text(
                                        '${dateKey(addMonthsClamped(date, o['durationMonths'] as int))}부터 무료 기간 종료 · 이후 요금 별도 확인',
                                      ),
                                    if (state.hasError)
                                      Text(
                                        state.errorText!,
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ];
                        }),
                        gap(),
                        Text(product!['note'] as String? ?? ''),
                        Text('${product!['checkedAt']} 확인'),
                        ...objects(product!['sources']).map(
                          (s) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: sourceLink(
                              s['label'] as String,
                              s['url'] as String,
                            ),
                          ),
                        ),
                        section('묶음 혜택 요약'),
                        Text(
                          '${objects(bundle?['benefits']).length}가지 혜택 · 포함 혜택은 별도 지출로 더하지 않아요.',
                        ),
                      ],
                      if (overlaps.isNotEmpty) ...[
                        section('겹치는 서비스가 있어요'),
                        ...overlaps.map(
                          (o) => Text(
                            '${o.benefit} · ${o.owner.name} ↔ ${o.other.name}',
                          ),
                        ),
                        const Text('계정·요금제가 다를 수 있어요. 기존 구독은 그대로 유지합니다.'),
                      ],
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        onPressed: saving ? null : submit,
                        icon: const Icon(Icons.check),
                        label: const Padding(
                          padding: EdgeInsets.all(14),
                          child: Text('구독 저장'),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
