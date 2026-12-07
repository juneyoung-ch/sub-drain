import 'dart:convert';

import 'package:characters/characters.dart';

typedef Json = Map<String, dynamic>;
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addMonthsClamped(DateTime start, int months) {
  final target = DateTime(start.year, start.month + months);
  final last = DateTime(target.year, target.month + 1, 0).day;
  return DateTime(
    target.year,
    target.month,
    start.day > last ? last : start.day,
  );
}

DateTime? parseDate(String value) {
  final d = DateTime.tryParse(value);
  return d != null && dateKey(d) == value ? dateOnly(d) : null;
}

class Subscription {
  final String id, name, cycle, start, category, card, memo;
  final int amount;
  final Json? plan, bundle;
  final String? catalogId, iconPhoto;
  const Subscription({
    required this.id,
    required this.name,
    required this.amount,
    required this.start,
    this.cycle = 'monthly',
    this.category = '기타',
    required this.card,
    this.memo = '',
    this.plan,
    this.bundle,
    this.catalogId,
    this.iconPhoto,
  });
  factory Subscription.fromJson(Json j, {bool fromStorage = false}) {
    Object? amount = j['amount'];
    if (fromStorage && amount is double && amount.isFinite && amount == amount.truncateToDouble()) {
      amount = amount.toInt();
    } else if (fromStorage && amount is String &&
        RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+)$').hasMatch(amount.trim())) {
      amount = int.tryParse(amount.trim().replaceAll(',', ''));
    }
    final name = j['name'] as String? ?? '';
    final card = j['card'] as String? ?? '';
    var start = j['start'] as String? ?? '';
    if (fromStorage && RegExp(r'^\d{4}-\d{2}-\d{2}[T ]00:00:00(?:\.0+)?Z?$').hasMatch(start)) {
      start = start.substring(0, 10);
    }
    final cycle = j['cycle'] as String? ?? 'monthly';
    if (amount is! int ||
        amount < 1 ||
        amount > 100000000 ||
        name.trim().isEmpty ||
        name.characters.length > 40 ||
        (!fromStorage && card.trim().isEmpty) ||
        card.characters.length > 40 ||
        (j['memo'] is! String && j['memo'] != null) ||
        (j['memo'] as String? ?? '').characters.length > 120 ||
        (j['id'] is! String || (j['id'] as String).isEmpty) ||
        parseDate(start) == null ||
        !['monthly', 'yearly'].contains(cycle)) {
      throw const FormatException('잘못된 구독 데이터');
    }
    return Subscription(
      id: j['id'] as String,
      name: name,
      amount: amount,
      start: start,
      cycle: cycle,
      category: j['category'] as String? ?? '기타',
      card: card,
      memo: j['memo'] as String? ?? '',
      plan: j['plan'] as Json?,
      bundle: j['bundle'] as Json?,
      catalogId: j['catalogId'] as String?,
      iconPhoto: j['iconPhoto'] as String?,
    );
  }
  Json toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'start': start,
        'cycle': cycle,
        'category': category,
        'card': card,
        'memo': memo,
        if (catalogId != null) 'catalogId': catalogId,
        if (iconPhoto != null) 'iconPhoto': iconPhoto,
        if (plan != null) 'plan': plan,
        if (bundle != null) 'bundle': bundle,
      };
  DateTime? due(DateTime month) {
    final anchor = DateTime.parse(start);
    final delta = (month.year - anchor.year) * 12 + month.month - anchor.month;
    if (delta < 0 || (cycle == 'yearly' && delta % 12 != 0)) return null;
    return addMonthsClamped(anchor, delta);
  }

  List<Json> get benefits => objects(bundle?['benefits']);
}

