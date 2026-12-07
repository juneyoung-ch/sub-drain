import 'package:flutter/material.dart';
import 'package:subdrain_flutter/widgets/toss_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subdrain_flutter/domain.dart';
import 'package:subdrain_flutter/main.dart';
import 'package:subdrain_flutter/money_book.dart';

Future<void> openApp(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(SubdrainApp(firstFrameReady: Future<void>.value()));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
}
Future<void> tab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}
Future<void> reach(WidgetTester tester, Finder target, {double delta = 250}) async {
  await tester.scrollUntilVisible(target, delta, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}
Future<void> finish(WidgetTester tester, String label) async {
  final button = find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is TossButton),
  );
  await reach(tester, button);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('populated finance pages support narrow phones and large text', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final now = DateTime.now();
    final date = dateKey(DateTime(now.year, now.month, 1));
    SharedPreferences.setMockInitialValues({
      'subdrain-v1': demoData().encode(),
      MoneyBook.storageKey: MoneyBook(records: [
        MoneyRecord(id: 'f', kind: MoneyKind.fixedExpense, name: '실손보험',
            amount: 70000, date: date, category: '보험'),
        MoneyRecord(id: 'i', kind: MoneyKind.income, name: '이번 달 급여',
            amount: 3000000, date: date, category: '급여'),
        MoneyRecord(id: 's', kind: MoneyKind.saving, name: '정기 적금',
            amount: 500000, date: date, category: '적금', account: '국민은행 생활비 비상금 계좌'),
      ]).encode(),
    });
    await openApp(tester);
    expect(find.text('이번 달 사용 가능 금액'), findsOneWidget);
    expect(find.text('2,349,900원'), findsOneWidget);
    await tab(tester, '내 고정지출');
    await reach(tester, find.text('실손보험'));
    expect(tester.takeException(), isNull);
    await tab(tester, '내 급여');
    await reach(tester, find.text('저축 내역'));
    expect(tester.takeException(), isNull);
    await reach(tester, find.text('정기 적금'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fixed expenses, salary and account savings persist independently', (tester) async {
    final legacy = demoData().encode();
    SharedPreferences.setMockInitialValues({'subdrain-v1': legacy});
    await openApp(tester);
    await tab(tester, '내 구독');
    expect(find.text('내가 선택한 구독들'), findsNothing);
    expect(find.text('흩어져 있던 구독, 이제 한곳에서 가볍게 관리하세요.'), findsNothing);
    final left = tester.getRect(find.ancestor(
        of: find.text('이번 달 결제 예정'), matching: find.byType(Card)));
    final right = tester.getRect(find.ancestor(
        of: find.text('구독 중인 서비스'), matching: find.byType(Card)));
    expect(left.right, lessThan(right.left));
    expect(left.top, right.top);

    await tab(tester, '내 고정지출');
    await reach(tester, find.text('보험'));
    await tester.tap(find.text('보험'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '고정지출 이름'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '70000');
    await finish(tester, '고정지출 저장할게요');
    final prefs = await SharedPreferences.getInstance();
    var book = MoneyBook.decode(prefs.getString(MoneyBook.storageKey)!);
    final now = DateTime.now();
    expect(book.total(MoneyKind.fixedExpense, now), 70000);

    await tab(tester, '내 급여');
    await reach(tester, find.text('급여 기록'));
    await tester.tap(find.text('급여 기록'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '3000000');
    await finish(tester, '급여 저장할게요');

    await reach(tester, find.text('저축 기록'), delta: -250);
    await tester.tap(find.text('저축 기록'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '500000');
    await tester.ensureVisible(find.byKey(const ValueKey('money-account')));
    await tester.enterText(find.byKey(const ValueKey('money-account')), '국민은행 적금');
    await finish(tester, '저축 저장할게요');
    book = MoneyBook.decode(prefs.getString(MoneyBook.storageKey)!);
    expect(book.total(MoneyKind.income, now), 3000000);
    expect(book.total(MoneyKind.saving, now), 500000);
    expect(book.savingsByAccount(now), {'국민은행 적금': 500000});
    expect(prefs.getString('subdrain-v1'), legacy);

    await tester.pumpWidget(const SizedBox());
    await openApp(tester);
    await tab(tester, '내 급여');
    expect(find.text('3,000,000원'), findsWidgets);
    expect(find.text('500,000원'), findsWidgets);
    await reach(tester, find.byTooltip('다음 달'), delta: -250);
    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('0원'), findsWidgets);
    expect(find.text('3,000,000원'), findsNothing);
    await tab(tester, '내 고정지출');
    expect(find.text('70,000원'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit and confirmed deletion affect only the money record', (tester) async {
    final now = DateTime.now();
    final legacy = demoData().encode();
    final book = MoneyBook(records: [MoneyRecord(
      id: 'insurance', kind: MoneyKind.fixedExpense, name: '실손보험',
      amount: 70000, date: dateKey(DateTime(now.year, now.month, 1)),
      category: '보험',
    )]);
    SharedPreferences.setMockInitialValues({
      'subdrain-v1': legacy, MoneyBook.storageKey: book.encode(),
    });
    await openApp(tester);
    await tab(tester, '내 고정지출');
    await reach(tester, find.text('실손보험'));
    await tester.tap(find.text('실손보험'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '85000');
    await finish(tester, '고정지출 저장할게요');
    final prefs = await SharedPreferences.getInstance();
    expect(MoneyBook.decode(prefs.getString(MoneyBook.storageKey)!)
        .total(MoneyKind.fixedExpense, now), 85000);
    await tester.tap(find.text('실손보험'));
    await tester.pumpAndSettle();
    await finish(tester, '고정지출 삭제');
    await tester.tap(find.text('돌아갈게요'));
    await tester.pumpAndSettle();
    expect(MoneyBook.decode(prefs.getString(MoneyBook.storageKey)!).records, hasLength(1));
    await tester.tap(find.text('고정지출 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제할게요'));
    await tester.pumpAndSettle();
    expect(MoneyBook.decode(prefs.getString(MoneyBook.storageKey)!).records, isEmpty);
    expect(prefs.getString('subdrain-v1'), legacy);
    expect(tester.takeException(), isNull);
  });
}
