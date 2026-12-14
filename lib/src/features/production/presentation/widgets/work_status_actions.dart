import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/feedback/worker_action_sheet.dart';

/// An absent callback hides that action. The sheet decides eligibility.
class WorkStatusActions extends StatelessWidget {
  const WorkStatusActions({
    super.key,
    required this.onTemporaryPause,
    required this.onRePause,
    required this.onReclose,
  });

  final VoidCallback? onTemporaryPause;
  final VoidCallback? onRePause;
  final VoidCallback? onReclose;

  @override
  Widget build(BuildContext context) {
    Widget action({
      required String key,
      required String label,
      required IconData icon,
      required VoidCallback? onPressed,
    }) {
      if (onPressed == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: WorkerSheetActionButton(
          key: ValueKey(key),
          onPressed: onPressed,
          icon: icon,
          label: context.l10n.productionText(label),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        action(
          key: 'worker-temporary-pause',
          label: 'worker.temporary_pause.action',
          icon: Icons.pause_circle_outline,
          onPressed: onTemporaryPause,
        ),
        action(
          key: 'worker-re-pause',
          label: 'worker.re_pause.action',
          icon: Icons.pause_circle_outline,
          onPressed: onRePause,
        ),
        action(
          key: 'worker-reclose',
          label: 'worker.reclose.action',
          icon: Icons.check_circle_outline,
          onPressed: onReclose,
        ),
      ],
    );
  }
}
