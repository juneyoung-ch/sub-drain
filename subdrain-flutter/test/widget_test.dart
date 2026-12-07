import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subdrain_flutter/domain.dart';
import 'package:subdrain_flutter/editor.dart';
import 'package:subdrain_flutter/main.dart';

Future<void> pumpHome(WidgetTester tester) async {
  // Asset loading uses real file I/O in the Flutter test binding.
  await tester.runAsync(() async {
    await tester.pumpWidget(SubdrainApp(firstFrameReady: Future<void>.value()));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
}

void main() {
  late Catalog catalog;
  setUpAll(() async {
    catalog = Catalog.fromJson(
      jsonDecode(await rootBundle.loadString('assets/catalog.json')) as Json,
    );
  });
  testWidgets('one invalid saved subscription does not block the home screen or change storage', (tester) async {
    final raw = jsonEncode({'subs': [
      {'id': 'legacy', 'name': '기존 구독', 'amount': '3,300', 'start': '2020-01-01'},
      {'id': 'broken', 'name': '확인 필요', 'amount': -1},
    ]});
    SharedPreferences.setMockInitialValues({'subdrain-v1': raw});
    await pumpHome(tester);
    expect(find.text('확인이 필요한 구독 1건'), findsOneWidget);
    expect(find.text('3,300원'), findsWidgets);
    await tester.tap(find.text('내 구독'));
    await tester.pumpAndSettle();
    expect(find.text('나의 구독 · 1'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('subdrain-v1'), raw);
    expect(tester.takeException(), isNull);
  });
  testWidgets('dashboard loads sample data and navigation screens', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.text('80,100원'), findsWidgets);
    expect(find.text('나의 구독 한눈에'), findsNothing);
    expect(find.text('흩어져 있던 구독, 이제 한곳에서 가볍게 관리하세요.'), findsNothing);
    expect(find.text('샘플 데이터로 둘러보고 있어요'), findsNothing);
    expect(find.text('구독 추가'), findsNothing);
    expect(find.widgetWithText(TextField, '서비스 검색'), findsNothing);
    await tester.tap(find.text('내 고정지출'));
    await tester.pumpAndSettle();
    expect(find.text('고정지출 추가'), findsOneWidget);
    expect(find.text('보험'), findsOneWidget);
    await tester.tap(find.text('내 급여'));
    await tester.pumpAndSettle();
    expect(find.text('급여 기록'), findsOneWidget);
    expect(find.text('저축 기록'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'narrow phone navigates and opens a native editor without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      await pumpHome(tester);
      expect(find.text('80,100원'), findsWidgets);
      final paymentCard = tester.getRect(find.ancestor(
        of: find.text('이번 달 결제 예정'),
        matching: find.byType(Card),
      ));
      final servicesCard = tester.getRect(find.ancestor(
        of: find.text('구독 중인 서비스'),
        matching: find.byType(Card),
      ));
      expect(paymentCard.right, lessThan(servicesCard.left));
      expect(paymentCard.top, servicesCard.top);
      expect(paymentCard.height, servicesCard.height);
      final comparison = tester.getRect(
        find.byKey(const ValueKey('cost-comparison')),
      );
      expect(comparison.top, greaterThan(paymentCard.bottom));
      expect(comparison.left, paymentCard.left);
      expect(comparison.right, servicesCard.right);
      expect(tester.takeException(), isNull);
      for (final tab in ['내 구독', '내 고정지출', '내 급여', '홈']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.text('내 구독'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('구독 추가'));
      await tester.pumpAndSettle();
      expect(find.text('새 구독 추가'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '서비스 이름'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('large text phone shows calendar and chart without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('월별 지출 흐름 · 최근 3개월'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('구독 결제 캘린더 · 6건'),
      -350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('bundle expansion survives scrolling and switching tabs', (
    tester,
  ) async {
    final data = AppData(subs: [
      for (final id in ['A', 'B'])
        Subscription(
          id: id,
          name: '구독 $id',
          amount: 1000,
          start: '2026-01-01',
          card: '카드',
          bundle: {
            'benefits': [
              {'name': '혜택 $id'},
            ],
          },
        ),
    ]);
    SharedPreferences.setMockInitialValues({'subdrain-v1': data.encode()});
    await pumpHome(tester);
    await tester.tap(find.text('내 구독'));
    await tester.pumpAndSettle();

    final firstTile = find.text('묶음 혜택 1개 포함').first;
    await Scrollable.ensureVisible(tester.element(firstTile), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(firstTile);
    await tester.pumpAndSettle();
    expect(find.text('혜택 A'), findsOneWidget);

    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 구독'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('혜택 A'), findsOneWidget);
    expect(find.text('혜택 B'), findsNothing);
  });

  testWidgets('search query text and filter survive navigation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    await tester.tap(find.text('내 구독'));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, '서비스 검색');
    await tester.scrollUntilVisible(
      search,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(search, 'Netflix');
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 고정지출'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 구독'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      search,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<TextField>(search).controller!.text, 'Netflix');
  });
  testWidgets(
    'existing actual amount survives opening and a failed save retains editor',
    (tester) async {
      final s = Subscription(
        id: 'test',
        name: 'Notion',
        amount: 9999,
        start: '2026-01-31',
        card: '카드',
        plan: {'serviceId': 'notion', 'planId': 'plus', 'seats': 2},
      );
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SubscriptionEditor(
            catalog: catalog,
            subscription: s,
            others: [s],
            onSave: (result) async {
              calls++;
              expect(result.subscription!.amount, 9999);
              return false;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final amountField = find.widgetWithText(TextFormField, '실제 결제 금액 (KRW)');
      await tester.scrollUntilVisible(
        amountField,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('9999'), findsOneWidget);
      final save = find.text('구독 저장할게요');
      await tester.scrollUntilVisible(
        save,
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('구독 정보 수정'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('saving from the bottom validates a required field above the viewport', (tester) async {
    var saves = 0;
    await tester.pumpWidget(MaterialApp(home: SubscriptionEditor(
      catalog: catalog,
      subscription: const Subscription(id: 'old', name: ' ', amount: 1000, start: '2026-01-01', card: '카드'),
      others: const [],
      onSave: (_) async { saves++; return false; },
    )));
    await tester.ensureVisible(find.text('구독 저장할게요'));
    await tester.tap(find.text('구독 저장할게요'));
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(find.text('입력해 주세요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('pending persistence disables the entire editor form', (
    tester,
  ) async {
    final pending = Completer<bool>();
    var saves = 0;
    final original = Subscription(
      id: 'pending',
      name: '서비스',
      amount: 1000,
      start: '2026-01-01',
      card: '카드',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionEditor(
          catalog: catalog,
          subscription: original,
          others: [original],
          onSave: (_) {
            saves++;
            return pending.future;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('구독 저장할게요'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(find.text('구독 저장할게요')), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.text('구독 저장할게요'));
    await tester.pump();
    final guard = find
        .ancestor(of: find.byType(Form), matching: find.byType(IgnorePointer))
        .first;
    expect(tester.widget<IgnorePointer>(guard).ignoring, isTrue);
    expect(saves, 1);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(tester.widget<IgnorePointer>(guard).ignoring, isFalse);
    expect(find.text('구독 정보 수정'), findsOneWidget);
  });
  testWidgets(
    'clear sample data requires confirmation and persists empty state',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpHome(tester);
      await tester.tap(find.text('내 구독'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('비우고 시작'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('돌아갈게요'));
      await tester.pumpAndSettle();
      expect(find.text('80,100원'), findsWidgets);
      await tester.tap(find.text('비우고 시작'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모두 비울게요'));
      await tester.pumpAndSettle();
      expect(find.text('샘플 데이터로 둘러보고 있어요'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      final saved = AppData.decode(prefs.getString('subdrain-v1')!);
      expect(saved.subs, isEmpty);
      expect(saved.demo, isFalse);
    },
  );
}
