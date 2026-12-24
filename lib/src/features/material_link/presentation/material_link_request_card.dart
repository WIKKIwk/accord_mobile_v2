import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/production/production_data_revision.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../shared/models/app_models.dart';
import '../models/material_link_request.dart';
import '../../../core/localization/urdu_aware_text.dart';

class MaterialLinkRequestCard extends StatefulWidget {
  const MaterialLinkRequestCard({super.key, required this.request});
  final MaterialLinkRequest request;
  @override
  State<MaterialLinkRequestCard> createState() =>
      _MaterialLinkRequestCardState();
}

class _MaterialLinkRequestCardState extends State<MaterialLinkRequestCard> {
  late MaterialLinkRequest _request = widget.request;
  bool _busy = false;
  Future<bool>? _refreshing;
  bool _refreshQueued = false;
  String _error = '';

  bool get _canDecide {
    final profile = AppSession.instance.workspaceProfile;
    return profile != null &&
        profile.hasCapability('raw_material.assign') &&
        (profile.isAdminOrBrigader ||
            (profile.role == UserRole.materialTaminotchi &&
                profile.ref == _request.moverRef));
  }

  @override
  void initState() {
    super.initState();
    ProductionDataRevision.revision.addListener(_productionChanged);
  }

  @override
  void didUpdateWidget(covariant MaterialLinkRequestCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request.id != _request.id ||
        widget.request.revision > _request.revision) {
      _request = widget.request;
    }
  }

  @override
  void dispose() {
    ProductionDataRevision.revision.removeListener(_productionChanged);
    super.dispose();
  }

  void _productionChanged() {
    if (!ProductionDataRevision.isCurrentScope || !_request.pending) return;
    _refreshQueued = true;
    _drainRefresh();
  }

  void _drainRefresh() {
    if (mounted && _refreshQueued && !_busy && _request.pending) {
      unawaited(_refresh());
    }
  }

  Future<bool> _refresh() {
    if (_refreshing case final pending?) return pending;
    _refreshQueued = false;
    late final Future<bool> future;
    future = _readRequest().whenComplete(() {
      if (identical(_refreshing, future)) {
        _refreshing = null;
        _drainRefresh();
      }
    });
    return _refreshing = future;
  }

  Future<bool> _readRequest() async {
    final scope = currentSessionReadScope();
    final requestId = _request.id;
    try {
      final request = await MobileApi.instance.materialLinkRequest(requestId);
      if (!mounted ||
          currentSessionReadScope() != scope ||
          _request.id != requestId) {
        return false;
      }
      if (request.revision >= _request.revision) {
        setState(() {
          _request = request;
          _error = '';
        });
      }
      return true;
    } catch (error) {
      if (mounted &&
          currentSessionReadScope() == scope &&
          _request.id == requestId) {
        setState(() => _error = _errorText(error));
      }
      return false;
    }
  }

  Future<void> _decide(bool approve) async {
    if (_busy || !_canDecide || !_request.pending) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (!await _refresh() || !mounted || !_request.pending) return;
      List<String> selected = const [];
      if (approve) {
        final picked = await showModalBottomSheet<List<String>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => MaterialLinkRollPicker(rolls: _request.rolls),
        );
        if (picked == null || picked.isEmpty || !mounted) return;
        selected = picked;
      }
      final request = await MobileApi.instance.decideMaterialLinkRequest(
        requestId: _request.id,
        action: approve ? 'approve' : 'reject',
        barcodes: selected,
      );
      if (!mounted) return;
      if (request.revision >= _request.revision) {
        setState(() => _request = request);
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
      // A timeout may have happened after commit. Recover from the shared server state.
      await _refresh();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _drainRefresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final decidedAt = _request.decidedAt > 0
        ? DateTime.fromMillisecondsSinceEpoch(_request.decidedAt * 1000)
            .toLocal()
        : null;
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        UrduAwareText('Homashyo ulash so‘rovi',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        UrduAwareText(
            'Order: ${_request.orderNumber.isEmpty ? _request.orderId : _request.orderNumber}'),
        UrduAwareText('Apparat: ${_request.apparatusName}'),
        UrduAwareText('Worker: ${_request.requesterName}'),
        UrduAwareText('Ko‘chirgan: ${_request.moverName}'),
        const SizedBox(height: 8),
        Text(_request.statusLabel, key: const ValueKey('material-link-status')),
        const SizedBox(height: 8),
        UrduAwareText('So‘ralgan rulonlar (${_request.rolls.length} ta):'),
        for (final roll in _request.rolls)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: UrduAwareText(
              '${roll.barcode} • ${roll.itemName}\n'
              '${roll.qty} ${roll.uom} • ${roll.locationName}',
              key: ValueKey('material-link-requested-${roll.barcode}'),
            ),
          ),
        if (_request.pending)
          const UrduAwareText('Ulashga ruxsat beradigan rulonlarni tanlang'),
        if (_request.selectedBarcodes.isNotEmpty)
          UrduAwareText(
              'Ulangan rulonlar: ${_request.selectedBarcodes.join(', ')}'),
        if (_request.reason.isNotEmpty) Text(_request.reason),
        if (_request.decidedBy.isNotEmpty)
          UrduAwareText('Qaror: ${_request.decidedBy}'),
        if (decidedAt != null)
          UrduAwareText('${decidedAt.day}.${decidedAt.month}.${decidedAt.year} '
              '${decidedAt.hour.toString().padLeft(2, '0')}:${decidedAt.minute.toString().padLeft(2, '0')}'),
        if (_error.isNotEmpty) ...[
          Text(_error,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(
              onPressed: _busy ? null : _refresh,
              child: const UrduAwareText('Holatni yangilash')),
        ],
        if (_request.pending && _canDecide) ...[
          const SizedBox(height: 12),
          FilledButton(
              onPressed: _busy ? null : () => _decide(true),
              child: const UrduAwareText('Ha, ulash')),
          OutlinedButton(
              onPressed: _busy ? null : () => _decide(false),
              child: const UrduAwareText('Yo‘q')),
        ],
      ]),
    ));
  }
}

