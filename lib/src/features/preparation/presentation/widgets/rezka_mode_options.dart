import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/lists/preference_option.dart';

String rezkaModeLabel(String mode) => switch (mode) {
      'auto' => 'Ishchi tanlaydi',
      'halves' => 'Ikkiga bo‘lish',
      'direct' => 'Birdan kadrlarga bo‘lish',
      'small' => 'Kichik Rezka',
      _ => throw const FormatException('Rezka usuli aniqlanmadi'),
    };

class RezkaModeOptions extends StatelessWidget {
  const RezkaModeOptions({
    super.key,
    required this.modes,
    required this.selected,
    required this.onSelected,
    this.outputCounts,
  });

  final List<String> modes;
  final String? selected;
  final ValueChanged<String> onSelected;
  final Map<String, int>? outputCounts;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, mode) in modes.indexed) ...[
          if (i > 0) const SizedBox(height: 2),
          PreferenceOption(
            index: i,
            itemCount: modes.length,
            title: rezkaModeLabel(mode),
            subtitle: outputCounts == null
                ? switch (mode) {
                    'halves' => 'Katta Rezka · Kichik Rezka eniga moslab',
                    'direct' => 'Katta Rezka · har bir kadrga alohida rulon',
                    'small' => 'Har bir kadrga alohida rulon',
                    _ => 'Ish boshlashdan oldin mos usulni tanlaydi',
                  }
                : '${outputCounts![mode]} ta rulon',
            active: selected == mode,
            onTap: () => onSelected(mode),
          ),
        ],
      ],
    );
  }
}
