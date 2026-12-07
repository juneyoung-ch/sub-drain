import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/cost_comparison.dart';

Future<void> showComparison(WidgetTester tester, int amount) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: CostComparison(amount: amount),
        ),
      ),
    ));

void main() {
  testWidgets('sample total shows independent affordable quantities', (tester) async {
    await showComparison(tester, 80100);
    await tester.pumpAndSettle();
    expect(find.text('80,100원, 구독 말고 여기에 썼다면?'), findsOneWidget);
    expect(find.text('🍚 식사 8끼'), findsOneWidget);
    expect(find.text('☕ 커피 17잔'), findsOneWidget);
    expect(find.text('🎬 영화 5편'), findsOneWidget);
    expect(find.textContaining('비교용 예시 단가'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quantities update when the monthly total changes', (tester) async {
    await showComparison(tester, 45000);
    expect(find.text('🍚 식사 4끼'), findsOneWidget);
    expect(find.text('☕ 커피 10잔'), findsOneWidget);
    expect(find.text('🎬 영화 3편'), findsOneWidget);
    await showComparison(tester, 10000);
    expect(find.text('🍚 식사 1끼'), findsOneWidget);
    expect(find.text('☕ 커피 2잔'), findsOneWidget);
    expect(find.textContaining('🎬 영화'), findsNothing);
  });

  testWidgets('zero total does not suggest unused spending', (tester) async {
    await showComparison(tester, 0);
    expect(find.text('0원 · 이번 달 결제 예정'), findsOneWidget);
    expect(find.textContaining('안 쓰는 구독'), findsNothing);
    expect(find.textContaining('🍚 식사'), findsNothing);
  });

  testWidgets('small amounts show a price gap instead of zero purchases', (tester) async {
    await showComparison(tester, 1000);
    expect(
      find.text('커피 한 잔(예시 4,500원)까지 3,500원 차이예요.'),
      findsOneWidget,
    );
    expect(find.textContaining('🍚 식사'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
