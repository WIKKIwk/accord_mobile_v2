part of '../production_orders_screen.dart';

/// Closed jobs can leave the task window while the physical rolls are still due.
class _MaterialReturns extends StatefulWidget {
  const _MaterialReturns({super.key, required this.apparatus});
  final List<AdminApparatus> apparatus;
  @override
  State<_MaterialReturns> createState() => _MaterialReturnsState();
}

class _MaterialReturnsState extends State<_MaterialReturns> {
  final _scope = currentSessionReadScope();
  List<PendingMaterialReturn> _rows = const [];
  bool _failed = false;
  bool _busy = false;
  bool _reading = false;
  bool _readAgain = false;
  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  Future<void> refresh() async {
    if (!_current) return;
    if (_reading) {
      _readAgain = true;
      return;
    }
    _reading = true;
    try {
      final next = await MobileApi.instance.pendingMaterialReturns();
      if (!_current || _readAgain) return;
      setState(() {
        _failed = false;
        _rows = next;
      });
    } catch (_) {
      if (_current && !_readAgain) {
        setState(() {
          _failed = true;
          _rows = const [];
        });
      }
    } finally {
      _reading = false;
      if (_readAgain && _current) {
        _readAgain = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> _accept(PendingMaterialReturn row) async {
    if (_busy || !_current) return;
    setState(() => _busy = true);
    final l = context.l10n;
    try {
      final agreed = await showM3ConfirmDialog(
        context: context,
        title: l.productionText('worker.returns.receive'),
        message:
            '${row.itemName} · ${formatRawQuantity(row.quantity)} ${row.uom}\n${row.barcode}\n\n${l.productionText('worker.returns.receivedQuestion')}',
        cancelLabel: l.productionText('worker.action.cancel'),
        confirmLabel: l.productionText('worker.returns.receive'),
        verticalActions: true,
      );
      if (agreed != true || !_current) return;
      await MobileApi.instance.acceptMaterialReturn(row);
      if (mounted && _current) {
        showTopNotice(context, l.productionText('worker.returns.accepted'),
            tone: TopNoticeTone.success);
      }
    } catch (_) {
      if (mounted && _current) {
        showTopNotice(context, l.productionText('worker.returns.failed'),
            tone: TopNoticeTone.error);
      }
    } finally {
      if (_current) {
        await refresh();
        if (_current) setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (_failed) {
      return TextButton.icon(
          icon: const Icon(Icons.refresh),
          onPressed: refresh,
          label: Text(l.productionText('worker.returns.retry')));
    }
    if (_rows.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .38),
        child: ListView.builder(
            shrinkWrap: true,
            primary: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: _rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Row(children: [
                  Expanded(
                      child: Text(
                          '${l.productionText('worker.returns.pending')} (${_rows.length})',
                          style: Theme.of(context).textTheme.titleMedium)),
                  IconButton(
                      onPressed: _busy ? null : refresh,
                      icon: const Icon(Icons.refresh),
                      tooltip: MaterialLocalizations.of(context)
                          .refreshIndicatorSemanticLabel),
                ]);
              }
              final row = _rows[i - 1];
              return Card(
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                                '${row.itemName} · ${formatRawQuantity(row.quantity)} ${row.uom}',
                                style: Theme.of(context).textTheme.titleSmall),
                            Text('${row.barcode} · ${row.worker}'),
                            Text(
                                '${row.orderId} · ${canonicalApparatusDisplayLabel(row.apparatus, widget.apparatus)}',
                                style: Theme.of(context).textTheme.bodySmall),
                            if (row.comment.isNotEmpty) Text(row.comment),
                            FilledButton.tonal(
                                onPressed: _busy ? null : () => _accept(row),
                                child: Text(l
                                    .productionText('worker.returns.receive'))),
                          ])));
            }));
  }
}
