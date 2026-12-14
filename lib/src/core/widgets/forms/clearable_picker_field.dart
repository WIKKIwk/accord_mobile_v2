import 'package:material_ui/material_ui.dart';

class ClearablePickerField extends StatelessWidget {
  const ClearablePickerField({
    super.key,
    required this.label,
    required this.text,
    required this.style,
    required this.onPick,
    required this.onClear,
    required this.clearTooltip,
    this.enabled = true,
    this.loading = false,
  });

  final String label;
  final String text;
  final ButtonStyle style;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final String clearTooltip;
  final bool enabled;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonal(
                style: style,
                onPressed: enabled ? onPick : null,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(text,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    if (loading)
                      const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                  ],
                ),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: clearTooltip,
                onPressed: enabled ? onClear : null,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
