import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/print_service.dart';
import '../../../core/printing/progress_printer_option.dart';
import '../../../core/production/preparation_orders_warm_store.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/buttons/switcher_add_button.dart';
import '../../../core/widgets/feedback/inline_error_message.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../gscale/material_receipt_defaults.dart';
import '../../shared/presentation/progress_printer_picker.dart';
import '../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import '../logic/preparation_opening_sync.dart';
import 'preparation_cutting_job_sheet.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_cut_layout.dart';
import 'widgets/preparation_cutting_order_summary.dart';

typedef _Row = Map<String, dynamic>;

class PreparationOpeningWipScreen extends StatefulWidget {
  const PreparationOpeningWipScreen({super.key, this.live});

  final OpeningFeed? live;

  @override
  State<PreparationOpeningWipScreen> createState() => _OpeningState();
}

class _OpeningState extends State<PreparationOpeningWipScreen>
    with WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  final _api = MobileApi.instance;
  final _width = TextEditingController();
  ProgressPrinterOption? _printer;
  final _metres = TextEditingController();
  final _kg = TextEditingController();
  final _search = TextEditingController();
  final _focus = FocusNode();
  var _form = GlobalKey<FormState>();
  num? _astatkaLimit;
  List<_Row> _orders = [], _rolls = [];
  List<String> _warehouses = [];
  _Row? _order, _pending;
  String? _warehouse, _error;
  bool _busy = false;
  final _live = OpeningWipSync();
  bool _visible = false, _confirmed = false, _legacy = false;
  String? _syncError;

  bool get _current =>
      mounted &&
      _scope == currentSessionReadScope() &&
      RouteAccess.canOpen(AppRoutes.preparationOpeningWip);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppSession.instance.revision.addListener(_sessionChanged);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    if (visible == _visible) return;
    _visible = visible;
    _follow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _follow();
  }

  @override
  void dispose() {
    _live.stop();
    AppSession.instance.revision.removeListener(_sessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    _width.dispose();
    _metres.dispose();
    _kg.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sessionChanged() {
    _live.stop();
    if (_current) _follow();
  }

  bool get _foreground {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return _current &&
        _visible &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
  }

  void _follow() {
    if (!_foreground || _legacy) {
      _live.stop();
      return;
    }
    if (_busy) return;
    _live.follow(
      source: widget.live ?? _api.preparationOpeningLive,
      active: () => _foreground,
      apply: _apply,
      disconnected: _disconnected,
    );
  }

  void _disconnected(bool denied) {
    if (!_current) return;
    setState(() {
      _confirmed = false;
      _syncError = denied
          ? 'Opening WIP uchun ruxsat yo‘q.'
          : 'Aloqa uzildi. Qayta ulanmoqda…';
      if (denied) {
        _live.discard();
        _order = _pending = null;
        _orders = [];
        _rolls = [];
        _warehouses = [];
        _warehouse = null;
      }
    });
  }

  void _finish() {
    if (!_current) return;
    setState(() => _busy = false);
    _follow();
  }

  Future<void> _load() async {
    if (!_current || _busy) return;
    setState(() => _busy = true);
    try {
      final cached = await _live.restore();
      if (!_current) return;
      if (cached != null) {
        final pending = await _api.pendingOpeningRoll();
        if (!_current) return;
        _pending = pending;
        _apply(cached, confirmed: false);
      } else {
        await _read();
      }
    } catch (e) {
      if (!_current) return;
      if (e is MobileApiException &&
          (e.statusCode == 401 || e.statusCode == 403)) {
        _disconnected(true);
      } else {
        setState(() => _syncError = cuttingWorkError(e));
      }
    } finally {
      _finish();
    }
  }

  Future<void> _read() async {
    final pending = await _api.pendingOpeningRoll();
    if (!_current) return;
    if (pending != _pending) setState(() => _pending = pending);
    final frame = await _api.preparationOpeningWip(cursor: _live.cursor);
    if (!_current) return;
    _legacy = !frame.containsKey('type') && !frame.containsKey('cursor');
    if (_legacy) {
      _apply(frame);
      return;
    }
    try {
      _apply(_live.accept(frame));
    } on FormatException {
      _live.discard();
      rethrow;
    }
  }

  void _apply(_Row page, {bool confirmed = true}) {
    if (!_current) return;
    final targets = (page['orders'] as List).cast<_Row>();
    final previous = _order;
    setState(() {
      _confirmed = confirmed;
      _syncError = confirmed ? null : 'Ma’lumotlar tekshirilmoqda…';
      _orders = targets;
      _astatkaLimit = page['astatka_limit_m'] as num?;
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
    if (!_current || _busy || !_confirmed) return;
    final order = _order;
    if (_pending == null &&
        (order == null ||
            _warehouse == null ||
            !_form.currentState!.validate())) {
      return;
    }
    final input = _pending ??
        <String, dynamic>{
          for (final k in ['order_id', 'material_id', 'micron']) k: order![k],
          'width_mm': _parse(_width.text),
          'warehouse': _warehouse,
          'metres': _parse(_metres.text),
          if (order!.containsKey('roll_limit_m'))
            'expected_remaining_m': order['remaining_m'],
          'kg': _parse(_kg.text),
        };
    FocusScope.of(context).unfocus();
    final printer = _printer;
    _live.stop();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final barcode = await _api.receiveOpeningRoll(input);
      if (!_current) return;
      _confirmed = false;
      _pending = null;
      // Start the next roll with untouched fields, keeping the actual width.
      _form = GlobalKey<FormState>();
      _metres.clear();
      _kg.clear();
      await _afterReceipt(barcode, printer);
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
              () => _syncError = 'Kirim holati avtomatik qayta tekshiriladi.');
        }
      }
    } finally {
      _finish();
    }
  }

  Future<void> _choosePrinter() async {
    if (!_current || _busy) return;
    setState(() => _busy = true);
    try {
      final selected =
          await pickProgressPrinter(context, useCachedBluetooth: false);
      if (!_current || selected == null) return;
      setState(() => _printer = selected);
    } catch (_) {
      if (_current) _notice('Printerga ulanib bo‘lmadi.');
    } finally {
      _finish();
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String?> _print(
      String barcode, ProgressPrinterOption selection) async {
    if (!_current) throw const RpsQrReprintCancelled();
    final label = await _api.openingRollLabel(
        barcode, selection.printer, selection.printMode,
        driverUrl: selection.transport.isLocal ? null : selection.driverUrl);
    if (!_current) throw const RpsQrReprintCancelled();
    if (!label.ok || label.epc.toUpperCase() != barcode.toUpperCase()) {
      throw StateError('Yorliq ma’lumoti mos kelmadi');
    }
    final bluetooth = selection.bluetoothPrinter;
    if (bluetooth != null) {
      await printPreparationCuttingLabel(label, bluetooth);
    } else if (selection.transport.isOffline) {
      final result = await PrintService.printRps(
          label.toRollLabelPrintRequest(),
          printerProfile: selection.offlinePrinter,
          transport: selection.transport);
      if (!result.ok) throw StateError('Yorliq chop etilmadi');
    }
    return null;
  }

  // Stock has already been posted. A print or refresh failure must never
  // turn a retry into another receipt.
  Future<void> _afterReceipt(
      String barcode, ProgressPrinterOption? printer) async {
    var printFailed = false;
    if (printer != null) {
      try {
        await _print(barcode, printer);
      } catch (_) {
        printFailed = true;
      }
    }
    if (!_current) return;
    try {
      await PreparationOrdersWarmStore.instance.invalidateAfterCut();
      if (!_current) return;
      await _read();
    } catch (_) {
      if (!_current) return;
      setState(() {
        _order = null;
        _orders = [];
        _syncError = 'Rulon saqlandi. Qoldiq avtomatik yangilanadi.';
      });
    }
    if (!_current) return;
    if (printer != null && !printFailed) {
      _notice('Rulon saqlandi va yorliq chop etildi');
      return;
    }
    final saved = _rolls.where((r) => r['barcode'] == barcode).firstOrNull;
    if (saved == null) {
      _notice('Rulon saqlandi. Yorliqni Rulonlar bo‘limidan chiqaring.');
      return;
    }
    setState(() => _busy = false);
    await _qr(saved, printFailed: printFailed);
  }

  Future<void> _cancel(_Row roll) async {
    if (!_current || _busy || !_confirmed || roll['can_cancel'] != true) return;
    final yes = await showM3ConfirmDialog(
        context: context,
        title: 'Kirimni bekor qilish',
        message:
            '${_title(roll)} · ${_n(roll['metres'])} m\n${roll['barcode']}\nRulon ombordan chiqarilib, metraj qaytariladi.',
        confirmLabel: 'Kirimni bekor qilish',
        cancelLabel: 'Ortga');
    if (!_current || yes != true || _busy || !_confirmed) return;
    _live.stop();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.cancelOpeningRoll(roll['barcode'] as String);
      if (!_current) return;
      _confirmed = false;
      await PreparationOrdersWarmStore.instance.invalidateAfterCut();
      if (_current) await _read();
    } catch (e) {
      if (_current) setState(() => _error = cuttingWorkError(e));
    } finally {
      _finish();
    }
  }

  Future<void> _qr(_Row roll, {bool printFailed = false}) async {
    if (!_current) return;
    final barcode = roll['barcode'] as String;
    await showWorkerOutputQr(
        context: context,
        payload: barcode,
        selectedPrinter: _printer,
        bluetoothOnly: _printer == null,
        canReprint: () => _current,
        printLabel: (selection) => _print(barcode, selection),
        builder: (reprint) => ListenableBuilder(
            listenable: AppSession.instance.revision,
            builder: (context, _) => !_current
                ? const SizedBox.shrink()
                : RpsQrReprintSheet(
                    title: printFailed
                        ? 'Rulon saqlandi. Yorliq chop etilmadi'
                        : 'Opening WIP',
                    payload: barcode,
                    itemName: _title(roll),
                    details: [
                      RpsQrDetail('Material', _film(roll)),
                      RpsQrDetail('Ombor', roll['warehouse'] as String),
                      RpsQrDetail('Metraj', '${_n(roll['metres'])} m'),
                      if (_tail(roll) > 0) ...[
                        RpsQrDetail('Buyurtmaga',
                            '${_n(roll['metres'] - _tail(roll))} m'),
                        RpsQrDetail('Astatka', '${_n(_tail(roll))} m'),
                      ],
                      RpsQrDetail('Vazn', '${_n(roll['kg'])} kg')
                    ],
                    errorMessage: workerOutputPrintError,
                    onReprint: reprint)));
  }

  String _n(num v) => groupCuttingDigits(
      formatQuantity(v.toDouble(), decimalPlaces: 6, trimTrailingZeros: true));
  num _tail(_Row roll) => (roll['astatka_m'] as num?) ?? 0;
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
    _width.text = ReceiptRollWidth.format((row['width_mm'] as num).toDouble());
    _metres.clear();
    _kg.clear();
    setState(() {
      _order = row;
      _error = null;
    });
  }

  // Older servers accept only the unfilled order length. A null limit on
  // newer servers means the master has no rule for this micron.
  num? _rollLimit(_Row order) => (order.containsKey('roll_limit_m')
      ? order['roll_limit_m']
      : order['remaining_m']) as num?;

  String? _metresError(_Row order, double value) {
    final limit = _rollLimit(order);
    if (limit != null && value > limit) {
      return 'Ko‘pi bilan ${_n(limit)} m';
    }
    final cap = _astatkaLimit;
    final left = order['remaining_m'] as num;
    if (cap != null && value > left + cap) {
      return 'Astatka ko‘pi bilan ${_n(cap)} m';
    }
    return null;
  }

  Widget _allocation(_Row order) {
    final left = order['remaining_m'] as num;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _metres,
      builder: (context, edit, _) {
        final value = _parse(edit.text);
        if (value == null ||
            !value.isFinite ||
            value <= left ||
            !_decimal.hasMatch(edit.text.trim()) ||
            _metresError(order, value) != null) {
          return const SizedBox.shrink();
        }
        return PreparationOverrunNote('Buyurtmaga ${_n(left)} m',
            detail: 'Astatka ${_n(value - left)} m');
      },
    );
  }

  static final _decimal = RegExp(r'^\d+([.,]\d{1,6})?$');

  Widget _metric(TextEditingController controller, String label, String unit,
      {double? limit, ReceiptRollWidth? width, _Row? order}) {
    return TextFormField(
      controller: controller,
      enabled: !_busy,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction:
          unit == 'kg' ? TextInputAction.done : TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: Theme.of(context).textTheme.titleMedium,
      onTap: () {
        if (width != null) {
          controller.selection = TextSelection(
              baseOffset: 0, extentOffset: controller.text.length);
        }
      },
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        suffixText: unit,
        helperText: width == null ? null : 'Ruxsat etilgan en  ${width.label}',
        errorMaxLines: 2,
        border: const OutlineInputBorder(),
      ),
      validator: (text) {
        final value = _parse(text);
        if (value == null ||
            !value.isFinite ||
            value <= 0 ||
            !_decimal.hasMatch(text!.trim())) {
          return 'Musbat son kiriting';
        }
        if (width != null && !width.allows(value)) {
          return '${width.label} oralig‘ida kiriting';
        }
        if (order != null) return _metresError(order, value);
        if (unit == 'kg' && value < 0.1) return 'Kamida 0,1 kg';
        if (limit != null && value > limit) {
          return 'Ko‘pi bilan ${_n(limit)} $unit';
        }
        return null;
      },
    );
  }

  static final _actionStyle = appPillActionButtonStyle.copyWith(
    minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
    visualDensity: VisualDensity.standard,
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
  );

  Widget _orderCard(_Row? order) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (order == null) {
      return SwitcherAddButton(
        buttonKey: const ValueKey('preparation-opening-wip-order'),
        padding: EdgeInsets.zero,
        side: BorderSide.none,
        onPressed: _busy ? null : _pick,
        icon: Icons.search_rounded,
        label: 'Buyurtma va material tanlang',
      );
    }
    final total = order['total_m'] as num;
    final left = order['remaining_m'] as num;
    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : _pick,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(_title(order),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold))),
              const SizedBox(width: 8),
              Text('Almashtirish',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: colors.primary)),
              Icon(Icons.expand_more, color: colors.primary),
            ]),
            const SizedBox(height: 4),
            Text(
                '${_film(order)}${order['closed'] == true ? ' · Yopilgan' : ''}',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (final item in [
                    ('Qolgan metraj', left, colors.primary),
                    ('Buyurtma jami', total, colors.onSurface)
                  ])
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$1,
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: colors.onSurfaceVariant)),
                          Text('${_n(item.$2)} m',
                              style: theme.textTheme.titleMedium?.copyWith(
                                  color: item.$3, fontWeight: FontWeight.bold)),
                        ]),
                ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: (1 - left / total).clamp(0.0, 1.0),
                minHeight: 6,
                borderRadius: BorderRadius.circular(8)),
          ]),
        ),
      ),
    );
  }

  Widget _choiceLabel(IconData icon, String label) {
    final theme = Theme.of(context);
    return Row(children: [
      Icon(icon, size: 20, color: theme.colorScheme.primary),
      const SizedBox(width: 10),
      Expanded(
        child: Text(label,
            style: theme.textTheme.titleSmall, overflow: TextOverflow.ellipsis),
      ),
    ]);
  }

  Widget _warehousePicker() {
    final colors = Theme.of(context).colorScheme;
    Widget label(String name) => _choiceLabel(Icons.warehouse_outlined, name);
    return Material(
      color: colors.surfaceContainerLowest,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: _warehouses.length == 1
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: label(_warehouse!)),
            )
          : DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _warehouse,
                isExpanded: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                borderRadius: BorderRadius.circular(20),
                icon: const Icon(Icons.expand_more_rounded, size: 20),
                hint: label('Tayyor rulon ombori'),
                selectedItemBuilder: (_) => _warehouses.map(label).toList(),
                items: [
                  for (final warehouse in _warehouses)
                    DropdownMenuItem(
                      value: warehouse,
                      child: Text(warehouse, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _busy ? null : (w) => setState(() => _warehouse = w),
              ),
            ),
    );
  }

  Widget _printerButton() {
    final printer = _printer;
    final colors = Theme.of(context).colorScheme;
    return Row(children: [
      Expanded(
        child: TextButton(
          onPressed: _busy ? null : _choosePrinter,
          style: _actionStyle.copyWith(
            backgroundColor:
                WidgetStatePropertyAll(colors.surfaceContainerLowest),
          ),
          child: Row(children: [
            Expanded(
              child: _choiceLabel(Icons.print_outlined,
                  printer?.printerLabel ?? 'Printer tanlash'),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: colors.onSurfaceVariant),
          ]),
        ),
      ),
      if (printer != null) ...[
        const SizedBox(width: 6),
        IconButton.filledTonal(
          tooltip: 'Avtomatik chop etishni o‘chirish',
          onPressed: _busy ? null : () => setState(() => _printer = null),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ]);
  }

  Widget _entry() {
    final order = _order;
    final retry = _pending;
    final theme = Theme.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(8),
      children: [
        if (retry != null) ...[
          Text(
              'Tasdiqlanmagan kirim · ${retry['order_id']} · ${retry['width_mm']} mm · ${retry['metres']} m · ${retry['kg']} kg'),
          const SizedBox(height: 6),
          _printerButton(),
          const SizedBox(height: 6),
          SwitcherAddButton(
            buttonKey: const ValueKey('preparation-opening-wip-retry'),
            padding: EdgeInsets.zero,
            side: BorderSide.none,
            onPressed: _busy || !_confirmed ? null : _save,
            icon: Icons.refresh_rounded,
            label: 'Kirimni qayta tekshirish',
          ),
        ] else if (_warehouses.isEmpty)
          const Text('Tayyor rulon uchun biriktirilgan ombor yo‘q.')
        else if (_orders.isEmpty)
          const Text('Qolgan metraji bor buyurtmalar topilmadi.')
        else ...[
          _orderCard(order),
          const SizedBox(height: 6),
          _warehousePicker(),
          const SizedBox(height: 6),
          if (order != null)
            Form(
              key: _form,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    _metric(_width, 'Rulon eni', 'mm',
                        width: ReceiptRollWidth(
                            (order['width_mm'] as num).toDouble())),
                    const SizedBox(height: 10),
                    if (order['roll_limit_m'] case final num max) ...[
                      Text(
                          '${_n(order['micron'])} µm · Bir rulon ${_n(max)} m gacha',
                          style: theme.textTheme.labelLarge),
                      const SizedBox(height: 10),
                    ],
                    LayoutBuilder(builder: (context, constraints) {
                      final metres =
                          _metric(_metres, 'Rulon metraji', 'm', order: order);
                      final kg =
                          _metric(_kg, 'Netto vazn', 'kg', limit: 999999999999);
                      if (constraints.maxWidth < 325 ||
                          MediaQuery.textScalerOf(context).scale(16) > 19) {
                        return Column(
                            children: [metres, const SizedBox(height: 12), kg]);
                      }
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: metres),
                            const SizedBox(width: 8),
                            Expanded(child: kg),
                          ]);
                    }),
                    _allocation(order),
                    const SizedBox(height: 10),
                  ]),
            ),
          _printerButton(),
          if (order != null) ...[
            const SizedBox(height: 6),
            SwitcherAddButton(
              buttonKey: const ValueKey('preparation-opening-wip-save'),
              padding: EdgeInsets.zero,
              side: BorderSide.none,
              onPressed:
                  _busy || !_confirmed || _warehouse == null ? null : _save,
              icon: _printer == null ? Icons.add_rounded : Icons.print_rounded,
              label: _printer == null
                  ? 'Rulonni kiritish'
                  : 'Kiritish va chop etish',
            ),
          ],
        ],
      ],
    );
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
          padding: const EdgeInsets.all(8),
          child: AppSearchField(
              controller: _search,
              focusNode: _focus,
              hintText: 'Buyurtma, material yoki QR',
              showLeading: false,
              onChanged: (_) => setState(() {}),
              onClear: () => setState(_search.clear))),
      if (_rolls.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: _printerButton(),
        ),
      Expanded(
          child: rolls.isEmpty
              ? const Center(child: Text('Rulonlar topilmadi'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: rolls.length,
                  itemBuilder: (context, i) {
                    final r = rolls[i];
                    return ListTile(
                        leading: const Icon(Icons.qr_code_rounded),
                        title: Text(_title(r)),
                        subtitle: Text(
                            '${_film(r)}\n${_n(r['metres'])} m · ${_n(r['kg'])} kg · ${r['warehouse']}'
                            '${_tail(r) > 0 ? '\nBuyurtmaga ${_n(r['metres'] - _tail(r))} m · Astatka ${_n(_tail(r))} m' : ''}'),
                        onTap: _busy || !_confirmed ? null : () => _qr(r),
                        trailing: r['can_cancel'] != true
                            ? null
                            : IconButton(
                                tooltip: 'Kirimni bekor qilish',
                                onPressed: _busy || !_confirmed
                                    ? null
                                    : () => _cancel(r),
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
                    if (_error ?? _syncError case final String message)
                      InlineErrorMessage(message: message),
                    Expanded(
                        child: _busy && _orders.isEmpty && _rolls.isEmpty
                            ? const SizedBox.shrink()
                            : Material(
                                type: MaterialType.transparency,
                                child: TabBarView(
                                    children: [_entry(), _history()]))),
                  ])),
            ));
}
