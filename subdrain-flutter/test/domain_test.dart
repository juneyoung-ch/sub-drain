import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/domain.dart';

Subscription sub({
  String id = 's',
  String name = 'Netflix',
  String start = '2026-01-31',
  String cycle = 'monthly',
  int amount = 17000,
  Json? bundle,
}) =>
    Subscription(
      id: id,
      name: name,
      amount: amount,
      start: start,
      cycle: cycle,
      card: '카드',
      bundle: bundle,
    );
void main() {
  late Catalog catalog;
  setUpAll(() {
    catalog = Catalog.fromJson(
      jsonDecode(File('assets/catalog.json').readAsStringSync()) as Json,
    );
  });
  test(
    'monthly recurrence clamps without drifting and never bills before start',
    () {
      final s = sub();
      expect(s.due(DateTime(2025, 12)), isNull);
      expect(dateKey(s.due(DateTime(2026, 2))!), '2026-02-28');
      expect(dateKey(s.due(DateTime(2026, 3))!), '2026-03-31');
      expect(dateKey(s.due(DateTime(2026, 4))!), '2026-04-30');
    },
  );
  test('legacy names resolve to logos and explicit custom icons survive reload', () {
    final legacy = sub(name: 'Netflix');
    expect(catalog.serviceIdFor(legacy), 'netflix');
    final logo = catalog.service('netflix')!['icon'] as String;
    expect(base64Decode(logo), isNotEmpty);

    final manual = Subscription.fromJson({
      ...legacy.toJson(),
      'catalogId': '',
      'iconPhoto': logo,
    });
    final restored = AppData.decode(AppData(subs: [manual]).encode()).subs.single;
    expect(catalog.serviceIdFor(restored), isEmpty);
    expect(restored.iconPhoto, logo);
  });

  test('yearly leap day clamps and recovers on next leap year', () {
    final s = sub(start: '2024-02-29', cycle: 'yearly');
    expect(s.due(DateTime(2023, 2)), isNull);
    expect(s.due(DateTime(2025, 3)), isNull);
    expect(dateKey(s.due(DateTime(2025, 2))!), '2025-02-28');
    expect(dateKey(s.due(DateTime(2028, 2))!), '2028-02-29');
    expect(dateKey(addMonthsClamped(DateTime(2024, 2, 29), 12)), '2025-02-28');
  });
  test('rejects normalized invalid dates', () {
    for (final value in ['2026-02-30', '2026-13-01', '2026-1-01', '', 'nope']) {
      expect(parseDate(value), isNull);
    }
    expect(parseDate('2024-02-29'), DateTime(2024, 2, 29));
  });
  test('KRW price supports seats and yearly total; USD stays USD', () {
    expect(catalog.quote('notion', 'plus', 'yearly', 3)?['total'], 504000);
    expect(catalog.quote('figma', 'full', 'yearly', 2)?['total'], 384);
    expect(catalog.quote('figma', 'full', 'yearly', 2)?['currency'], 'USD');
    expect(catalog.quote('figma', 'full', 'monthly', 1), isNull);
    expect(catalog.quote('notion', 'plus', 'monthly', 0), isNull);
    expect(catalog.quote('notion', 'plus', 'monthly', 1001), isNull);
    expect(catalog.quote('netflix', 'premium', 'monthly', 5)?['total'], 17000);
  });
  test('bundle single selection, included benefits and optional expiry', () {
    final bundle = catalog.createBundle(
      'naver',
      {'content': 'netflix'},
      {'uber': '2024-02-29'},
    )!;
    final benefits = objects(bundle['benefits']);
    expect(benefits.any((b) => b['id'] == 'netflix'), isTrue);
    expect(benefits.any((b) => b['id'] == 'spotify'), isFalse);
    expect(benefits.singleWhere((b) => b['id'] == 'uber')['end'], '2025-02-28');
    expect(bundle['choices'], {'content': 'netflix'});
    expect(
      () => catalog.createBundle('naver', {}, {'uber': ''}),
      throwsFormatException,
    );
    expect(
      () => catalog.createBundle('naver', {}, {'uber': '2026-02-30'}),
      throwsFormatException,
    );
    final changed = catalog.createBundle('naver', {'content': 'spotify'}, {})!;
    expect(
      objects(changed['benefits']).any((b) => b['id'] == 'netflix'),
      isFalse,
    );
    expect(objects(changed['benefits']).any((b) => b['id'] == 'uber'), isFalse);
  });
  test('bundle benefits never add separate payment amounts', () {
    final bundle = catalog.createBundle(
      'naver',
      {'content': 'netflix'},
      {'uber': '2026-01-01'},
    );
    final data = AppData(subs: [sub(amount: 4900, bundle: bundle)]);
    expect(data.total(DateTime(2026, 2)), 4900);
    expect(data.total(DateTime(2025, 12)), 0);
  });
  test(
      'overlap detects aliases and yearly savings, excludes expired benefit at boundary',
      () {
    final bundle = catalog.createBundle(
      'naver',
      {'content': 'netflix'},
      {'uber': '2025-01-31'},
    );
    final owner = sub(
      id: 'owner',
      name: '네이버플러스',
      amount: 4900,
      bundle: bundle,
    );
    final netflix = sub(id: 'netflix');
    final uber = sub(id: 'uber', name: '우버 원', cycle: 'yearly', amount: 50000);
    var overlaps = findOverlaps([owner, netflix, uber], DateTime(2026, 1, 30));
    expect(overlaps.length, 2);
    expect(overlaps.singleWhere((o) => o.other.id == 'netflix').yearly, 204000);
    expect(overlaps.singleWhere((o) => o.other.id == 'uber').yearly, 50000);
    overlaps = findOverlaps([owner, netflix, uber], DateTime(2026, 1, 31));
    expect(overlaps.length, 1);
    expect(findOverlaps([owner], DateTime(2026, 1, 30)), isEmpty);
  });
  test(
    'two bundles deduplicate reciprocal overlap and have no invented savings',
    () {
      final b = catalog.createBundle('naver', {'content': 'netflix'}, {});
      final result = findOverlaps([
        sub(id: 'a', name: '멤버십 A', bundle: b),
        sub(id: 'b', name: '멤버십 B', bundle: b),
      ], DateTime(2026));
      expect(result.where((o) => o.benefit.contains('Netflix')).length, 1);
      expect(result.every((o) => !o.standalone && o.yearly == 0), isTrue);
    },
  );
  test(
    'storage/export roundtrip retains actual price, choices and dismissed keys',
    () {
      final s = sub(
        amount: 1234,
        bundle: catalog.createBundle('naver', {'content': 'spotify'}, {}),
      );
      final original = AppData(
        subs: [s],
        dismissed: {'owner:spotify:s'},
        demo: true,
      );
      final restored = AppData.decode(original.encode());
      expect(restored.toJson(), original.toJson());
      expect(restored.subs.single.amount, 1234);
      expect(restored.dismissed.contains('owner:spotify:s'), isTrue);
    },
  );
  test('corrupt storage rejected rather than converted to empty state', () {
    for (final j in <Json>[
      {},
      {'subs': null},
      {'subs': {}},
      {'subs': [], 'demo': 'true'},
      {'subs': [], 'dismissed': null},
    ]) {
      expect(() => AppData.decode(jsonEncode(j)), throwsFormatException);
    }
    final valid = sub().toJson();
    for (final invalid in <Json>[
      {...valid, 'name': 'x' * 41},
      {...valid, 'card': 'x' * 41},
      {...valid, 'memo': 'x' * 121},
      {...valid, 'amount': 0},
      {...valid, 'amount': 100000001},
      {...valid, 'amount': 1.5},
      {...valid, 'start': '2026-02-30'},
      {...valid, 'cycle': 'weekly'},
      {...valid, 'id': ''},
    ]) {
      expect(() => Subscription.fromJson(invalid), throwsFormatException);
    }
    expect(
      () => AppData.decode(
        jsonEncode({
          'subs': [valid, valid],
        }),
      ),
      throwsFormatException,
    );
  });
  test('input and persisted lengths count graphemes consistently', () {
    final valid = sub().toJson();
    final emojiName = '😀' * 40;
    final restored = Subscription.fromJson({
      ...valid,
      'name': emojiName,
      'card': '💳' * 40,
      'memo': '🌿' * 120,
    });
    expect(restored.name, emojiName);
    expect(
      () => Subscription.fromJson({...valid, 'name': '😀' * 41}),
      throwsFormatException,
    );
    expect(
      () => Subscription.fromJson({...valid, 'memo': '🌿' * 121}),
      throwsFormatException,
    );
  });
  test('startup recovers whole won amounts and preserves rejected records across saves', () {
    final base = sub().toJson();
    final bad = {...base, 'id': 'bad', 'amount': 1.5};
    final invalidDate = {...base, 'id': 'date', 'start': '2026-02-30'};
    final legacy = {...base, 'amount': '17,000', 'start': '2026-01-31T00:00:00.000', 'card': ''};
    final stored = jsonEncode({
      'subs': [legacy, {...base, 'id': 'b', 'amount': 1200.0}, bad, invalidDate, legacy, null],
      'dismissed': ['saved'],
    });
    final recovered = AppData.decode(stored, recoverRecords: true);
    expect(recovered.total(DateTime(2026, 2)), 18200);
    expect(recovered.subs.first.start, '2026-01-31');
    expect(recovered.subs.first.card, isEmpty);
    expect(recovered.recoverySubs, [bad, invalidDate, legacy, null]);
    final edited = recovered.copyWith(subs: [sub(id: 'new')]);
    final reopened = AppData.decode(edited.encode(), recoverRecords: true);
    expect(reopened.subs.single.id, 'new');
    expect(reopened.recoverySubs, recovered.recoverySubs);
    expect(reopened.toJson()['recoverySubs'], recovered.recoverySubs);
    expect(reopened.dismissed, {'saved'});
  });
  test('first run sample data matches web six examples', () {
    final data = demoData();
    expect(data.demo, isTrue);
    expect(data.subs.length, 6);
    expect(data.total(DateTime(2026, 11)), 80100);
    expect(AppData().total(DateTime(2026, 11)), 0);
  });
}
