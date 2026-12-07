import 'dart:async';

import 'package:flutter/material.dart';
import 'package:subdrain_flutter/widgets/toss_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/money_book.dart';
import 'package:subdrain_flutter/money_editor.dart';

void main() {
  testWidgets('savings require an account and preserve input after save failure', (tester) async {
    var calls = 0;
    MoneyRecord? submitted;
    await tester.pumpWidget(MaterialApp(home: MoneyEditor(
      kind: MoneyKind.saving, month: DateTime(2026, 11),
      onSave: (r) async { calls++; submitted = r; return false; },
    )));
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '500000');
    await tester.scrollUntilVisible(find.widgetWithText(TossButton, '저축 저장할게요'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TossButton, '저축 저장할게요'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('어느 계좌에 저축했는지 입력해 주세요.'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('money-account')));
    await tester.enterText(find.byKey(const ValueKey('money-account')), '국민은행 적금');
    await tester.scrollUntilVisible(find.widgetWithText(TossButton, '저축 저장할게요'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TossButton, '저축 저장할게요'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(submitted!.amount, 500000);
    expect(submitted!.account, '국민은행 적금');
    expect(submitted!.date.startsWith('2026-11-'), isTrue);
    expect(find.textContaining('입력한 내용을 유지'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending save blocks editing and double submissions', (tester) async {
    final pending = Completer<bool>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: MoneyEditor(
      kind: MoneyKind.income, month: DateTime(2026, 11),
      onSave: (_) { calls++; return pending.future; },
    )));
    await tester.enterText(find.byKey(const ValueKey('money-amount')), '3000000');
    await tester.scrollUntilVisible(find.widgetWithText(TossButton, '급여 저장할게요'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TossButton, '급여 저장할게요'));
    await tester.pump();
    final guard = find.ancestor(of: find.byType(Form),
        matching: find.byType(IgnorePointer)).first;
    expect(tester.widget<IgnorePointer>(guard).ignoring, isTrue);
    expect(calls, 1);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(tester.widget<IgnorePointer>(guard).ignoring, isFalse);
    expect(tester.takeException(), isNull);
  });
}
