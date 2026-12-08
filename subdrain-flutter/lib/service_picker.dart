import 'package:flutter/material.dart';

import 'domain.dart';
import 'subscription_icon.dart';
import 'widgets/toss_ui.dart';

Future<(String, String)?> showServicePicker(BuildContext context, Catalog catalog) =>
    showTossScrollableSheet<(String, String)>(
      context: context,
      builder: (_, controller) => ServicePicker(catalog, controller: controller),
    );

class ServicePicker extends StatefulWidget {
  const ServicePicker(this.catalog, {super.key, required this.controller});
  final Catalog catalog;
  final ScrollController controller;

  @override
  State<ServicePicker> createState() => _ServicePickerState();
}

class _ServicePickerState extends State<ServicePicker> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    String normalize(String value) => value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final search = normalize(query);
    final matches = widget.catalog.services.where((service) {
      final terms = [service['name'], service['id'], service['category'], ...?service['aliases'] as List?];
      return terms.any((term) => normalize(term.toString()).contains(search));
    }).toList();

    return CustomScrollView(
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const TossSheetHandle(),
            Row(children: [
              const Expanded(child: Text('서비스 선택', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
              TossButton.text(onPressed: () => Navigator.pop(context, ('', query.trim())), child: const Text('직접 입력')),
              TossIconButton(tooltip: '닫기', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(labelText: '서비스 검색', prefixIcon: Icon(Icons.search)),
              onChanged: (value) => setState(() => query = value),
            ),
            const SizedBox(height: 8),
            if (matches.isEmpty) const Text('검색 결과가 없어요. 직접 추가할 수 있어요.'),
          ]),
        )),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          sliver: SliverList.builder(
            itemCount: matches.length,
            itemBuilder: (_, i) {
              final service = matches[i];
              return TossStaggeredItem(key: ValueKey(service['id']), index: i, child: TossListTile(
                leading: SubscriptionIcon(image: service['icon'] as String?, isCloud: service['id'] == 'icloud'),
                title: Text(service['name'] as String),
                onTap: () => Navigator.pop(context, (service['id'] as String, '')),
              ));
            },
          ),
        ),
      ],
    );
  }
}
