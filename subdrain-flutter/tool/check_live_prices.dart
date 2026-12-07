import 'dart:io';

import 'package:subdrain_flutter/online_catalog.dart';

Future<void> main() async {
  final catalog = decodeOnlineCatalog(await File('assets/catalog.json').readAsString());
  for (final service in catalog.services.where((s) => s['livePrices'] != null)) {
    try {
      final html = await fetchCatalogText(service['source'] as String);
      final updated = readOfficialPrices(service, html);
      stdout.writeln('${service['id']}: ${updated['plans'].map((p) => "${p['id']} ${p['prices']}").join(', ')}');
    } catch (error) {
      stderr.writeln("${service['id']}: $error");
      exitCode = 1;
    }
  }
}
