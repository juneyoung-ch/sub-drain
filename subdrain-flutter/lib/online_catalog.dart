import 'dart:convert';
import 'dart:io';

import 'domain.dart';

const catalogUrl = String.fromEnvironment(
  'CATALOG_URL',
  defaultValue: 'https://raw.githubusercontent.com/juneyoung-ch/sub-drain/catalog-live/assets/catalog.json',
);

Future<String> fetchCatalogText(String url, {int maxBytes = 4000000}) async {
  final uri = Uri.parse(url);
  if (uri.scheme != 'https') throw const FormatException('HTTPS 주소가 필요합니다.');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
    return await (() async {
      final request = await client.getUrl(uri);
      request.headers.set('Accept-Language', 'ko-KR,ko;q=0.9');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) throw HttpException('HTTP ${response.statusCode}');
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > maxBytes) throw const FormatException('응답 크기 초과');
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes);
    })().timeout(const Duration(seconds: 7));
  } finally {
    client.close(force: true);
  }
}

Catalog decodeOnlineCatalog(String raw, {Catalog? bundled}) {
  final json = jsonDecode(raw) as Json;
  if (json['schemaVersion'] != 1) throw const FormatException('지원하지 않는 요금표');
  final catalog = Catalog.fromJson(json);
  final ids = <String>{};
  if (catalog.services.isEmpty) throw const FormatException('빈 요금표');
  for (final service in catalog.services) {
    if (!ids.add(service['id'] as String) || service['name'] is! String ||
        service['category'] is! String || service['plans'] is! List ||
        Uri.tryParse(service['source'] as String)?.scheme != 'https') {
      throw const FormatException('잘못된 서비스');
    }
    // Older cached catalogs may predate the bundled artwork for this service.
    if (service['icon'] == null && bundled != null) {
      final icon = bundled.service(service['id'] as String)?['icon'];
      if (icon is String) service['icon'] = icon;
    }
    final local = bundled?.service(service['id'] as String);
    if ((service['plans'] as List).isEmpty && service['collected'] != true &&
        local?['collected'] == true) {
      for (final key in ['plans', 'source', 'checkedAt', 'note', 'collected']) {
        if (local!.containsKey(key)) service[key] = local[key];
      }
    }
    for (final plan in objects(service['plans'])) {
      if (plan['name'] is! String || plan['id'] is! String || plan['prices'] is! Map) {
        throw const FormatException('잘못된 요금제');
      }
    }
  }
  return catalog;
}

Json readOfficialPrices(Json service, String html) {
  final text = html
      .replaceAll(RegExp(r'<(script|style)\b[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'&nbsp;|&#160;|&#xA0;', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  final rules = service['livePrices'] as Map;
  final plans = <Json>[];
  for (final plan in objects(service['plans'])) {
    final cycles = rules[plan['id']] as Map;
    final prices = <String, int>{};
    for (final entry in cycles.entries) {
      final match = RegExp(entry.value as String).firstMatch(text);
      final price = int.tryParse(match?.group(1)?.replaceAll(',', '') ?? '');
      if (price == null || price <= 0) throw const FormatException('공식 가격을 확인할 수 없습니다.');
      prices[entry.key as String] = price;
    }
    plans.add({...plan, 'prices': prices});
  }
  return {...service, 'plans': plans, 'checkedAt': dateKey(DateTime.now())};
}