List<Json> objects(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

class Catalog {
  final String checkedAt;
  final List<Json> services, bundles;
  Catalog.fromJson(Json j)
      : checkedAt = j['checkedAt'] as String,
        services = objects(j['services']),
        bundles = objects(j['bundles']);
  Json? service(String id) => find(services, id);
  Json? product(String id) => find(bundles, id);

  String serviceIdFor(Subscription subscription) {
    final savedId = subscription.catalogId ??
        subscription.plan?['serviceId'] ??
        subscription.bundle?['productId'];
    if (savedId is String) return savedId;
    final name = subscription.name.trim().toLowerCase();
    for (final service in services) {
      if ((service['name'] as String).toLowerCase() == name) {
        return service['id'] as String;
      }
    }
    return '';
  }
  static Json? find(List<Json> list, String id) {
    for (final item in list) {
      if (item['id'] == id) return item;
    }
    return null;
  }

  Json? quote(String serviceId, String planId, String cycle, int seats, {Json? priceList}) {
    final service = priceList ?? this.service(serviceId);
    final plan = find(objects(service?['plans']), planId);
    final unit = (plan?['prices'] as Map?)?[cycle];
    if (unit is! num || seats < 1 || seats > 1000) return null;
    return {
      'unit': unit,
      'total': unit * (service?['seats'] == true ? seats : 1),
      'currency': plan?['currency'] ?? 'KRW',
    };
  }

  Json? createBundle(
    String id,
    Map<String, String> choices,
    Map<String, String> optional, {
    String? planId,
  }) {
    final p = product(id);
    if (p == null) {
      final service = this.service(id);
      final plan = find(objects(service?['plans']), planId ?? '');
      final benefits = objects(plan?['benefits']);
      if (benefits.isEmpty) return null;
      return {
        'productId': id,
        'checkedAt': service?['checkedAt'] ?? checkedAt,
        'choices': <String, String>{},
        'optional': <String, Json>{},
        'benefits': benefits,
        'sources': [{'label': '공식 요금표', 'url': service?['source']}],
      };
    }
    final benefits =
        objects(p['included']).map((b) => {...b, 'kind': 'included'}).toList();
    final normalized = <String, String>{};
    for (final g in objects(p['groups'])) {
      final options = objects(g['options']);
      if (options.isEmpty) continue;
      final o = find(options, choices[g['id']] ?? '') ?? options.first;
      normalized[g['id'] as String] = o['id'] as String;
      benefits.addAll(
        objects(o['benefits']).map((b) => {...b, 'kind': 'choice'}),
      );
    }
    final selected = <String, Json>{};
    for (final o in objects(p['optional'])) {
      if (!optional.containsKey(o['id'])) continue;
      final start = optional[o['id']]!;
      final d = parseDate(start);
      if (d == null) throw const FormatException('무료 혜택 시작일을 입력해 주세요.');
      selected[o['id'] as String] = {'start': start};
      benefits.add({
        ...o,
        'kind': 'optional',
        'start': start,
        'end': dateKey(addMonthsClamped(d, o['durationMonths'] as int)),
      });
    }
    return {
      'productId': id,
      'checkedAt': p['checkedAt'],
      'choices': normalized,
      'optional': selected,
      'benefits': benefits,
      'sources': p['sources'],
    };
  }
}

class Overlap {
  final String key, benefit;
  final Subscription owner, other;
  final bool standalone;
  const Overlap(
    this.key,
    this.benefit,
    this.owner,
    this.other,
    this.standalone,
  );
  int get yearly =>
      standalone ? other.amount * (other.cycle == 'yearly' ? 1 : 12) : 0;
}

List<Overlap> findOverlaps(List<Subscription> subs, DateTime today) {
  String normalize(String s) => s.toLowerCase().replaceAll(RegExp(r'\s'), '');
  bool active(Json b) =>
      (b['end'] as String? ?? '').isEmpty ||
      (b['end'] as String).compareTo(dateKey(today)) > 0;
  final found = <String, Overlap>{};
  for (final owner in subs) {
    for (final b in owner.benefits.where(active)) {
      final aliases = (b['aliases'] as List? ?? []).cast<String>();
      bool matches(String name) =>
          aliases.any((a) => normalize(name).contains(normalize(a)));
      if (aliases.isEmpty) continue;
      for (final other in subs) {
        if (owner.id == other.id) continue;
        final standalone = matches(other.name);
        if (!standalone &&
            !other.benefits
                .where(active)
                .any((b) => matches(b['name'] as String))) {
          continue;
        }
        final ids = [owner.id, other.id]..sort();
        final key = standalone
            ? '${owner.id}:${b['id']}:${other.id}'
            : 'bundle:${b['id']}:${ids.join(':')}';
        found.putIfAbsent(
          key,
          () => Overlap(key, b['name'] as String, owner, other, standalone),
        );
      }
    }
  }
  return found.values.toList();
}

class AppData {
  final List<Subscription> subs;
  final Set<String> dismissed;
  final bool demo;
  final List<Object?> recoverySubs;
  AppData({List<Subscription>? subs, Set<String>? dismissed, this.demo = false,
    this.recoverySubs = const [],
  }) : subs = subs ?? [], dismissed = dismissed ?? {};

  AppData copyWith({List<Subscription>? subs, Set<String>? dismissed}) => AppData(
    subs: subs ?? this.subs, dismissed: dismissed ?? this.dismissed,
    demo: demo, recoverySubs: recoverySubs,
  );

  factory AppData.decode(String raw, {bool recoverRecords = false}) {
    final j = jsonDecode(raw) as Json;
    if (j['subs'] is! List ||
        (j.containsKey('demo') && j['demo'] is! bool) ||
        (j.containsKey('dismissed') && j['dismissed'] is! List)) {
      throw const FormatException('잘못된 저장 데이터');
    }
    final recovery = List<Object?>.of(j['recoverySubs'] as List? ?? const []);
    final subs = <Subscription>[];
    final ids = <String>{};
    for (final entry in j['subs'] as List) {
      try {
        if (entry is! Json) throw const FormatException('잘못된 구독 데이터');
        final sub = Subscription.fromJson(entry, fromStorage: recoverRecords);
        if (!ids.add(sub.id)) throw const FormatException('중복 ID');
        subs.add(sub);
      } on FormatException {
        if (!recoverRecords) rethrow;
        recovery.add(entry);
      } on TypeError {
        if (!recoverRecords) rethrow;
        recovery.add(entry);
      }
    }
    return AppData(
      subs: subs,
      dismissed: (j['dismissed'] as List? ?? []).cast<String>().toSet(),
      demo: j['demo'] == true,
      recoverySubs: recovery,
    );
  }
  Json toJson() => {
        'demo': demo,
        'subs': subs.map((s) => s.toJson()).toList(),
        'dismissed': dismissed.toList(),
        if (recoverySubs.isNotEmpty) 'recoverySubs': recoverySubs,
      };
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
  int total(DateTime month) => subs
      .where((s) => s.due(month) != null)
      .fold(0, (sum, s) => sum + s.amount);
}

AppData demoData() {
  final rows = <List<Object>>[
    ['Netflix', 17000, 5, '엔터테인먼트', '현대카드 · 4821', '프리미엄'],
    ['Spotify', 10900, 8, '음악', '현대카드 · 4821', '개인 프리미엄'],
    ['YouTube Premium', 14900, 12, '엔터테인먼트', '신한카드 · 9032', '개인 멤버십'],
    ['iCloud+', 3300, 18, '클라우드', '현대카드 · 4821', '200GB'],
    ['Notion', 12000, 22, '생산성', '신한카드 · 9032', 'Plus 요금제'],
    ['Figma', 22000, 27, '생산성', '현대카드 · 4821', 'Professional'],
  ];
  return AppData(
    demo: true,
    subs: List.generate(rows.length, (i) {
      final r = rows[i];
      return Subscription(
        id: 'demo-$i',
        name: r[0] as String,
        amount: r[1] as int,
        start: '2026-01-${r[2].toString().padLeft(2, '0')}',
        category: r[3] as String,
        card: r[4] as String,
        memo: r[5] as String,
      );
    }),
  );
}
