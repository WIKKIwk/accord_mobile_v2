import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class InlineRetryMessage extends StatelessWidget {
  const InlineRetryMessage({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel,
    this.retryIcon,
    this.padding = const EdgeInsets.all(16),
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final String message;
  final String? retryLabel;
  final IconData? retryIcon;
  final VoidCallback onRetry;
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final label = retryLabel == null
        ? const UrduAwareText('Qayta urinish')
        : Text(retryLabel!);
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [
          Text(message),
          if (retryIcon == null)
            TextButton(onPressed: onRetry, child: label)
          else
            TextButton.icon(
              onPressed: onRetry,
              icon: Icon(retryIcon),
              label: label,
            ),
        ],
      ),
    );
  }
}
