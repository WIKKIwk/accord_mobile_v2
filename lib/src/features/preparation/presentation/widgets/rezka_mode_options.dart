import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/widgets/feedback/worker_action_sheet.dart';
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

Future<bool> chooseRezkaPlan(
  BuildContext context, {
  required bool Function() current,
  List<String> receipts = const [],
  String? pausedStockId,
}) async {
  final plan = await MobileApi.instance
      .preparationRezkaPlan(receipts, pausedStockId: pausedStockId);
  if (!context.mounted || !current()) return false;
  final mode = await showWorkerActionSheet<String>(
    context: context,
    builder: (sheet) => WorkerActionSheetBody(children: [
      Text(
          plan.paused
              ? 'Qoldiq rulon · kesish usuli'
              : 'Rezka usuli · ${receipts.length} ta rulon',
          style: Theme.of(sheet).textTheme.titleLarge),
      const SizedBox(height: 16),
      RezkaModeOptions(
        modes: ['auto', ...plan.options],
        selected: plan.mode,
        onSelected: (mode) => Navigator.of(sheet).pop(mode),
      ),
    ]),
  );
  if (mode == null || !context.mounted || !current()) return false;
  String? apparatusId;
  final machines = plan.machines.where((m) => m.modes.contains(mode));
  if (!plan.paused && machines.isNotEmpty) {
    final selected = await showWorkerActionSheet<String>(
      context: context,
      builder: (sheet) => WorkerActionSheetBody(children: [
        Text('Apparatni tanlash', style: Theme.of(sheet).textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final item in [
          (id: '', name: 'Umumiy navbat'),
          for (final machine in machines) (id: machine.id, name: machine.name),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.name),
            trailing: item.id == (plan.apparatusId ?? '') && mode == plan.mode
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () => Navigator.of(sheet).pop(item.id),
          ),
      ]),
    );
    if (selected == null || !context.mounted || !current()) return false;
    if (selected.isNotEmpty) apparatusId = selected;
  }
  await MobileApi.instance.savePreparationRezkaPlan(
    plan.revisions,
    mode,
    apparatusId: apparatusId,
    pausedStockId: pausedStockId,
  );
  return true;
}
