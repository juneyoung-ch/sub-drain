import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cost_comparison.dart';
import 'domain.dart';
import 'editor.dart';
import 'launch_animation.dart';
import 'money_book.dart';
import 'money_editor.dart';
import 'money_sections.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SubdrainApp());
}

const sage = Color(0xff536c59);
String won(num n) => '${NumberFormat('#,###', 'ko_KR').format(n)}원';

class SubdrainApp extends StatelessWidget {
  const SubdrainApp({super.key, this.firstFrameReady});

  final Future<void>? firstFrameReady;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '서브드레인',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: sage,
            surface: const Color(0xfffaf9f4),
          ),
          scaffoldBackgroundColor: const Color(0xfff2f2e9),
          appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff2f2e9)),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
            filled: true,
          ),
          cardTheme: const CardThemeData(
            elevation: 0,
            margin: EdgeInsets.only(bottom: 14),
          ),
        ),
        home: LaunchAnimation(
          firstFrameReady: firstFrameReady,
          child: const Home(),
        ),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  AppData data = AppData();
  MoneyBook moneyBook = MoneyBook();
  Catalog? catalog;
  SharedPreferences? prefs;
  bool loading = true, busy = false;
  String? error;
  int page = 0;
  String query = '', category = '전체';
  final searchController = TextEditingController();
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> load() async {
    try {
      final c = Catalog.fromJson(
        jsonDecode(await rootBundle.loadString('assets/catalog.json')) as Json,
      );
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('subdrain-v1');
      final loaded = raw == null ? demoData() : AppData.decode(raw);
      final moneyRaw = p.getString(MoneyBook.storageKey);
      final loadedMoney = moneyRaw == null ? MoneyBook() : MoneyBook.decode(moneyRaw);
      if (!mounted) return;
      setState(() {
        catalog = c;
        prefs = p;
        data = loaded;
        moneyBook = loadedMoney;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '데이터를 읽지 못했어요. 저장된 데이터는 덮어쓰지 않습니다.\n$e';
          loading = false;
        });
      }
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<bool> save(AppData next) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      final ok = await prefs!.setString('subdrain-v1', next.encode());
      if (!ok) throw const FileSystemException('저장 실패');
      if (mounted) setState(() => data = next);
      return true;
    } catch (e) {
      message('저장하지 못했어요. 기존 데이터가 유지됩니다. $e');
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> saveMoney(MoneyBook next) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      final ok = await prefs!.setString(MoneyBook.storageKey, next.encode());
      if (!ok) throw const FileSystemException('저장 실패');
      if (mounted) setState(() => moneyBook = next);
      return true;
    } catch (e) {
      message('저장하지 못했어요. 기존 기록이 유지됩니다. $e');
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editMoney(
    MoneyKind kind, {
    MoneyRecord? record,
    String? category,
  }) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => MoneyEditor(
        kind: kind,
        month: month,
        record: record,
        initialCategory: category,
        onSave: (entry) => saveMoney(moneyBook.upsert(entry)),
        onDelete: record == null
            ? null : () => saveMoney(moneyBook.remove(record.id)),
      ),
    ));
  }

  Future<void> edit([Subscription? sub]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SubscriptionEditor(
          catalog: catalog!,
          subscription: sub,
          others: data.subs,
          onSave: (result) async {
            final next = data.subs.where((s) => s.id != sub?.id).toList();
            if (result.subscription != null) next.add(result.subscription!);
            final ok = await save(
              AppData(subs: next, dismissed: data.dismissed, demo: data.demo),
            );
            if (ok) message(result.delete ? '구독을 삭제했어요.' : '구독 정보를 저장했어요.');
            return ok;
          },
        ),
      ),
    );
  }

  Future<void> clearDemo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('목록을 비우고 새로 시작할까요?'),
        content: const Text('직접 추가한 구독도 함께 삭제됩니다. 필요하면 먼저 JSON을 내보내 주세요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('모두 비우기'),
          ),
        ],
      ),
    );
    if (ok == true) await save(AppData());
  }

  List<Subscription> get payments =>
      data.subs.where((s) => s.due(month) != null).toList()
        ..sort((a, b) => a.due(month)!.compareTo(b.due(month)!));
  Future<void> export({required bool share, Rect? origin}) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/subdrain-${dateKey(DateTime.now())}.json');
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          ...data.toJson(), 'moneyBook': moneyBook.toJson(),
        }),
        flush: true,
      );
      if (share) {
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/json')],
          text: '서브드레인 구독 데이터',
          sharePositionOrigin: origin,
        );
      } else {
        message('JSON 저장 완료: ${file.path}');
      }
    } catch (e) {
      message('내보내지 못했어요: $e');
    }
  }

  Widget panel(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      );
  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('서브드레인')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!),
                FilledButton(onPressed: load, child: const Text('다시 시도')),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '💵 Subdrain',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Builder(
            builder: (buttonContext) => PopupMenuButton<String>(
              tooltip: 'JSON 내보내기',
              icon: const Icon(Icons.ios_share),
              onSelected: (v) {
                final box = buttonContext.findRenderObject() as RenderBox?;
                export(
                  share: v == 'share',
                  origin: box == null
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size,
                );
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'share', child: Text('JSON 파일 공유')),
                PopupMenuItem(value: 'save', child: Text('JSON 파일 저장')),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: page == 1
          ? FloatingActionButton.extended(
              onPressed: busy ? null : () => edit(),
              label: const Text('구독 추가'),
              icon: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: (v) => setState(() {
          page = v;
          if (v == 0) {
            final now = DateTime.now();
            month = DateTime(now.year, now.month);
          }
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: '대시보드',
          ),
          NavigationDestination(
            icon: Icon(Icons.subscriptions_outlined),
            label: '내 구독',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: '내 고정지출',
          ),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: '내 급여'),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: ListView(
              key: PageStorageKey('home-tab-$page'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: [
                if (page >= 2) ...[
                  Text(
                    page == 2 ? '내 고정지출' : '내 급여',
                    style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                ],
                if (page != 0)
                  monthSelector(month, (value) => setState(() => month = value)),
                if (page <= 1) stats(),
                if (page == 1 && data.demo)
                  Card(
                    child: ListTile(
                      title: const Text('샘플 데이터로 둘러보고 있어요'),
                      subtitle: const Text('요금표와 다를 수 있는 예시 금액입니다.'),
                      trailing: TextButton(
                        onPressed: busy ? null : clearDemo,
                        child: const Text('비우고 시작'),
                      ),
                    ),
                  ),
                if (busy) const LinearProgressIndicator(),
                if (page == 0) ...[
                  CostComparison(amount: data.total(month)),
                  overlaps(),
                  calendar(),
                  upcoming(),
                  chart(),
                  cards(),
                  panel('작은 정리가 만드는 여유', [
                    const Text(
                      '최근 한 달간 사용하지 않은 구독이 있나요?\n나에게 꼭 필요한 서비스인지 확인해 보세요.',
                    ),
                  ]),
                ],
                if (page == 1) subscriptions(),
                if (page == 2)
                  FixedExpensesSection(
                    book: moneyBook,
                    month: month,
                    onAdd: (category) => editMoney(MoneyKind.fixedExpense, category: category),
                    onEdit: (record) => editMoney(record.kind, record: record),
                  ),
                if (page == 3)
                  SalarySection(
                    book: moneyBook,
                    month: month,
                    onAdd: (kind) => editMoney(kind),
                    onEdit: (record) => editMoney(record.kind, record: record),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget monthSelector(DateTime selected, ValueChanged<DateTime> onChange) => Row(
    children: [
      IconButton(
        tooltip: '이전 달',
        onPressed: () => onChange(DateTime(selected.year, selected.month - 1)),
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(child: Text(
        '${selected.year}년 ${selected.month}월',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      )),
      IconButton(
        tooltip: '다음 달',
        onPressed: () => onChange(DateTime(selected.year, selected.month + 1)),
        icon: const Icon(Icons.chevron_right),
      ),
      TextButton(
        onPressed: () {
          final now = DateTime.now();
          onChange(DateTime(now.year, now.month));
        },
        child: const Text('이번 달'),
      ),
    ],
  );

  Widget stats() {
    final previous = data.total(DateTime(month.year, month.month - 1));
    final delta = data.total(month) - previous;
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: IntrinsicHeight(child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: metric(
            isCurrent ? '이번 달 결제 예정' : '${month.month}월 결제 예정',
            won(data.total(month)),
            '지난달 대비 ${delta >= 0 ? '+' : ''}${won(delta)}',
            width: null,
          )),
          const SizedBox(width: 12),
          Expanded(child: metric(
            '구독 중인 서비스', '${data.subs.length}개', '나의 일상을 채우는 구독',
            width: null,
          )),
        ],
      )),
    );
  }

  Widget metric(
    String title,
    String value,
    String note, {
    double? width = 310,
  }) => SizedBox(
        width: width,
        child: Card(
          color: const Color(0xffe4eadf),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: sage,
                  ),
                ),
                const SizedBox(height: 8),
                Text(note),
              ],
            ),
          ),
        ),
      );
  Widget subscriptions() {
    final categories = {
      '전체',
      '엔터테인먼트',
      '생산성',
      '음악',
      '클라우드',
      '쇼핑',
      '기타',
      ...data.subs.map((s) => s.category),
    };
    final list = data.subs
        .where(
          (s) =>
              (category == '전체' || s.category == category) &&
              s.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return panel('나의 구독 · ${data.subs.length}', [
      TextField(
        controller: searchController,
        decoration: const InputDecoration(
          labelText: '서비스 검색',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => query = v),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: categories
              .map(
                (c) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: category == c,
                    onSelected: (_) => setState(() => category = c),
                  ),
                ),
              )
              .toList(),
        ),
      ),
      const SizedBox(height: 10),
      if (list.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('등록된 구독 또는 검색 결과가 없어요.'),
        ),
      ...list.map(subscriptionTile),
    ]);
  }

  Widget subscriptionTile(Subscription s) => Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: const Color(0xffe4eadf),
              child: Text(s.name.characters.first),
            ),
            title: Text(
              s.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              [
                s.plan?['name'],
                s.memo,
                '${s.category} · ${s.card}',
                '/ ${s.cycle == 'yearly' ? '년' : '월'}',
                s.due(month) == null ? '이번 달 결제 없음' : dateKey(s.due(month)!),
              ].where((v) => v != null && v != '').join('\n'),
            ),
            trailing: Text(
              won(s.amount),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onTap: () => edit(s),
          ),
          if (s.benefits.isNotEmpty)
            ExpansionTile(
              title: Text('묶음 혜택 ${s.benefits.length}개 포함'),
              subtitle: const Text('전체 구독료에 포함 · 별도 합산 없음'),
              children: s.benefits.map((b) {
                final end = b['end'] as String?;
                final expired =
                    end != null && end.compareTo(dateKey(DateTime.now())) <= 0;
                return ListTile(
                  title: Text(b['name'] as String),
                  subtitle: Text(
                    end == null
                        ? b['detail'] as String? ?? '포함 혜택'
                        : '${expired ? '무료 기간 종료 · 결제 확인 필요' : '무료 종료'}: $end',
                  ),
                );
              }).toList(),
            ),
          const Divider(),
        ],
      );
  Widget overlaps() {
    final all = findOverlaps(data.subs, dateOnly(DateTime.now()));
    final active = all.where((o) => !data.dismissed.contains(o.key)).toList();
    final hidden = all.length - active.length;
    if (all.isEmpty) return const SizedBox.shrink();
    return panel('겹치는 구독 ${active.length}건', [
      if (active.isNotEmpty)
        Text(
          '단독 구독 정리 시 연 최대 ${won(active.fold<int>(0, (sum, o) => sum + o.yearly))} 절약 가능',
        ),
      ...active.map(
        (o) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(o.benefit),
          subtitle: Text(
            '${o.owner.name} ↔ ${o.other.name}\n${o.standalone ? '단독 구독과 겹쳐요. 해지 전에 계정 연동을 확인하세요.' : '두 묶음에 모두 포함되어 있어요.'}',
          ),
          onTap: () => edit(o.other),
          trailing: TextButton(
            onPressed: busy
                ? null
                : () => save(
                      AppData(
                        subs: data.subs,
                        dismissed: {...data.dismissed, o.key},
                        demo: data.demo,
                      ),
                    ),
            child: const Text('유지할게요'),
          ),
        ),
      ),
      if (hidden > 0)
        TextButton(
          onPressed: busy
              ? null
              : () => save(AppData(subs: data.subs, demo: data.demo)),
          child: Text('숨긴 중복 알림 $hidden개 다시 보기'),
        ),
    ]);
  }

  Widget upcoming() => panel('다가오는 결제', [
        if (payments
            .where((s) => !s.due(month)!.isBefore(dateOnly(DateTime.now())))
            .isEmpty)
          const Text('선택한 달에 남은 결제가 없어요.'),
        ...payments
            .where((s) => !s.due(month)!.isBefore(dateOnly(DateTime.now())))
            .take(4)
            .map(
              (s) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.name),
                subtitle: Text(dateKey(s.due(month)!)),
                trailing: Text(won(s.amount)),
                onTap: () => edit(s),
              ),
            ),
      ]);
  Widget chart() {
    final months = List.generate(
      6,
      (i) => DateTime(month.year, month.month - 5 + i),
    );
    final totals = months.map(data.total).toList();
    final max = totals.fold<int>(1, (a, b) => a > b ? a : b);
    return panel('월별 지출 흐름 · 최근 6개월', [
      SizedBox(
        height: 110 + MediaQuery.textScalerOf(context).scale(45),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(
            6,
            (i) => Expanded(
              child: Semantics(
                label:
                    '${months[i].year}년 ${months[i].month}월 ${won(totals[i])}',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(child: Text('${(totals[i] / 1000).round()}천')),
                    const SizedBox(height: 5),
                    Container(
                      width: 28,
                      height: 90 * totals[i] / max + 2,
                      decoration: BoxDecoration(
                        color: sage.withValues(alpha: i == 5 ? 1 : .5),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    FittedBox(child: Text('${months[i].month}월', maxLines: 1)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      const Text('현재 등록된 구독 일정으로 계산한 예상 지출입니다.'),
    ]);
  }

  Widget cards() => panel('나의 결제 수단', [
        if (data.subs.isEmpty) const Text('구독에 결제 수단을 등록해 주세요.'),
        ...data.subs.map((s) => s.card).toSet().map(
              (c) => Card(
                color: const Color(0xffe4eadf),
                child: ListTile(
                  leading: const Icon(Icons.credit_card),
                  title: Text(c),
                  subtitle: Text(
                    '${data.subs.where((s) => s.card == c).length}개 구독 연결 · 선택한 달 결제 예정',
                  ),
                  trailing: Text(
                    won(
                      payments
                          .where((s) => s.card == c)
                          .fold<int>(0, (a, s) => a + s.amount),
                    ),
                  ),
                ),
              ),
            ),
      ]);
  Widget calendar() {
    final month = calendarMonth;
    final payments = data.subs.where((s) => s.due(month) != null).toList();
    final count = DateTime(month.year, month.month + 1, 0).day;
    final offset = month.weekday % 7;
    return panel('구독 결제 캘린더 · ${payments.length}건', [
      monthSelector(month, (value) => setState(() => calendarMonth = value)),
      const SizedBox(height: 12),
      Row(
        children: ['일', '월', '화', '수', '목', '금', '토']
            .map(
              (s) => Expanded(
                child: Center(child: FittedBox(child: Text(s))),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          children: List.generate(offset + count, (i) {
            final day = i - offset + 1;
            final events =
                payments.where((s) => s.due(month)!.day == day).toList();
            final current = dateKey(DateTime(month.year, month.month, day)) ==
                dateKey(DateTime.now());
            return SizedBox(
              width: constraints.maxWidth / 7,
              height: 40 + MediaQuery.textScalerOf(context).scale(54),
              child: day < 1
                  ? null
                  : InkWell(
                      onTap: events.isEmpty
                          ? null
                          : () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                builder: (_) => SafeArea(
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Text('${month.month}월 $day일'),
                                        ),
                                        ...events.map(
                                          (s) => ListTile(
                                            title: Text(s.name),
                                            subtitle: Text(won(s.amount)),
                                            onTap: () {
                                              Navigator.pop(context);
                                              edit(s);
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: current
                              ? const Color(0xffdce6d8)
                              : const Color(0xfff3f3ed),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontWeight: current
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            if (events.isNotEmpty) ...[
                              FittedBox(
                                child: Text(
                                  '${events.length}건',
                                  style: const TextStyle(color: sage),
                                ),
                              ),
                              FittedBox(
                                child: Text(
                                  won(
                                    events.fold<int>(
                                      0,
                                      (sum, s) => sum + s.amount,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            );
          }),
        ),
      ),
      const SizedBox(height: 12),
      const Text('결제가 있는 날짜를 누르면 서비스와 금액을 확인할 수 있어요.'),
    ]);
  }
}
