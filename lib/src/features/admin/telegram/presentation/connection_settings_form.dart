import 'package:material_ui/material_ui.dart';

/// Presentation only. The owning sheet validates its own identifier and secret.
class ConnectionSettingsForm extends StatelessWidget {
  const ConnectionSettingsForm({
    super.key,
    required this.title,
    required this.subtitle,
    required this.identifierController,
    required this.identifierDecoration,
    required this.secretController,
    required this.secretDecoration,
    required this.saveLabel,
    required this.onSubmit,
    this.identifierKeyboard,
    this.secretSuggestions = true,
    this.helpText,
    this.errorText,
  });

  final String title;
  final String subtitle;
  final TextEditingController identifierController;
  final InputDecoration identifierDecoration;
  final TextInputType? identifierKeyboard;
  final TextEditingController secretController;
  final InputDecoration secretDecoration;
  final bool secretSuggestions;
  final String? helpText;
  final String? errorText;
  final String saveLabel;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final feedback = errorText ?? helpText;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: identifierController,
              keyboardType: identifierKeyboard,
              textInputAction: TextInputAction.next,
              decoration: identifierDecoration,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: secretController,
              obscureText: true,
              autocorrect: secretSuggestions,
              enableSuggestions: secretSuggestions,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              decoration: secretDecoration,
            ),
            if (feedback != null) ...[
              const SizedBox(height: 8),
              Text(
                feedback,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: errorText == null
                      ? scheme.onSurfaceVariant
                      : scheme.error,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onSubmit,
              icon: const Icon(Icons.save_rounded),
              label: Text(saveLabel),
            ),
          ],
        ),
      ),
    );
  }
}
