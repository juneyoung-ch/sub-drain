import 'package:flutter/material.dart';

import 'widgets/toss_ui.dart';

import 'domain.dart';
import 'subscription_icon.dart';

class ServicePicker extends StatefulWidget {
  const ServicePicker(this.catalog, {super.key});
  final Catalog catalog;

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: SizedBox(
        height: (MediaQuery.sizeOf(context).height * .65).clamp(180.0, 500.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('서비스 선택', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(
            autofocus: true,
            decoration: const InputDecoration(labelText: '서비스 검색', prefixIcon: Icon(Icons.search)),
            onChanged: (value) => setState(() => query = value),
          ),
          Expanded(child: ListView.builder(
            itemCount: matches.length,
            itemBuilder: (_, i) {
              final service = matches[i];
              return TossStaggeredItem(key: ValueKey(service['id']), index: i, child: TossListTile(
                leading: SubscriptionIcon(image: service['icon'] as String?, isCloud: service['id'] == 'icloud'),
                title: Text(service['name'] as String),
                onTap: () => Navigator.pop(context, (service['id'] as String, '')),
              ));
            },
          )),
          if (matches.isEmpty) const Text('검색 결과가 없어요. 직접 추가할 수 있어요.'),
          TossButton.text(onPressed: () => Navigator.pop(context, ('', query.trim())), child: const Text('직접 입력')),
          TossButton.text(onPressed: () => Navigator.pop(context), child: const Text('닫기')),
        ]),
      ),
    );
  }
}
