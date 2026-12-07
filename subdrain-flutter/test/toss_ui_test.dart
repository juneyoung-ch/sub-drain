import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/widgets/toss_ui.dart';

void main() {
  testWidgets('press responds immediately, drag cancels action, tap and keyboard activate once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [
      TossButton(onPressed: () => taps++, child: const Text('눌러 주세요')),
      const SizedBox(height: 1200),
    ]))));
    final button = find.text('눌러 주세요');
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final scale = tester.widget<ScaleTransition>(find.byType(ScaleTransition).first).scale.value;
    expect(scale, closeTo(.96, .001));
    await gesture.moveBy(const Offset(0, 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
  });

  testWidgets('nested actions run only the inner action and disabled buttons stay inactive', (tester) async {
    var outer = 0, inner = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      TossBounceButton(onTap: () => outer++, child: TossButton(onPressed: () => inner++, child: const Text('안쪽'))),
      const TossButton(onPressed: null, child: Text('잠시만요')),
    ]))));
    await tester.tap(find.text('안쪽'));
    await tester.tap(find.text('잠시만요'));
    await tester.pumpAndSettle();
    expect(inner, 1);
    expect(outer, 0);
  });

  testWidgets('rolling numbers update from their current value including negatives', (tester) async {
    Future<void> show(int value) => tester.pumpWidget(MaterialApp(home: Scaffold(body: TossRollingNumber(value))));
    await show(80000);
    await tester.pumpAndSettle();
    expect(find.text('80,000원'), findsOneWidget);
    await show(-1000);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('-1,000원'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('-1,000원'), findsOneWidget);
  });

  testWidgets('reduced motion shows final numbers and staggered content immediately', (tester) async {
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: const TossStaggeredItem(index: 100, child: TossRollingNumber(12000)),
    )));
    await tester.pump();
    expect(find.text('12,000원'), findsOneWidget);
    expect(tester.widget<FadeTransition>(find.byType(FadeTransition).first).opacity.value, 1);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom sheet responds to keyboard insets and returns its selection', (tester) async {
    String? choice;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TossButton(onPressed: () async {
        choice = await showTossBottomSheet<String>(context: context, builder: (context) => TossSheetContent(
          title: const Text('이름을 입력해 주세요'), content: const TextField(),
          actions: [TossButton(onPressed: () => Navigator.pop(context, 'saved'), child: const Text('저장할게요'))],
        ));
      }, child: const Text('열어볼게요')),
    ))));
    await tester.tap(find.text('열어볼게요'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('저장할게요'));
    await tester.pumpAndSettle();
    expect(choice, 'saved');
    tester.view.resetViewInsets();
  });
}
