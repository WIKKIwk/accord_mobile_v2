import 'package:material_ui/material_ui.dart';
import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/production/preparation_orders_warm_store.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/feedback/inline_error_message.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import 'preparation_cutting_job_sheet.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_cutting_order_summary.dart';

typedef _Row = Map<String, dynamic>;

class PreparationOpeningWipScreen extends StatefulWidget {
  const PreparationOpeningWipScreen({super.key});

  @override
  State<PreparationOpeningWipScreen> createState() => _OpeningState();
}

class _OpeningState extends State<PreparationOpeningWipScreen> {
  final _scope = currentSessionReadScope();
  final _api = MobileApi.instance;
  final _metres = TextEditingController();
  final _kg = TextEditingController();
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _form = GlobalKey<FormState>();
  List<_Row> _orders = [], _rolls = [];
  List<String> _warehouses = [];
  _Row? _order, _pending;
  String? _warehouse, _error;
  bool _busy = false;

  bool get _current =>
      mounted &&
      _scope == currentSessionReadScope() &&
      RouteAccess.canOpen(AppRoutes.preparationOpeningWip);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _metres.dispose();
    _kg.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _read();
    } catch (e) {
      if (_current) setState(() => _error = cuttingWorkError(e));
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final pending = await _api.pendingOpeningRoll();
    if (!_current) return;
    setState(() => _pending = pending);
    final page = await _api.preparationOpeningWip();
    if (!_current) return;
    final targets = (page['orders'] as List).cast<_Row>();
    final previous = _order;
    setState(() {
      _orders = targets;
      _rolls = (page['rolls'] as List).cast<_Row>();
      _warehouses = (page['warehouses'] as List).cast<String>();
      if (!_warehouses.contains(_warehouse)) {
        _warehouse = _warehouses.length == 1 ? _warehouses.first : null;
      }
      _order = targets
          .where((o) =>
              previous != null &&
              o['order_id'] == previous['order_id'] &&
              o['material_id'] == previous['material_id'] &&
              o['micron'] == previous['micron'] &&
              o['width_mm'] == previous['width_mm'])
          .firstOrNull;
    });
  }

  Future<void> _save() async {
    if (!_current || _busy) return;
    final order = _order;
    if (_pending == null &&
        (order == null ||
            _warehouse == null ||
            !_form.currentState!.validate())) {
      return;
    }
    final input = _pending ??
        <String, dynamic>{
          for (final k in ['order_id', 'material_id', 'micron', 'width_mm'])
            k: order![k],
          'warehouse': _warehouse,
          'metres': _parse(_metres.text),
          'kg': _parse(_kg.text),
        };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final barcode = await _api.receiveOpeningRoll(input);
      if (!_current) return;
      _pending = null;
      _metres.clear();
      _kg.clear();
      _form.currentState?.reset();
      await PreparationOrdersWarmStore.instance.invalidateAfterCut();
      if (!mounted || !_current) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rulon omborga kiritildi')));
      await _read();
      if (!_current) return;
      final saved = _rolls.where((r) => r['barcode'] == barcode).firstOrNull;
      if (saved != null) {
        setState(() => _busy = false);
        await _qr(saved);
      }
    } catch (e) {
      if (!_current) return;
      setState(() => _error = cuttingWorkError(e));
      try {
        final retry = await _api.pendingOpeningRoll();
        if (_current) setState(() => _pending = retry);
        if (_current &&
            retry == null &&
            e is MobileApiException &&
            e.statusCode == 409) {
          await _read();
        }
      } catch (_) {
        if (_current) {
          setState(
              () => _error = 'Kirimni tekshirish uchun sahifani yangilang.');
        }
      }
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(_Row roll) async {
    if (!_current || _busy || roll['can_cancel'] != true) return;
    final yes = await showM3ConfirmDialog(
        context: context,
        title: 'Kirimni bekor qilish',
        message:
            '${_title(roll)} · ${_n(roll['metres'])} m\n${roll['barcode']}\nRulon ombordan chiqarilib, metraj qaytariladi.',
        confirmLabel: 'Kirimni bekor qilish',
        cancelLabel: 'Ortga');
    if (!_current || yes != true || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.cancelOpeningRoll(roll['barcode'] as String);
      if (!_current) return;
      await PreparationOrdersWarmStore.instance.invalidateAfterCut();
      if (_current) await _read();
    } catch (e) {
      if (_current) setState(() => _error = cuttingWorkError(e));
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _qr(_Row roll) async {
    if (!_current) return;
    final barcode = roll['barcode'] as String;
    await showWorkerOutputQr(
        context: context,
        payload: barcode,
        bluetoothOnly: true,
        canReprint: () => _current,
        printLabel: (selection) async {
          final printer = selection.bluetoothPrinter;
          if (printer == null || !_current) throw const RpsQrReprintCancelled();
          final label = await _api.openingRollLabel(
              barcode, printer.printer, printer.printMode);
          if (!_current) throw const RpsQrReprintCancelled();
          if (label.epc.toUpperCase() != barcode.toUpperCase()) {
            throw StateError('QR kodi mos kelmadi');
          }
          await printPreparationCuttingLabel(label, printer);
          return null;
        },
        builder: (reprint) => ListenableBuilder(
            listenable: AppSession.instance.revision,
            builder: (context, _) => !_current
                ? const SizedBox.shrink()
                : RpsQrReprintSheet(
                    title: 'Opening WIP',
                    payload: barcode,
                    itemName: _title(roll),
                    details: [
                      RpsQrDetail('Material', _film(roll)),
                      RpsQrDetail('Ombor', roll['warehouse'] as String),
                      RpsQrDetail('Metraj', '${_n(roll['metres'])} m'),
                      RpsQrDetail('Vazn', '${_n(roll['kg'])} kg')
                    ],
                    errorMessage: workerOutputPrintError,
                    onReprint: reprint)));
  }

  String _n(num v) => preparationCuttingNumber(v);
  String _title(_Row item) => '${item['code']} · ${item['title']}';
  String _film(_Row item) =>
      '${item['material']} · ${_n(item['micron'])} µm · ${_n(item['width_mm'])} mm';
  double? _parse(String? text) =>
      double.tryParse((text ?? '').trim().replaceAll(',', '.'));

  Future<void> _pick() async {
    final row = await showModalBottomSheet<_Row>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheet) => M3PickerSheet<_Row>(
            title: 'Buyurtma va material',
            hintText: 'Buyurtma raqami, nomi yoki material',
            items: _orders,
            itemTitle: (r) =>
                '${_title(r)}${r['closed'] == true ? ' · Yopilgan' : ''}',
            itemSubtitle: (r) =>
                '${_film(r)} · ${_n(r['remaining_m'])} m qoldi',
            matchesQuery: (r, q) => '${_title(r)} ${_film(r)} ${r['order_id']}'
                .toLowerCase()
                .contains(q.toLowerCase()),
            onSelected: (r) => Navigator.pop(sheet, r)));
    if (!_current || row == null) return;
    _form.currentState?.reset();
    setState(() {
      _order = row;
      _error = null;
    });
  }

  Widget _metric(TextEditingController controller, String label, String unit,
          double limit) =>
      TextFormField(
          controller: controller,
          enabled: !_busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: label,
              suffixText: unit,
              border: const OutlineInputBorder()),
          validator: (text) {
            final value = _parse(text);
            if (value == null ||
                !value.isFinite ||
                value <= 0 ||
                !RegExp(r'^\d+([.,]\d{1,6})?$').hasMatch(text!.trim())) {
              return 'Musbat son kiriting';
            }
            if (unit == 'kg' && value < 0.1) return 'Kamida 0,1 kg';
            if (value > limit) return 'Ko‘pi bilan ${_n(limit)} $unit';
            return null;
          });

  Widget _entry() {
    final order = _order;
    final retry = _pending;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 144),
        children: [
          if (retry != null) ...[
            Text(
                'Tasdiqlanmagan kirim · ${retry['order_id']} · ${retry['metres']} m · ${retry['kg']} kg'),
            FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Kirimni qayta tekshirish')),
          ] else if (_warehouses.isEmpty) ...[
            const Text('Tayyor rulon uchun biriktirilgan ombor yo‘q.'),
          ] else if (_orders.isEmpty) ...[
            const Text('Qolgan metraji bor buyurtmalar topilmadi.'),
          ] else ...[
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(order == null
                    ? 'Buyurtma va material tanlang'
                    : _title(order)),
                subtitle: order == null
                    ? null
                    : Text(
                        '${_film(order)}${order['closed'] == true ? ' · Yopilgan' : ''}'),
                trailing: const Icon(Icons.search),
                onTap: _busy ? null : _pick),
            if (order != null) ...[
              Text(
                  'Qoldiq  ${_n(order['remaining_m'])} / ${_n(order['total_m'])} m',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                  value: (1 -
                          (order['remaining_m'] as num) /
                              (order['total_m'] as num))
                      .clamp(0.0, 1.0)),
            ],
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
                key: ValueKey(_warehouse),
                initialValue: _warehouse,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Tayyor rulon ombori',
                    border: OutlineInputBorder()),
                items: [
                  for (final warehouse in _warehouses)
                    DropdownMenuItem(value: warehouse, child: Text(warehouse))
                ],
                onChanged:
                    _busy ? null : (w) => setState(() => _warehouse = w)),
            if (order != null)
              Form(
                  key: _form,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        _metric(_metres, 'Rulon metraji', 'm',
                            (order['remaining_m'] as num).toDouble()),
                        const SizedBox(height: 16),
                        _metric(_kg, 'Netto vazn', 'kg', 999999999999),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                            onPressed:
                                _busy || _warehouse == null ? null : _save,
                            icon: const Icon(Icons.qr_code_rounded),
                            label: const Text('Rulonni kiritish')),
                      ])),
          ],
        ]);
  }

  Widget _history() {
    final query = _search.text.trim().toLowerCase();
    final rolls = _rolls
        .where((r) =>
            '${_title(r)} ${_film(r)} ${r['barcode']} ${r['warehouse']}'
                .toLowerCase()
                .contains(query))
        .toList();
    return Column(children: [
      Padding(
          padding: const EdgeInsets.all(12),
          child: AppSearchField(
              controller: _search,
              focusNode: _focus,
              hintText: 'Buyurtma, material yoki QR',
              showLeading: false,
              onChanged: (_) => setState(() {}),
              onClear: () => setState(_search.clear))),
      Expanded(
          child: rolls.isEmpty
              ? const Center(child: Text('Rulonlar topilmadi'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 144),
                  itemCount: rolls.length,
                  itemBuilder: (context, i) {
                    final r = rolls[i];
                    return ListTile(
                        leading: const Icon(Icons.qr_code_rounded),
                        title: Text(_title(r)),
                        subtitle: Text(
                            '${_film(r)}\n${_n(r['metres'])} m · ${_n(r['kg'])} kg · ${r['warehouse']}'),
                        onTap: _busy ? null : () => _qr(r),
                        trailing: r['can_cancel'] != true
                            ? null
                            : IconButton(
                                tooltip: 'Kirimni bekor qilish',
                                onPressed: _busy ? null : () => _cancel(r),
                                icon:
                                    const Icon(Icons.delete_outline_rounded)));
                  })),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) => !_current
          ? const SizedBox.shrink()
          : AppShell(
              title: 'Opening WIP',
              subtitle: '',
              nativeTopBar: true,
              actions: [
                IconButton(
                    tooltip: 'Yangilash',
                    onPressed: _busy ? null : _load,
                    icon: const Icon(Icons.refresh))
              ],
              contentPadding: EdgeInsets.zero,
              drawer: const PreparationDrawer(
                  selectedRouteName: AppRoutes.preparationOpeningWip),
              bottom: const PreparationDock(
                  selectedRouteName: AppRoutes.preparationOpeningWip),
              child: DefaultTabController(
                  length: 2,
                  child: Column(children: [
                    const TabBar(
                        tabs: [Tab(text: 'Kirim'), Tab(text: 'Rulonlar')]),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error != null) InlineErrorMessage(message: _error!),
                    Expanded(
                        child: _busy && _orders.isEmpty && _rolls.isEmpty
                            ? const SizedBox.shrink()
                            : Material(
                                type: MaterialType.transparency,
                                child: TabBarView(children: [_entry(), _history()]))),
                  ])),
            ));
}
