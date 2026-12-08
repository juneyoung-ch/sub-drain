import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:subdrain_flutter/widgets/toss_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subdrain_flutter/domain.dart';
import 'package:subdrain_flutter/online_catalog.dart';
import 'package:subdrain_flutter/service_picker.dart';

void main() {
  final catalog = decodeOnlineCatalog(File('assets/catalog.json').readAsStringSync());

  test('every built-in service has a distinct decodable icon', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final seen = <String>{};
    for (final service in catalog.services) {
      final icon = service['icon'] as String?;
      expect(icon, isNotNull, reason: service['id'] as String);
      expect(seen.add(icon!), isTrue, reason: service['id'] as String);
      final codec = await ui.instantiateImageCodec(base64Decode(icon));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThanOrEqualTo(40));
      expect(frame.image.height, frame.image.width);
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('older online catalogs inherit missing icons by service ID', () {
    final json = jsonDecode(File('assets/catalog.json').readAsStringSync()) as Json;
    final services = json['services'] as List;
    services.firstWhere((s) => s['id'] == 'tving').remove('icon');
    final remote = decodeOnlineCatalog(jsonEncode(json), bundled: catalog);
    expect(remote.service('tving')!['icon'], catalog.service('tving')!['icon']);
  });

  test('older online catalogs keep bundled collected plans until refreshed', () {
    final json = jsonDecode(File('assets/catalog.json').readAsStringSync()) as Json;
    final mybox = (json['services'] as List).firstWhere((s) => s['id'] == 'mybox') as Json;
    for (final key in ['checkedAt', 'note', 'collected']) {
      mybox.remove(key);
    }
    mybox['plans'] = [];
    final remote = decodeOnlineCatalog(jsonEncode(json), bundled: catalog);
    final local = catalog.service('mybox')!;
    expect(local['collected'], isTrue);
    expect(remote.service('mybox')!['plans'], local['plans']);
    expect(remote.service('mybox')!['checkedAt'], local['checkedAt']);

    // A feed that already published its own collected table wins over the bundle.
    mybox['plans'] = [{'id': '30gb', 'name': 'MYBOX+ 30GB', 'prices': {'monthly': 1}}];
    mybox['collected'] = true;
    final newer = decodeOnlineCatalog(jsonEncode(json), bundled: catalog);
    expect(newer.service('mybox')!['plans'], hasLength(1));
  });

  testWidgets('finds a service by Korean alias and carries unmatched text to manual entry', (tester) async {
    expect(catalog.services, hasLength(50));
    (String, String)? selection;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(
        child: const Text('선택'),
        onPressed: () async {
          selection = await showServicePicker(context, catalog);
        },
      ),
    ))));
    await tester.tap(find.text('선택'));
    await tester.pumpAndSettle();
    final viewport = find.descendant(of: find.byType(ServicePicker), matching: find.byType(CustomScrollView));
    final initialRect = tester.getRect(viewport);
    expect(initialRect.top, greaterThan(0));
    expect(tester.testTextInput.isVisible, isFalse);
    final handle = find.byType(TossSheetHandle);
    await tester.drag(handle, Offset(0, -initialRect.top - 35));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(viewport).dy, closeTo(0, 1));
    expect(tester.getSize(viewport).height, greaterThan(initialRect.height));

    final scroll = tester.widget<CustomScrollView>(viewport).controller!;
    await tester.dragFrom(tester.getCenter(viewport), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '넷 플릭스');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Netflix'));
    await tester.pumpAndSettle();
    expect(selection, ('netflix', ''));
    await tester.tap(find.text('선택'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '우리 동네 독서회');
    await tester.pumpAndSettle();
    await tester.tap(find.text('직접 입력'));
    await tester.pumpAndSettle();
    expect(selection, ('', '우리 동네 독서회'));
  });

  test('reads current monthly and yearly prices without changing the catalog snapshot', () {
    final service = catalog.service('disney')!;
    const html = '<p>디즈니+ 스탠다드: 월 ₩13,000 / 연 ₩130,000</p>'
        '<p>디즈니+ 프리미엄: 월 ₩16,000 / 연 ₩160,000</p>'
        '<p>디즈니+ 광고형 스탠다드: 월 ₩7,000</p>'
        '<p>디즈니+ 티빙 번들은 월 18,000원</p>'
        '<p>디즈니+ 티빙 웨이브 번들은 월 21,500원</p>';
    final fresh = readOfficialPrices(service, html);
    expect(objects(fresh['plans']).first['prices'], {'monthly': 13000, 'yearly': 130000});
    expect(objects(service['plans']).first['prices'], isNot(objects(fresh['plans']).first['prices']));
    expect(() => readOfficialPrices(service, '<p>프로모션 ₩0</p>'), throwsFormatException);
  });

  test('selecting a streaming bundle includes its partners only on that plan', () {
    expect(catalog.createBundle('disney', {}, {}, planId: 'standard'), isNull);
    final bundle = catalog.createBundle('disney', {}, {}, planId: 'triple')!;
    expect(objects(bundle['benefits']).map((b) => b['name']), ['티빙', '웨이브']);
  });
}
