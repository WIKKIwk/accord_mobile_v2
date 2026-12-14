import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/display/app_detail_field.dart';

class AccessCodeField extends StatelessWidget {
  const AccessCodeField({
    super.key,
    required this.code,
    required this.regenerating,
    required this.retryAfterSec,
    required this.onCopyCode,
    required this.onRegenerateCode,
    this.regenerateKey,
    this.regenerateTooltip,
    this.additionalControls = const [],
  });

  final String code;
  final bool regenerating;
  final int retryAfterSec;
  final VoidCallback onCopyCode;
  final VoidCallback? onRegenerateCode;
  final Key? regenerateKey;
  final String? regenerateTooltip;
  final List<Widget> additionalControls;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminText('profile.access_code'),
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        AppDetailField(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  code.trim().isEmpty
                      ? l10n.adminText('profile.code_not_shown')
                      : code,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (code.trim().isNotEmpty)
                IconButton(
                  onPressed: onCopyCode,
                  icon: const Icon(Icons.content_copy_outlined),
                ),
              IconButton(
                key: regenerateKey,
                tooltip: regenerateTooltip,
                onPressed: regenerating ? null : onRegenerateCode,
                icon: regenerating
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        if (code.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l10n.adminText('profile.code_copy_hint'),
              style: theme.textTheme.bodySmall),
        ],
        ...additionalControls,
        if (retryAfterSec > 0) ...[
          const SizedBox(height: 12),
          Text(
            l10n.adminText('profile.code_wait',
                values: {'seconds': retryAfterSec}),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
