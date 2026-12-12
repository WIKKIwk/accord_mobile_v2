import 'package:flutter/material.dart';

import '../../localization/urdu_aware_text.dart';

class InlineRetryMessage extends StatelessWidget {
  const InlineRetryMessage({
    super.key,
    required this.message,
    required this.onRetry,
    this.padding = const EdgeInsets.all(16),
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final String message;
  final VoidCallback onRetry;
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [
          Text(message),
          TextButton(
            onPressed: onRetry,
            child: const UrduAwareText('Qayta urinish'),
          ),
        ],
      ),
    );
  }
}