String _errorText(Object error) => error is MobileApiException
    ? error.message
    : 'Aloqa uzildi. So‘rov holatini yangilang';

/// Always opens empty. Only explicitly checked barcodes are submitted.
class MaterialLinkRollPicker extends StatefulWidget {
  const MaterialLinkRollPicker({
    super.key,
    required this.rolls,
    this.title = 'Ulanadigan rulonlarni tanlang',
    this.submitLabel = 'Tanlanganlarni ulash',
  });
  final List<MaterialLinkRoll> rolls;
  final String title;
  final String submitLabel;
  @override
  State<MaterialLinkRollPicker> createState() => _MaterialLinkRollPickerState();
}

class _MaterialLinkRollPickerState extends State<MaterialLinkRollPicker> {
  final Set<String> _selected = {};
  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(widget.title,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Expanded(
                  child: ListView.builder(
                itemCount: widget.rolls.length,
                itemBuilder: (context, index) {
                  final roll = widget.rolls[index];
                  return CheckboxListTile(
                    key: ValueKey('material-link-roll-${roll.barcode}'),
                    value: _selected.contains(roll.barcode),
                    title: UrduAwareText('${roll.barcode} • ${roll.itemName}'),
                    subtitle: UrduAwareText(
                        '${roll.qty} ${roll.uom} • ${roll.locationName}'),
                    onChanged: (checked) => setState(() {
                      if (checked == true) {
                        _selected.add(roll.barcode);
                      } else {
                        _selected.remove(roll.barcode);
                      }
                    }),
                  );
                },
              )),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.of(context)
                            .pop(_selected.toList()..sort()),
                    child: UrduAwareText(
                        '${widget.submitLabel} (${_selected.length})'),
                  )),
            ])),
      );
}
