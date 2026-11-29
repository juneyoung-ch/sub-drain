import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/launch_animation.dart';

Widget app({bool reduceMotion = false, Future<void>? firstFrameReady}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: LaunchAnimation(
          firstFrameReady: firstFrameReady ?? Future<void>.value(),
          child: const Scaffold(body: Text('대시보드 준비 완료')),
        ),
      ),
    );

void main() {
  testWidgets('plays the intro, closes it and does not replay on rebuild',
      (tester) async {
    final ready = Completer<void>();
    await tester.pumpWidget(app(firstFrameReady: ready.future));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('새는 구독료, 이제 한눈에.'), findsOneWidget);
    ready.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('새는 구독료, 이제 한눈에.'), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('새는 구독료, 이제 한눈에.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('새는 구독료, 이제 한눈에.'), findsNothing);
    expect(find.text('대시보드 준비 완료'), findsOneWidget);
    await tester.pumpWidget(app());
    expect(find.text('새는 구독료, 이제 한눈에.'), findsNothing);
  });

  testWidgets('reduced motion opens the app immediately', (tester) async {
    await tester.pumpWidget(app(reduceMotion: true));
    expect(find.text('새는 구독료, 이제 한눈에.'), findsNothing);
    expect(find.text('대시보드 준비 완료'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('disposing during animation leaves no active ticker',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
