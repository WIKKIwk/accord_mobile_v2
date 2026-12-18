import 'package:material_ui/material_ui.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/widgets/feedback/top_notice.dart';
import '../../../../core/widgets/feedback/worker_corrections.dart';

class PreparationCorrection extends StatefulWidget {
  const PreparationCorrection({
    super.key,
    required this.apparatus,
    required this.workId,
    required this.occurrence,
    required this.identity,
    required this.onChanged,
    this.cancelStart = false,
    this.enabled = true,
    this.explanation =
        'Ish pauzada qayta ochiladi. Avval chiqarilgan rulonlar va hisobotlar saqlanadi.',
  });

  final String apparatus, workId, occurrence, identity, explanation;
  final bool cancelStart, enabled;
  final Future<void> Function() onChanged;

  @override
  State<PreparationCorrection> createState() => _PreparationCorrectionState();
}

class _PreparationCorrectionState extends State<PreparationCorrection> {
  bool _busy = false;
  final _scope = currentSessionReadScope();

  Future<void> _run() async {
    final request = widget;
    bool current() =>
        mounted &&
        _scope == currentSessionReadScope() &&
        widget.enabled &&
        request.apparatus == widget.apparatus &&
        request.workId == widget.workId &&
        request.occurrence == widget.occurrence &&
        request.cancelStart == widget.cancelStart;
    if (!current() || _busy) return;
    setState(() => _busy = true);
    var attempted = false;
    try {
      final preview = await MobileApi.instance.adminWorkReactivationPreview(
        apparatus: request.apparatus,
        orderId: request.workId,
        batchId: request.occurrence,
        preparationAction: request.cancelStart ? 'cancel_start' : 'reopen',
      );
      if (!mounted || !current()) return;
      final target = preview.target;
      if (!request.cancelStart) {
        attempted = await presentWorkerReactivation(
          context: context,
          target: target,
          reason: preview.denialReason,
          identity: request.identity,
          action: 'Ishni qayta ochish',
          explanation: request.explanation,
          preparation: true,
        );
      } else {
        if (target == null) {
          showTopNotice(context,
              'Ish holati o‘zgargan. Boshlashni bekor qilib bo‘lmaydi.',
              tone: TopNoticeTone.error);
          return;
        }
        if (await confirmWorkerCancelStart(context,
                    message:
                        '${request.identity}\n\nIsh navbatga qaytariladi. QR va miqdor saqlanadi.') !=
                true ||
            !current()) {
          return;
        }
        attempted = true;
        await MobileApi.instance
            .adminReactivateCompletedWork(target, preparation: true);
        if (mounted && _scope == currentSessionReadScope()) {
          showTopNotice(context,
              context.l10n.productionText('worker.cancel_start.success'),
              tone: TopNoticeTone.success);
        }
      }
    } catch (_) {
      if (mounted && _scope == currentSessionReadScope()) {
        showTopNotice(
            context,
            context.l10n.productionText(request.cancelStart
                ? 'worker.cancel_start.failed'
                : 'worker.reactivate.unconfirmed'),
            tone: TopNoticeTone.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      if (attempted && _scope == currentSessionReadScope()) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
        await request.onChanged();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final callback = _busy || !widget.enabled ? null : _run;
    return widget.cancelStart
        ? WorkerCancelStartButton(
            onPressed: callback, subtitle: 'Ishni navbatga qaytarish')
        : OutlinedButton.icon(
            key: const ValueKey('worker-reopen-preview'),
            onPressed: callback,
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Ishni qayta ochish'),
          );
  }
}
