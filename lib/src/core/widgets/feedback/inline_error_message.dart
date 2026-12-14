import 'package:material_ui/material_ui.dart';

class InlineErrorMessage extends StatelessWidget {
  const InlineErrorMessage({
    super.key,
    required this.message,
    this.emphasized = false,
  });

  final String message;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textStyle =
        emphasized ? theme.textTheme.bodyMedium : theme.textTheme.bodySmall;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: emphasized
            ? scheme.errorContainer
            : scheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: emphasized
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
            : const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: emphasized ? 20 : 18,
              color: emphasized ? scheme.onErrorContainer : scheme.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: textStyle?.copyWith(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                  height: emphasized ? null : 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
