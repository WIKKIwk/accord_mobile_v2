import 'package:material_ui/material_ui.dart';

import '../../models/app_models.dart';

class DispatchStatusBadge extends StatelessWidget {
  const DispatchStatusBadge({
    super.key,
    required this.status,
    this.size = 36,
  });

  final DispatchStatus status;
  final double size;

  IconData get icon => switch (status) {
        DispatchStatus.draft => Icons.schedule_rounded,
        DispatchStatus.pending => Icons.schedule_outlined,
        DispatchStatus.accepted => Icons.done_all_rounded,
        DispatchStatus.partial => Icons.check_rounded,
        DispatchStatus.rejected => Icons.close_rounded,
        DispatchStatus.cancelled => Icons.remove_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size / 2, color: scheme.onSurface),
    );
  }
}
