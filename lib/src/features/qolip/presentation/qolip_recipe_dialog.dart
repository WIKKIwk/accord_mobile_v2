import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'qolip_color_picker.dart';

class QolipRecipeDialog extends StatefulWidget {
  const QolipRecipeDialog(
      {super.key,
      required this.set,
      required this.product,
      this.setName,
      this.changed = false});
  final QolipSharedSet set;
  final QolipProduct product;
  final String? setName;
  final bool changed;

  @override
  State<QolipRecipeDialog> createState() => _QolipRecipeDialogState();
}

class _QolipRecipeDialogState extends State<QolipRecipeDialog> {
  late final Map<String, String> colors;
  late final Set<String> selected;
  @override
  void initState() {
    super.initState();
    final existing = widget.set.recipeFor(widget.product.code);
    colors = {
      for (final member in widget.set.members)
        member.qolipCode: existing[member.qolipCode] ?? member.qolipColor
    };
    selected = (existing.isEmpty ? colors : existing).keys.toSet();
  }

  Future<void> _choose(String code) async {
    final value = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text(code),
              content: SingleChildScrollView(
                  child: QolipColorPicker(
                selectedColor: colors[code],
                pantonNumbers:
                    List.generate(qolipPantonMaxNumber, (i) => i + 1),
                onChanged: (value) => Navigator.pop(dialog, value),
              )),
            ));
    if (mounted && value != null && value.isNotEmpty) {
      setState(() => colors[code] = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final set = widget.set;
    return AlertDialog(
      title: Text(l.qolipManagementText('recipe')),
      content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.product.name,
                  style: Theme.of(context).textTheme.titleMedium),
              Text([widget.setName ?? '', set.id]
                  .where((v) => v.isNotEmpty)
                  .join(' · ')),
              if (widget.changed)
                Text(l.qolipSharedSetText('changed'),
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
              Text(l.qolipManagementText('recipe_hint')),
              for (final member in set.members)
                CheckboxListTile(
                  key: ValueKey('recipe-${member.qolipCode}'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: selected.contains(member.qolipCode),
                  title: Text(member.qolipCode),
                  subtitle: Text(
                      '${member.qolipSize} · ${l.qolipColorName(colors[member.qolipCode]!)}'),
                  secondary: IconButton(
                    tooltip: l.qolipManagementText('color_required'),
                    icon: Icon(Icons.palette_rounded,
                        color: qolipColorValue(colors[member.qolipCode]!)),
                    onPressed: selected.contains(member.qolipCode)
                        ? () => _choose(member.qolipCode)
                        : null,
                  ),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      selected.add(member.qolipCode);
                    } else {
                      selected.remove(member.qolipCode);
                    }
                  }),
                ),
            ],
          ))),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(
          key: const ValueKey('save-recipe'),
          onPressed: selected.isEmpty
              ? null
              : () => Navigator.pop(
                  context, {for (final code in selected) code: colors[code]!}),
          child: Text(
              '${MaterialLocalizations.of(context).saveButtonLabel} (${selected.length}/${colors.length})'),
        ),
      ],
    );
  }
}
