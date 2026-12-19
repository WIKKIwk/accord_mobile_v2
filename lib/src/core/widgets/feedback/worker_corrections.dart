import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../api/mobile_api.dart';
import '../../localization/app_localizations.dart';
import '../../session/session_read_scope.dart';
import 'm3_confirm_dialog.dart';
import 'top_notice.dart';

Future<bool?> confirmWorkerCancelStart(BuildContext context,
        {String? message}) =>
    showM3ConfirmDialog(
        context: context,
        title: context.l10n.productionText('worker.cancel_start.title'),
        message: message ??
            context.l10n.productionText('worker.cancel_start.message'),
        cancelLabel: context.l10n.productionText('worker.cancel_start.back'),
        confirmLabel:
            context.l10n.productionText('worker.cancel_start.confirm'),
        verticalActions: true,
        confirmButtonKey: const ValueKey('worker-cancel-start-confirm'),
        cancelButtonKey: const ValueKey('worker-cancel-start-back'));

class WorkerCancelStartButton extends StatelessWidget {
  const WorkerCancelStartButton({super.key, required this.onPressed, this.subtitle});
  final VoidCallback? onPressed;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
          key: const ValueKey('worker-cancel-start'),
          onPressed: onPressed,
          icon: const Icon(Icons.undo_rounded),
          label:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.productionText('worker.cancel_start.action')),
            Text(
                subtitle ??
                    context.l10n.productionText('worker.cancel_start.subtitle'),
                style: Theme.of(context).textTheme.bodySmall),
          ])));
}

enum _WorkerReactivationChoice { reactivate, details }

/// A failed or stale preview must never enable the write. Details remain
/// accessible even when the server denies reactivation.
Future<bool> previewWorkerReactivation({
  required BuildContext context,
  required String apparatus,
  required String orderId,
  required String batchId,
  required String action,
  required String explanation,
  required String Function(AdminWorkReactivationTarget?) identityFor,
  bool Function(AdminWorkReactivationTarget)? matchesTarget,
  bool Function()? isCurrent,
  bool preparation = false,
  Future<void> Function()? showDetails,
  bool showDenialDetails = true,
}) async {
  final scope = currentSessionReadScope();
  AdminWorkReactivationPreview? preview;
  try {
    preview = await MobileApi.instance.adminWorkReactivationPreview(
      apparatus: apparatus,
      orderId: orderId,
      batchId: batchId,
      preparationAction: preparation ? 'reopen' : null,
    );
  } catch (_) {
    // Missing or malformed previews use the disabled action below.
  }
  if (!context.mounted || scope != currentSessionReadScope() ||
      isCurrent?.call() == false) {
    return false;
  }
  final candidate = preview?.target;
  final stale = candidate != null && matchesTarget?.call(candidate) == false;
  final target = stale ? null : candidate;
  return presentWorkerReactivation(
    context: context,
    target: target,
    reason: stale ? 'stale_target' : preview?.denialReason ?? 'unavailable',
    identity: identityFor(target),
    action: action,
    explanation: explanation,
    preparation: preparation,
    showDetails: showDetails,
    showDenialDetails: showDenialDetails,
    isCurrent: isCurrent,
  );
}

Future<bool> presentWorkerReactivation({
  required BuildContext context,
  required AdminWorkReactivationTarget? target,
  required String reason,
  required String identity,
  required String action,
  required String explanation,
  bool preparation = false,
  Future<void> Function()? showDetails,
  bool showDenialDetails = true,
  bool Function()? isCurrent,
}) async {
  final scope = currentSessionReadScope();
  final l10n = context.l10n;
  final choice = await showModalBottomSheet<_WorkerReactivationChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(identity, style: Theme.of(sheetContext).textTheme.titleMedium),
            const SizedBox(height: 16),
            if (target == null) ...[
              Text(_workerReactivationDenial(l10n, reason)),
              const SizedBox(height: 16),
            ],
            FilledButton.icon(
              key: const ValueKey('worker-reactivate-completed-work'),
              onPressed: target == null
                  ? null
                  : () => Navigator.of(sheetContext)
                      .pop(_WorkerReactivationChoice.reactivate),
              icon: const Icon(Icons.restart_alt_rounded),
              label: Text(action),
            ),
            if (showDenialDetails &&
                target == null &&
                (reason == 'final_stage_closed' || reason == 'order_closed'))
              TextButton.icon(
                key: const ValueKey('worker-reactivate-denial-details'),
                onPressed: () {
                  if (scope != currentSessionReadScope()) return;
                  unawaited(showDialog<void>(
                    context: sheetContext,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(action),
                      content: Text(_workerReactivationDenial(l10n, reason)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child:
                              Text(l10n.productionText('worker.action.close')),
                        ),
                      ],
                    ),
                  ));
                },
                icon: const Icon(Icons.info_outline),
                label: Text(
                    l10n.productionText('worker.reactivate.reason_details')),
              ),
            if (showDetails != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(sheetContext)
                    .pop(_WorkerReactivationChoice.details),
                icon: const Icon(Icons.info_outline),
                label: Text(l10n.productionText(preparation
                    ? 'worker.reactivate.roll_details'
                    : 'worker.reactivate.details')),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || scope != currentSessionReadScope() ||
      isCurrent?.call() == false) {
    return false;
  }
  if (choice == _WorkerReactivationChoice.details) {
    await showDetails?.call();
    return false;
  }
  if (choice != _WorkerReactivationChoice.reactivate || target == null) {
    return false;
  }
  final confirmed = await showM3ConfirmDialog(
    context: context,
    title: action,
    message: '$identity\n\n$explanation',
    cancelLabel: l10n.productionText('worker.action.cancel'),
    confirmLabel: l10n.productionText('worker.reactivate.confirm'),
    confirmButtonKey: const ValueKey('worker-reactivate-confirm'),
    verticalActions: true,
  );
  if (confirmed != true ||
      !context.mounted ||
      scope != currentSessionReadScope() ||
      isCurrent?.call() == false) {
    return false;
  }
  var succeeded = false;
  String failureReason = '';
  try {
    await MobileApi.instance
        .adminReactivateCompletedWork(target, preparation: preparation);
    succeeded = true;
  } catch (error) {
    if (error is MobileApiException) {
      failureReason = error.code.replaceFirst(RegExp(r'^reactivation_'), '');
    }
  }
  if (!context.mounted || scope != currentSessionReadScope()) return true;
  showTopNotice(
    context,
    succeeded
        ? l10n.productionText('worker.reactivate.success')
        : '${_workerReactivationDenial(l10n, failureReason)}\n'
            '${l10n.productionText('worker.reactivate.unconfirmed')}',
    tone: succeeded ? TopNoticeTone.success : TopNoticeTone.error,
  );
  return true;
}

String _workerReactivationDenial(AppLocalizations l10n, String reason) {
  const reasons = {
    'apparatus_busy',
    'source_not_free',
    'final_stage_closed',
    'stale_target',
    'resource_unavailable',
    'order_closed',
    'unsupported_history',
  };
  return l10n.productionText(
      'worker.reactivate.reason.${reasons.contains(reason) ? reason : 'unavailable'}');
}
