import 'dart:convert';

import 'package:flutter/material.dart';

class SubscriptionIcon extends StatelessWidget {
  const SubscriptionIcon({super.key, this.image, this.isCloud = false});

  final String? image;
  final bool isCloud;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: isCloud ? Colors.white : const Color(0xfff2f4f6),
      child: Icon(
        isCloud ? Icons.cloud : Icons.subscriptions_outlined,
        color: isCloud ? Colors.lightBlue : const Color(0xff3182f6),
      ),
    );
    Widget content = fallback;
    if (image != null) {
      try {
        content = Image.memory(
          base64Decode(image!),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => fallback,
        );
      } on FormatException {
        content = fallback;
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(dimension: 40, child: content),
    );
  }
}
