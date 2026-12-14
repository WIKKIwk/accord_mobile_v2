import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/display/app_status_chip.dart';
import '../../models/wip_batch_status.dart';

String wipStatusLabel(AppLocalizations l10n, WipBatchStatus? status) {
  return switch (status) {
    WipBatchStatus.waiting => l10n.adminText('wip.status.waiting'),
    WipBatchStatus.inUse => l10n.adminText('wip.status.in_use'),
    WipBatchStatus.processed => l10n.adminText('wip.status.processed'),
    null => l10n.adminText('wip.unspecified'),
  };
}

class WipStatusChip extends StatelessWidget {
  const WipStatusChip(
      {super.key, required this.status, this.label, this.compact = false});

  final WipBatchStatus? status;
  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (status) {
      WipBatchStatus.waiting => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer
        ),
      WipBatchStatus.inUse => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer
        ),
      WipBatchStatus.processed => (
          scheme.secondaryContainer,
          scheme.onSecondaryContainer
        ),
      null => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return AppStatusChip(
      label: label ?? wipStatusLabel(context.l10n, status),
      background: background,
      foreground: foreground,
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: 5),
      maxLines: compact ? 1 : null,
      textStyle: theme.textTheme.labelSmall?.copyWith(
        fontWeight: compact ? FontWeight.w800 : FontWeight.w700,
      ),
    );
  }
}
