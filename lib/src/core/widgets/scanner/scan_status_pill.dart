import 'package:material_ui/material_ui.dart';

class ScanStatusPill extends StatelessWidget {
  const ScanStatusPill({
    super.key,
    required this.text,
    required this.isBusy,
  })  : isError = false,
        _feedback = false;

  const ScanStatusPill.feedback({
    super.key,
    required this.text,
    required this.isBusy,
    required this.isError,
  }) : _feedback = true;

  final String text;
  final bool isBusy;
  final bool isError;
  final bool _feedback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background =
        isError ? scheme.errorContainer : Colors.white.withValues(alpha: 0.14);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isBusy)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: _feedback ? null : scheme.onPrimaryContainer,
              ),
            )
          else if (_feedback)
            Icon(
              isError ? Icons.error_outline_rounded : Icons.qr_code_rounded,
              color: isError ? null : Colors.white,
            )
          else
            Icon(
              Icons.qr_code_scanner_rounded,
              size: 18,
              color: scheme.onPrimaryContainer,
            ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                color: isError ? null : Colors.white,
                fontWeight: _feedback ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (_feedback) {
      return Card.filled(color: background, child: content);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Card.filled(
        key: ValueKey<String>(text),
        margin: EdgeInsets.zero,
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: content,
      ),
    );
  }
}
