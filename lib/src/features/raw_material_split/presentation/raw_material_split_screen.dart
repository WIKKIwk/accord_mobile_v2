import 'dart:async';

import 'dart:convert';
import '../../../core/production/worker_queue_limit_store.dart';
import '../../../core/realtime/worker_live_connection.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../preparation/models/preparation_models.dart';
import '../../waste/presentation/waste_operator_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/print_service.dart';
import '../../../core/production/rezka_print_queue.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/forms/worker_rezka_fields.dart';
import '../../../core/widgets/scanner/production_quick_scanner_panel.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/printing/printer_selection_row.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/scanner/raw_material_barcode.dart';
import '../../../core/widgets/scanner/raw_material_scan_dialog.dart';
import '../../gscale/gscale_mobile_app.dart';
import '../../shared/presentation/scanned_preparation_roll_notes.dart';
import '../models/raw_material_split_models.dart';
import '../models/raw_material_split_width_plan.dart';
import '../../preparation/presentation/widgets/preparation_cutting_order_picker.dart';
import '../../preparation/presentation/widgets/preparation_cutting_warehouse_picker.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../preparation/presentation/widgets/rezka_mode_options.dart';
import 'raw_split_cut_plan_card.dart';
import 'raw_split_worker_queue.dart';
import '../../preparation/presentation/widgets/preparation_correction.dart';
import 'raw_material_split_navigation.dart';
import 'raw_material_split_print.dart';
import '../../../core/localization/urdu_aware_text.dart';

class RawMaterialSplitScreen extends StatefulWidget {
  const RawMaterialSplitScreen({super.key, this.apparatusLabel, this.liveEventsLoader}) : _work = null;

  const RawMaterialSplitScreen._worker(this._work, this.liveEventsLoader)
      : apparatusLabel = null;

  final Stream<RawSplitSnapshot> Function(RawSplitSnapshot)? liveEventsLoader;

  final ({
    String barcode,
    RawSplitRoll? expected,
    bool metalayzer,
    ValueNotifier<RawSplitSnapshot?> queue,
    void Function(RawSplitRoll, DateTime?, RawSplitResult?) committed,
    Future<void> Function() refresh,
    PrintDeviceSelection? printer,
    String wifi,
    void Function(PrintDeviceSelection, String) rememberPrinter,
  })? _work;

  final String? apparatusLabel;
  @override
  State<RawMaterialSplitScreen> createState() => _RawMaterialSplitScreenState();
}

class _OutputDraft extends WorkerRezkaFrameControllers {
  String? orderId;
  TextEditingController get gross => kg;
  final width = TextEditingController();
  TextEditingController get length => meter;
  bool get isEmpty =>
      orderId == null && [width, gross, bobina, length].every((c) => c.text.trim().isEmpty);
  BigInt get net {
    final value = rawSplitQuantity(gross.text) -
        rawSplitQuantity(bobina.text, allowZero: true);
    if (value <= BigInt.zero) {
      throw const FormatException(
          'Rulon og‘irligi babina kg dan katta bo‘lsin');
    }
    return value;
  }

  String get netLabel {
    try {
      return 'Netto: ${rawSplitDisplay(rawSplitDecimal(net))} kg';
    } catch (_) {
      return 'Netto: —';
    }
  }

  @override
  void dispose() {
    width.dispose();
    super.dispose();
  }
}

class _RawMaterialSplitScreenState extends State<RawMaterialSplitScreen>
    with WidgetsBindingObserver {
  final _live = WorkerListSync<RawSplitSnapshot>();
  final _sheetQueue = ValueNotifier<RawSplitSnapshot?>(null);
  int _limit = WorkerQueueLimitStore.defaultLimit;
  String _search = '';
  bool _validating = false;
  bool _windowChanged = false;
  bool _watchScan = false;
  Map<String, String> get _window => _watchScan
      ? workerWindowQuery(0, widget._work!.barcode)
      : workerWindowQuery(_limit, _search, _selectedWarehouse);
  WorkerWindowCache get _cache => WorkerWindowCache(
      jsonEncode(['split-v2', widget.apparatusLabel, _window]));
  RawSplitRoll? _lastRow;
  bool _queueDirty = false;
  final _readScope = currentSessionReadScope();
  int _generation = 0;
  bool _foreground = true;
  bool _retrySnapshot = false;
  bool get _workerQueue => widget.apparatusLabel != null;
  bool get _metal => widget._work?.metalayzer ?? _snapshot?.isMetalayzer ??
      (widget.apparatusLabel == PreparationWorkerApparatus.metalayzer.label);
  bool get _current => mounted && currentSessionReadScope() == _readScope;

  final _barcode = TextEditingController();
  final _waste = TextEditingController();
  final _issueNote = TextEditingController();
  final _issueKey = GlobalKey();
  bool _showIssue = false;
  bool _issueSaved = false;
  String? _savedIssueId;
  String? _issueError;
  Map<String, dynamic>? _pendingIssue;
  final _outputs = <_OutputDraft>[];
  RawSplitRoll? _source;
  RawSplitGuidedCut? _cut;
  RawSplitSnapshot? _snapshot;
  String? _selectedWarehouse;
  RawSplitResult? _saved;
  final _printQueue = <RawSplitRoll>[];
  Map<String, dynamic>? _pending;
  PrintDeviceSelection? _printer;
  String _wifiPrinter = 'godex';
  String? _loadError;
  String? _error;
  bool _busy = false;
  bool _confirmedGuidedCut = false;
  bool _scanned = false;
  bool _rejected = false;
  bool _finishing = false;
  bool _detach = false;
  bool _paused = false;
  bool _mayCancel = false;
  DateTime? _startedAt;
  late final String _scope;
  bool get _locked => _busy || _pending != null || _pendingIssue != null;
  @override
  void initState() {
    super.initState();
    _scope = MobileApi.instance.rawSplitScope();
    final work = widget._work;
    if (work != null) {
      _lastRow = _row(work.queue.value, work.barcode);
      _watchScan = work.expected == null && _lastRow == null &&
          work.queue.value?.supportsDelta == true;
    }
    if (_workerQueue || _watchScan) {
      WidgetsBinding.instance.addObserver(this);
      AppSession.instance.revision.addListener(_sessionChanged);
    }
    if (work == null) {
      _reload(restore: _workerQueue);
    } else {
      work.queue.addListener(_queueChanged);
      _printer = work.printer;
      _wifiPrinter = work.wifi;
      _barcode.text = work.barcode;
      _scanned = work.expected == null;
      if (_watchScan) {
        unawaited(_loadScanWindow());
      } else if (work.expected?.material?.isMetalayzer == true) {
        _source = work.expected;
      } else {
        _sourceLookup();
      }
    }
  }

  @override
  void dispose() {
    if (_workerQueue || _watchScan) {
      AppSession.instance.revision.removeListener(_sessionChanged);
      WidgetsBinding.instance.removeObserver(this);
      _stopLive();
    }
    widget._work?.queue.removeListener(_queueChanged);
    _sheetQueue.dispose();
    _barcode.dispose();
    _waste.dispose();
    _issueNote.dispose();
    for (final o in _outputs) {
      o.dispose();
    }
    super.dispose();
  }

  void _stopLive() {
    _generation++;
    _live.stop();
  }

  void _sessionChanged() {
    if (!_current) {
      _stopLive();
      _sheetQueue.value = null;
      if (_watchScan) _queueChanged();
      if (mounted) setState(() => _snapshot = null);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) return;
    _foreground = state == AppLifecycleState.resumed;
    _stopLive();
    if (!_foreground || !_current) return;
    if (_busy && !_watchScan) return;
    if (_retrySnapshot || (_watchScan && _snapshot == null)) {
      unawaited(_reload());
    } else {
      _startLive();
    }
  }

  // The list may exclude a scanned roll by limit, warehouse or search.
  // Subscribe to a barcode-filtered window without changing the list cursor.
  Future<void> _loadScanWindow() async {
    _stopLive();
    final generation = _generation;
    _retrySnapshot = false;
    try {
      final snapshot = await MobileApi.instance.rawSplitSnapshot(window: _window);
      if (!_current || generation != _generation) return;
      final initial = _snapshot == null;
      _snapshot = snapshot;
      if (initial) {
        _lastRow = _row(snapshot, widget._work!.barcode);
        unawaited(_sourceLookup());
      } else {
        _queueChanged();
      }
      _startLive();
    } catch (error) {
      if (!_current || generation != _generation) return;
      if (isWorkerConnectionError(error)) {
        _retrySnapshot = true;
        unawaited(_retryRead(generation));
      } else {
        _denyScan();
      }
    }
  }

  void _denyScan() {
    _stopLive();
    _snapshot = null;
    _queueChanged();
  }

  void _startLive() {
    final initial = _snapshot;
    if ((!_workerQueue && !_watchScan) ||
        !_foreground ||
        !_current ||
        (!_watchScan && _locked) ||
        initial == null ||
        !initial.supportsDelta) {
      return;
    }
    final window = _window;
    _live.follow(
        initial: initial,
        cache: _watchScan ? null : _cache,
        restored: _validating,
        active: () => _foreground && _current,
        source: widget.liveEventsLoader ??
            (value) => MobileApi.instance.rawSplitLive(value, window: window),
        encode: (value) => value.toCache(),
        apply: (snapshot) {
          if (_watchScan) {
            _snapshot = snapshot;
            _queueChanged();
            return;
          }
          _validating = false;
          _sheetQueue.value = snapshot;
          setState(() {
            _snapshot = snapshot;
            _loadError = null;
          });
        },
        denied: () {
          if (_watchScan) return _denyScan();
          _sheetQueue.value = null;
          setState(() {
            _snapshot = null;
            _loadError = (_metal ? 'Metalayzerga kirish huquqi yo‘q.' : 'Rezka omborlarini ko‘rishga ruxsat yo‘q.');
          });
        },
        reload: () => _reload());
  }

  RawSplitRoll? _row(RawSplitSnapshot? snapshot, String barcode) {
    bool matches(RawSplitRoll row) => row.barcode.toLowerCase() == barcode.toLowerCase();
    return snapshot?.queue?.where(matches).firstOrNull ??
        snapshot?.metalayzerHistory.where(matches).firstOrNull;
  }

  void _queueChanged() {
    final work = widget._work;
    if (!mounted || work == null || _saved != null) return;
    final queue = _watchScan ? _snapshot : work.queue.value;
    final authorized = _current && work.queue.value != null && queue != null;
    final next = _row(queue, work.barcode);
    if (identical(next, _lastRow) && !_queueDirty && authorized) {
      return;
    }
    if (_locked) {
      _queueDirty = true;
      return;
    }
    _queueDirty = false;
    final previous = _lastRow;
    _lastRow = next;
    if (!authorized) {
      setState(() {
        _source = null;
        _cut = null;
        _error = 'Navbatga kirish huquqi o‘zgardi.';
      });
      return;
    }
    if (previous != null && next != null) {
      if (jsonEncode(previous.wire) == jsonEncode(next.wire)) return;
      // A queue rule can change without changing the roll or its report.
      if (previous.queueBlocked != next.queueBlocked &&
          jsonEncode({...previous.wire}..remove('queue_blocked')) ==
              jsonEncode({...next.wire}..remove('queue_blocked'))) {
        setState(() {});
        return;
      }
    }
    if (work.metalayzer && !queue.isMetalayzer) {
      setState(() {
        _source = null;
        _error = 'Apparat o‘zgardi. Navbatni qayta oching.';
      });
      return;
    }
    if (work.metalayzer && next?.material != null) {
      setState(() {
        _source = next;
        _startedAt = next!.startedAt;
        _paused = next.paused;
        _error = null;
      });
      return;
    }
    if (_finishing) {
      setState(() {
        _source = null;
        _cut = null;
        _finishing = false;
        _error = 'Rulon o‘zgardi. Navbatni qayta oching.';
      });
      return;
    }
    // The list projection omits guidance. Only refetch this roll on a change.
    unawaited(_sourceLookup(live: true));
  }

  void _committed(
      RawSplitRoll roll, DateTime? started, RawSplitResult? result) {
    if (!_current || _snapshot?.supportsDelta != true) return;
    _live.actions.expect(
        confirmed: () {
          if (!_current) return true;
          final row = _row(_snapshot, roll.barcode);
          if (started != null) {
            return row != null && !row.paused && row.startedAt == started;
          }
          if (roll.material != null) {
            return row == null || row.material?.isMetalayzer == true;
          }
          if (result?.partial == true) {
            return row != null && row.revision != roll.revision;
          }
          return row == null &&
              (_snapshot!.history.any((entry) => entry.id == result?.id) ||
                  _search.isNotEmpty);
        },
        reload: () => unawaited(_reload()));
  }

  void _changeWindow(int limit, String search) {
    if (!_current || (_limit == limit && _search == search)) return;
    _limit = limit;
    _search = search;
    if (_busy) {
      _windowChanged = true;
    } else if (_snapshot?.supportsDelta == true) {
      unawaited(_reload());
    }
  }

  Future<void> _retryRead(int generation) async {
    await _live.connection.retry();
    if (generation == _generation && _current && _foreground) await _reload();
  }

  void _checkScope() {
    if (!mounted || ((_workerQueue || _metal) && !_current) || MobileApi.instance.rawSplitScope() != _scope) {
      throw StateError('Akkaunt o‘zgargan');
    }
  }

  Future<void> _reload({bool restore = false}) async {
    if (_watchScan) return _loadScanWindow();
    if (_busy || (_workerQueue && !_current)) return;
    if (_workerQueue) _stopLive();
    _retrySnapshot = false;
    setState(() {
      _busy = true;
      _loadError = null;
    });
    try {
      if (restore) {
        try {
          _limit = await WorkerQueueLimitStore.load(_scope);
        } catch (_) {
          // Keep the default when preferences are unavailable.
        }
        _checkScope();
      }
      final cache = _cache;
      final generation = _generation;
      if (restore) {
        // A cold disk must not delay the initial network read.
        unawaited(cache.restore((data) {
          if (!_current ||
              generation != _generation ||
              !_busy ||
              _snapshot != null ||
              _windowChanged) {
            return;
          }
          final saved = RawSplitSnapshot.fromJson(data);
          if (!saved.supportsDelta) return;
          _validating = true;
          setState(() => _snapshot = saved);
        }));
      }
      final pending = _metal ? null : await MobileApi.instance.rawSplitPending();
      _checkScope();
      setState(() => _pending = pending);
      final pendingIssue = _metal ? null : await MobileApi.instance.rawSplitIssuePending();
      _checkScope();
      setState(() => _pendingIssue = pendingIssue);
      if (restore && _validating && pending == null && pendingIssue == null) {
        return;
      }
      final snapshot = await MobileApi.instance
          .rawSplitSnapshot(window: _workerQueue ? _window : null);
      _checkScope();
      if (_windowChanged) return;
      _validating = false;
      if (_workerQueue && snapshot.supportsDelta) {
        cache.save(snapshot.toCache());
      }
      _sheetQueue.value = snapshot;
      setState(() {
        _snapshot = snapshot;
        if (!snapshot.warehouses.contains(_selectedWarehouse)) {
          if (_selectedWarehouse != null && snapshot.supportsDelta) {
            _windowChanged = true;
          }
          _selectedWarehouse = null;
        }
      });
    } catch (e) {
      if (e is MobileApiException &&
          (e.statusCode == 401 || e.statusCode == 403)) {
        _cache.discard();
        _sheetQueue.value = null;
      }
      if (mounted) {
        setState(() {
          _snapshot = null;
          _retrySnapshot =
              _workerQueue && _current && isWorkerConnectionError(e);
          _loadError = e is MobileApiException && e.statusCode == 403
              ? (_metal ? 'Metalayzerga kirish huquqi yo‘q.' : 'Rezka omborlarini ko‘rishga ruxsat yo‘q.')
              : 'Omborlarni yuklab bo‘lmadi.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_windowChanged) {
          _windowChanged = false;
          unawaited(_reload());
        } else if (_retrySnapshot && _foreground) {
          unawaited(_retryRead(_generation));
        } else {
          _startLive();
        }
      }
    }
  }

  void _setCut(RawSplitRoll source, RawSplitGuidedCut? cut) {
    _cut = cut;
    _confirmedGuidedCut = false;
    for (final output in _outputs) {
      output.dispose();
    }
    _outputs.clear();
    if (source.guide == null) {
      _outputs.add(_OutputDraft());
    } else if (cut != null) {
      final length = source.lengthM?.trim() ?? '';
      final initialLength = length.isEmpty ? '' : rawSplitDisplay(length);
      for (final output in cut.outputs) {
        _outputs.add(_OutputDraft()
          ..orderId = output.orderId
          ..width.text = rawSplitDisplay(output.width)
          ..length.text = initialLength);
      }
    }
  }

  Future<void> _sourceLookup({bool scan = false, bool live = false}) async {
    final work = widget._work;
    if (_locked) return;
    if (scan) {
      final barcode = await showRawMaterialScanDialog(context);
      if (!mounted || barcode == null || _locked) return;
      _barcode.text = barcode;
    }
    final barcode = work?.barcode ?? rawMaterialBarcodeFromQr(_barcode.text);
    if (barcode.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _source = null;
      _cut = null;
      _saved = null;
    });
    RawSplitRoll? loadedSource;
    try {
      _checkScope();
      final source = _metal
          ? RawSplitRoll.metalayzer(await MobileApi.instance.preparationMetalayzer(barcode, complete: false))
          : await MobileApi.instance.rawSplitSource(barcode);
      _checkScope();
      final expected = work?.expected;
      if ((expected != null && source.stockId != expected.stockId) ||
          (work != null && source.barcode.toLowerCase() != barcode.toLowerCase())) {
        throw const FormatException('Rulon o‘zgargan. Navbatni yangilang.');
      }
      final guide = source.guide;
      setState(() {
        _source = source;
        _startedAt = source.startedAt;
        _paused = source.paused;
        _detach = false;
        _finishing = false;
        if (!_metal) _setCut(source, guide?.ready == true ? guide?.cut : null);
        _waste.clear();
        _issueNote.clear();
        _showIssue = false;
        _issueSaved = false;
        _savedIssueId = null;
        _issueError = null;
      });
      loadedSource = source;
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (_queueDirty && mounted) _queueChanged();
    final source = loadedSource;
    if (!live && mounted && source != null && !source.paused && (work == null || _scanned)) {
      await showScannedPreparationRollNotes(
        context,
        source.barcode,
        isCurrent: () => identical(_source, source) && !_locked,
      );
    }
  }

  Map<String, dynamic> _payload({bool issue = false}) {
    final source = _source!;
    final guide = source.guide;
    if (guide == null) {
      _widthPlan.validateForSave();
    } else if (!guide.ready || !_confirmedGuidedCut || issue) {
      throw const FormatException('Apparat, kadrlar va kesimni tasdiqlang.');
    }
    var sum = BigInt.zero;
    final outputs = <Map<String, String>>[];
    for (final o in _outputs) {
      if (o.gross.text.trim().isEmpty || o.bobina.text.trim().isEmpty) {
        throw const FormatException(
            'Har bir rulonning og‘irligi va babina kg ini kiriting');
      }
      if (o.length.text.trim().isEmpty) {
        throw const FormatException('Har bir rulonning metrajini kiriting');
      }
      if (source.diameterEnabled && o.diameter.text.trim().isEmpty) {
        throw const FormatException('Har bir rulon diametrini mm da kiriting');
      }
      final kg = o.net;
      final width = rawSplitQuantity(o.width.text);
      final length = rawSplitQuantity(o.length.text);
      if (width > rawSplitQuantity(source.widthMm)) {
        throw const FormatException('Chiqish eni asl rulondan katta');
      }
      sum += kg;
      if (guide == null && source.cuttingOrders.isNotEmpty && o.orderId == null) {
        throw const FormatException('Har bir rulon uchun buyurtma yoki omborni tanlang');
      }
      outputs.add({
        if (o.orderId?.isNotEmpty == true) 'order_id': o.orderId!,
        'kg': rawSplitDecimal(kg),
        'width_mm': rawSplitDecimal(width),
        'gross_kg': rawSplitDecimal(rawSplitQuantity(o.gross.text)),
        'bobina_kg':
            rawSplitDecimal(rawSplitQuantity(o.bobina.text, allowZero: true)),
        'length_m': rawSplitDecimal(length),
        if (source.diameterEnabled)
          'diameter_mm': rawSplitDecimal(rawSplitQuantity(o.diameter.text)),
      });
    }
    if (widget._work != null) {
      final remaining = _remainingLength;
      if (_detach && (remaining <= BigInt.zero || sum >= rawSplitQuantity(source.kg))) {
        throw const FormatException('Yechishda metraj va vazn qolishi kerak');
      }
      if (!_detach && remaining != BigInt.zero) {
        throw FormatException(remaining.isNegative
            ? 'Metraj asl rulondan katta'
            : 'Metraj qolgan. Rulonni yeching yoki metrajni tekshiring');
      }
    }
    final check = RawSplitWasteCheck(
      _detach ? sum : rawSplitQuantity(source.kg),
      sum,
      _detach ? '0' : _waste.text,
      allowZeroWaste: _detach || (_cut?.allowsZeroWaste ?? false),
    );
    if (guide != null && check.kind != null) {
      throw FormatException(check.message);
    }
    final useIssue =
        !issue && check.kind != null && _issueSaved && _savedIssueId != null;
    if (!issue && check.kind != null && (!useIssue || check.waste == null)) {
      throw _WasteInputError();
    }
    if (issue && check.kind == null) {
      throw StateError('Hisob teng, vazn xatosi yo‘q');
    }
    return {
      'request_id': newRawSplitRequestId(),
      if (_detach) 'detach': true,
      if (useIssue) 'issue_id': _savedIssueId,
      if (guide != null) 'guided_apparatus_id': _cut!.apparatusId,
      'source_barcode': source.barcode,
      'expected_revision': source.revision!,
      'expected_kg': source.kg,
      'expected_width_mm': source.widthMm,
      'expected_micron': source.micron,
      'waste_kg': issue ? _waste.text.trim() : rawSplitDecimal(check.waste!),
      'outputs': outputs
    };
  }

  Future<bool> _selectPrinter() async {
    final selection = await showPrintDevicePicker(context);
    if (!mounted || selection == null) return false;
    setState(() => _printer = selection);
    widget._work?.rememberPrinter(selection, _wifiPrinter);
    return true;
  }

  Future<void> _save({bool retry = false}) async {
    if (_busy || (!retry && _locked)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = retry ? _pending! : _payload();
      if (_printer == null && !await _selectPrinter()) return;
      _checkScope();
      final result = await MobileApi.instance.rawSplitSave(payload);
      _checkScope();
      if (_source case final roll?) {
        widget._work?.committed(roll, null, result);
      }
      // Stock is already committed. Print failures only expose reprint.
      setState(() {
        _saved = result;
        _source = null;
        _cut = null;
        _pending = null;
        _barcode.clear();
      });
      _printQueue
        ..clear()
        ..addAll(result.outputs);
      await _print(result);
    } on _WasteInputError {
      if (mounted) {
        setState(() => _showIssue = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final target = _issueKey.currentContext;
          if (mounted && target != null) {
            Scrollable.ensureVisible(target,
                duration: const Duration(milliseconds: 200));
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            _saved != null ? 'Omborga saqlandi. Chop etish: $e' : e.toString());
      }
    } finally {
      if (mounted) {
        if (widget._work == null) {
          setState(() => _busy = false);
          await _reload();
        } else if (_saved != null) {
          setState(() => _busy = false);
        } else {
          try {
            final pending = await MobileApi.instance.rawSplitPending();
            _checkScope();
            setState(() => _pending = pending);
          } catch (error) {
            if (mounted) setState(() => _error = error.toString());
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        }
      }
    }
  }

  RawSplitWasteCheck? get _wasteCheck {
    if (_source == null) return null;
    try {
      return RawSplitWasteCheck(
          rawSplitQuantity(_source!.kg),
          _outputs.fold(BigInt.zero, (sum, output) => sum + output.net),
          _waste.text);
    } on FormatException {
      return null;
    }
  }

  Future<void> _saveIssue({bool retry = false}) async {
    if (_busy || (!retry && (_locked || _issueSaved))) return;
    setState(() {
      _busy = true;
      _issueError = null;
      _error = null;
    });
    try {
      if (!retry && _issueNote.text.trim().isEmpty) {
        throw const FormatException('Farq sababini yozing');
      }
      final payload = retry
          ? _pendingIssue!
          : {
              'command': _payload(issue: true),
              'note': _issueNote.text.trim(),
            };
      final savedIssue = await MobileApi.instance.rawSplitReportIssue(payload);
      if (!mounted) return;
      _checkScope();
      setState(() {
        _pendingIssue = null;
        _issueSaved = true;
        _savedIssueId = savedIssue.id;
      });
      if (_source == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: UrduAwareText('Muammo saqlandi')));
      }
    } catch (e) {
      if (mounted) {
        setState(() =>
            _issueError = e is FormatException ? e.message : e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _reload();
      }
    }
  }

  Widget _issueForm() {
    final check = _wasteCheck;
    if (!_showIssue || check?.kind == null) return const SizedBox.shrink();
    return Column(
        key: _issueKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(check!.message,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 12),
          TextField(
            controller: _issueNote,
            enabled: !_locked && !_issueSaved,
            minLines: 2,
            maxLines: 3,
            maxLength: 1000,
            decoration:
                InputDecoration(labelText: localizeUrduUiText('Farq sababi')),
          ),
          if (_issueError != null)
            Text(_issueError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_issueSaved)
            UrduAwareText(check.waste == null
                ? 'Muammo saqlandi. Chop etish uchun atxot kg ni son bilan kiriting.'
                : 'Muammo saqlandi. Endi chop etishingiz mumkin.')
          else
            OutlinedButton(
                onPressed: _locked ? null : () => _saveIssue(),
                child: const UrduAwareText('Muammoni saqlash')),
          const SizedBox(height: 16),
        ]);
  }

  Future<void> _retryWorkerPrint() async {
    final result = _saved;
    if (_busy || result == null || _printQueue.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _print(result);
    } catch (error) {
      if (mounted) setState(() => _error = 'Omborga saqlandi. Chop etish: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print(RawSplitResult result) async {
    final printer = _printer!;
    await drainRezkaPrintQueue(
      _printQueue,
      canContinue: () => mounted,
      printLabel: (output) async {
        _checkScope();
        if (printer.transport.isLocal) {
          final response = await PrintService.printRps(
              rawMaterialSplitPrintRequest(output),
              printerProfile: printer.offlinePrinter,
              bluetoothPrinter: printer.bluetoothPrinter,
              transport: printer.transport);
          if (!response.ok || response.status != 'done') {
            throw StateError('Printer natijani tasdiqlamadi');
          }
        } else {
          await MobileApi.instance.rawSplitPrint(
              splitId: result.id,
              barcode: output.barcode,
              driverUrl: driverUrlForRs(printer.server!),
              printer: _wifiPrinter,
              printMode: 'label');
        }
      },
    );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: UrduAwareText('Chop etildi')));
    }
    if (mounted && widget._work != null) {
      if (result.partial) {
        setState(() => _busy = false);
        await _sourceLookup();
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  BigInt get _remainingLength => rawSplitQuantity(_source!.lengthM ?? '') -
      rawSplitFeed(_outputs.map((o) => o.length.text));

  String get _balance {
    if (_detach) {
      try {
        final metres = _remainingLength;
        final kg = _outputs.fold(rawSplitQuantity(_source!.kg), (left, o) => left - o.net);
        if (kg <= BigInt.zero || metres <= BigInt.zero) {
          return 'Yechishda metraj va vazn qolishi kerak';
        }
        return 'Qoldiq: ${rawSplitDisplayUnits(metres)} m · ${rawSplitDisplayUnits(kg)} kg';
      } on FormatException {
        return 'Qoldiqni hisoblash uchun metraj, og‘irlik va babinani kiriting.';
      }
    }
    final allowsZeroWaste = _cut?.allowsZeroWaste ?? false;
    try {
      final sum = _outputs.fold(BigInt.zero, (a, o) => a + o.net);
      final waste = rawSplitQuantity(_waste.text, allowZero: allowsZeroWaste);
      final delta = rawSplitQuantity(_source!.kg) - sum - waste;
      return 'Chiqish: ${rawSplitDisplay(rawSplitDecimal(sum))} kg · Chiqindi: ${rawSplitDisplay(rawSplitDecimal(waste))} kg'
          '\n${delta == BigInt.zero ? 'Hisob teng ✓' : delta.isNegative ? 'Asl kg dan oshib ketdi' : 'Kiritilmagan: ${rawSplitDisplay(rawSplitDecimal(delta))} kg'}';
    } catch (_) {
      return allowsZeroWaste
          ? 'Og‘irlik, babina va atxot kg ni kiriting. Atxot bo‘lmasa 0 kiriting.'
          : 'Og‘irlik, babina va 0 dan katta atxot kg ni kiriting.';
    }
  }

  RawSplitWidthPlan get _widthPlan {
    final source = _source!;
    final widthsByOrder = {
      for (final order in source.cuttingOrders)
        order.id: rawSplitQuantity(formatRawQuantity(order.width)),
    };
    return RawSplitWidthPlan(
      source.widthMm,
      _outputs.map((output) => output.width.text).toList(),
      plannedWidths: widthsByOrder.values.toList(),
      orderedWidths: {
        for (final (index, output) in _outputs.indexed)
          if (widthsByOrder[output.orderId] case final width?) index: width,
      },
    );
  }

  void _confirmWidth() {
    if (_locked || _source == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      final plan = _widthPlan;
      // Never discard entered weights or widths when another row is edited.
      if (plan.valid && !plan.canFitRoll) {
        final empty = _outputs.where((o) => o.isEmpty).toList();
        for (final output in empty) {
          if (_outputs.length <= 1) break;
          _outputs.remove(output);
          output.dispose();
        }
      }
    });
  }

  void _addRoll() {
    if (_locked || _source == null || !_widthPlan.canAdd) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      _issueSaved = false;
      _outputs.add(_OutputDraft());
    });
  }

  Widget _addRollButton() {
    final decoration = Theme.of(context).inputDecorationTheme;
    final border = decoration.enabledBorder ?? decoration.border;
    return FilledButton(
        onPressed: _locked ? null : _addRoll,
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
                borderRadius: border is OutlineInputBorder
                    ? border.borderRadius
                    : BorderRadius.circular(16))),
        child: const UrduAwareText('+ rulon'));
  }

  Widget _widthSummary() {
    final plan = _widthPlan;
    final remaining = plan.remaining;
    if (_source!.cuttingOrders.isNotEmpty) {
      return Text('Asl rulon eni: ${rawSplitDisplay(_source!.widthMm)} mm');
    }
    final text = !plan.valid ||
            _outputs.every((o) => o.width.text.trim().isEmpty)
        ? 'Ko‘pi bilan ${plan.maxRolls} ta rulon · eng kam eni 355 mm'
        : remaining == BigInt.zero
            ? 'En to‘liq taqsimlandi'
            : remaining < rawSplitMinimumWidth
                ? 'Qolgan ${rawSplitDisplay(rawSplitDecimal(remaining))} mm — atxot'
                : 'Qolgan ${rawSplitDisplay(rawSplitDecimal(remaining))} mm — yana rulon kiriting';
    return Text(text);
  }

  String? get _wasteWidthLabel {
    if (_source == null) return null;
    final plan = _widthPlan;
    if (!plan.valid || !plan.complete) return null;
    final remaining = plan.remaining;
    if (remaining < rawSplitMinimumWidth && plan.canFitRoll) {
      return 'Qolgan ${rawSplitDisplay(rawSplitDecimal(remaining))} mm dan buyurtma uchun rulon bichish mumkin';
    }
    return remaining >= rawSplitMinimumWidth
        ? 'Yana rulon kerak: ${rawSplitDisplay(rawSplitDecimal(remaining))} mm'
        : 'Atxotga ketadi: ${rawSplitDisplay(rawSplitDecimal(remaining))} mm';
  }

  Widget _number(TextEditingController c, String label,
      {VoidCallback? onDone, String? error, bool readOnly = false}) {
    final inputTheme = Theme.of(context).inputDecorationTheme;
    final errorBorder = inputTheme.errorBorder ??
        OutlineInputBorder(
            borderSide: BorderSide(color: Theme.of(context).colorScheme.error));
    return TextField(
        key: ObjectKey(c),
        controller: c,
        readOnly: readOnly,
        enabled: !_locked,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
            labelText: label,
            enabledBorder: error == null ? null : errorBorder,
            focusedBorder: error == null
                ? null
                : inputTheme.focusedErrorBorder ?? errorBorder),
        onSubmitted: onDone == null ? null : (_) => onDone(),
        onChanged: (_) => setState(() {
              _issueSaved = false;
              _issueError = null;
            }));
  }

  Widget _guidedInstructions(RawSplitGuide guide) {
    final cut = guide.cut;
    if (guide.ready && cut != null) {
      return RawSplitCutPlanCard(cut: cut, apparatusName: guide.apparatusName);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cut != null)
          Text(
            '${cut.stage == 'large' ? 'Katta Rezka' : 'Kichik Rezka'}'
            '${guide.apparatusName == null ? '' : ' · ${guide.apparatusName}'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (guide.message case final message?) Text(message),
      ],
    );
  }

  Future<void> _chooseWarehouse() async {
    final snapshot = _snapshot;
    if (_locked || snapshot == null) return;
    final warehouse = await pickPreparationWorkerWarehouse(
      context,
      warehouses: snapshot.warehouses,
      selected: _selectedWarehouse,
      nameOf: (name) => name,
    );
    if (!_current || warehouse == null ||
        _snapshot?.warehouses.contains(warehouse) != true) {
      return;
    }
    setState(() => _selectedWarehouse = warehouse);
    if (snapshot.supportsDelta) await _reload();
  }

  Future<void> _openWorkerRoll(RawSplitRoll? expected) async {
    if (_locked || _validating) return;
    final barcode = expected?.barcode ?? await showRawMaterialScanDialog(context);
    if (!mounted || _locked || barcode == null || barcode.isEmpty) return;
    if (MobileApi.instance.rawSplitScope() != _scope) return;
    await showWorkerOrderDetailSheet<void>(
      context: context,
      builder: (_) => RawMaterialSplitScreen._worker((
        barcode: barcode,
        expected: expected,
        metalayzer: _metal,
        queue: _sheetQueue,
        committed: _committed,
        refresh: () async { if (_current) await _reload(); },
        printer: _printer,
        wifi: _wifiPrinter,
        rememberPrinter: (printer, wifi) {
          if (!mounted) return;
          setState(() {
            _printer = printer;
            _wifiPrinter = wifi;
          });
        },
      ), widget.liveEventsLoader),
    );
    if (!_current) return;
    // A live queue already owns the new revision. Only unresolved local
    // commands need the retry form when leaving the sheet.
    if (_snapshot?.supportsDelta == true && _live.connection.subscribed) {
      if (_metal) return;
      try {
        if (await MobileApi.instance.rawSplitPending() == null &&
            await MobileApi.instance.rawSplitIssuePending() == null) {
          return;
        }
      } catch (_) {
        // The normal reload handles a changed account or unreadable command.
      }
    }
    if (_current) await _reload();
  }

  Future<void> _scanWorkerRoll(String rawValue) async {
    if (_locked || _scanned || !mounted || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final barcode = rawMaterialBarcodeFromQr(rawValue);
    if (barcode.toLowerCase() != widget._work!.barcode.toLowerCase()) {
      setState(() => _rejected = true);
      return;
    }
    FocusScope.of(context).unfocus();
    _scanned = true;
    await _sourceLookup();
  }

  bool get _queueBlocked =>
      _lastRow?.queueBlocked ?? _source?.queueBlocked ?? false;

  Future<void> _markMetalayzer() async {
    final roll = _source;
    if (_locked || _queueBlocked || !_current || _startedAt == null || _paused || roll == null ||
        roll.material?.isMetalayzer != false) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _checkScope();
      final marked = await MobileApi.instance.preparationMetalayzer(
          roll.barcode, complete: true, revision: roll.revision);
      _checkScope();
      if (marked.stockId != roll.stockId) {
        throw const FormatException('Rulon o‘zgargan. Navbatni yangilang.');
      }
      setState(() {
        _source = RawSplitRoll.metalayzer(marked);
        _startedAt = null;
      });
      widget._work!.committed(roll, null, null);
    } catch (error) {
      if (_current) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_queueDirty) _queueChanged();
      }
    }
  }

  Future<void> _startWorkerRoll() async {
    final roll = _source;
    if (_locked || _queueBlocked || (!_paused && (!_scanned || _startedAt != null)) || roll == null ||
        (_metal ? roll.material?.isMetalayzer != false || roll.revision == null : roll.guide?.ready != true)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _checkScope();
      final started = await MobileApi.instance.rawSplitStart(roll, _cut);
      _checkScope();
      widget._work?.committed(roll, started, null);
      setState(() {
        _startedAt = started;
        _mayCancel = !_paused;
        _paused = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_queueDirty) _queueChanged();
      }
    }
  }

  void _measureRoll({required bool detach}) {
    setState(() {
      _finishing = true;
      _detach = detach;
      _error = null;
      if (detach) {
        for (final output in _outputs) {
          output.length.clear();
        }
      }
    });
  }

  Widget _workerAction() {
    final started = _startedAt != null;
    if (_queueBlocked && (!started || _paused)) {
      return const Text('Avval navbat boshidagi rulonni tugating.');
    }
    if (!started && !_scanned) {
      return ProductionQuickScannerPanel(
        statusText: _rejected
            ? 'QR kod tanlangan rulonga mos emas.'
            : context.l10n.productionText('worker.material.scanner.title'),
        feedback: _rejected ? ProductionQuickScanFeedback.rejected : null,
        onCodeDetected: _scanWorkerRoll,
      );
    }
    if (_metal && started && !_paused) {
      return WorkerOrderActionRow(
        first: WorkerSheetActionButton(
          label: context.l10n.productionText('worker.action.complete'),
          icon: Icons.check_circle_outline,
          primary: true,
          style: workerOrderActionStyle,
          onPressed: _locked ? null : _markMetalayzer,
        ),
      );
    }
    if (_paused) {
      return workerResumeAction(context, onResume: _locked ? null : _startWorkerRoll);
    }
    if (started) {
      return workerRollActions(
        context,
        onPause: _locked ? null : () => _measureRoll(detach: true),
        onComplete: _locked ? null : () => _measureRoll(detach: false),
      );
    }
    return WorkerOrderActionRow(
      first: WorkerSheetActionButton(
        label: context.l10n.productionText('worker.action.start'),
        icon: Icons.play_arrow_rounded,
        primary: true,
        style: workerOrderActionStyle,
        onPressed: _locked ? null : _startWorkerRoll,
      ),
    );
  }

  Widget _workerSheet() {
    final work = widget._work!;
    final roll = _source ?? (work.metalayzer ? null : work.expected);
    final guide = _source?.guide;
    final cut = _cut;
    final showAction = _pending == null && cut != null && !_finishing;
    final showRollActions = _startedAt != null && !_paused;
    final planned = guide?.masterPlanned == true;
    final showMode = showAction && (_paused || (_scanned && _startedAt == null)) &&
        cut.mode != null && (planned || guide?.alternative != null);
    final length = roll?.lengthM?.trim() ?? '';
    final error = _error == null
        ? null
        : Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error));
    return PopScope(
      canPop: !_busy,
      child: WorkerOrderDetailList(
        key: ValueKey((_scanned, _paused, _finishing)),
        respectKeyboard: true,
        children: [
          IgnorePointer(
            ignoring: _busy,
            child: WorkerOrderDetailHeader(
              title: roll?.labelName ?? work.barcode,
              subtitle: roll?.barcode,
            ),
          ),
          if (_busy || (_watchScan && _snapshot == null && error == null))
            const LinearProgressIndicator(),
          if (error != null && (!_finishing || cut == null || _pending != null))
            error,
          ..._retryFields(),
          if (_saved != null && _printQueue.isNotEmpty && !_busy)
            FilledButton.icon(
              onPressed: _retryWorkerPrint,
              icon: const Icon(Icons.print_outlined),
              label: const Text('Chop etishni davom ettirish'),
            ),
          if (showMode) ...[
            WorkerOrderDetailCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                key: const ValueKey('rezka-direct-switch'),
                title: Text(rezkaModeLabel('direct')),
                value: cut.mode == 'direct' || cut.mode == 'small',
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (cut.mode == 'halves')
                      Text(rezkaModeLabel('halves'))
                    else if (!planned)
                      Text('${cut.outputs.length} ta rulon'),
                    if (planned)
                      const Row(
                        children: [
                          Icon(Icons.lock_outline_rounded, size: 15),
                          SizedBox(width: 4),
                          Flexible(child: Text('Master tomonidan belgilangan')),
                        ],
                      ),
                  ],
                ),
                onChanged: planned || _locked
                    ? null
                    : (direct) {
                        final mode = direct ? 'direct' : 'halves';
                        final next = guide!.cut?.mode == mode
                            ? guide.cut
                            : guide.alternative;
                        if (_locked || next?.mode != mode) return;
                        setState(() => _setCut(_source!, next));
                      },
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (showAction && !showRollActions) ...[
            _workerAction(),
            const SizedBox(height: 10),
          ],
          if (roll != null)
            WorkerOrderDetailCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DetailInfoRow(
                    label: 'Ombor',
                    labelWidth: 56,
                    padding: const EdgeInsets.only(bottom: 4),
                    value: roll.warehouse,
                  ),
                  if (roll.material case final material?) ...[
                    DetailInfoRow(
                      label: 'Miqdor',
                      labelWidth: 56,
                      padding: const EdgeInsets.only(bottom: 4),
                      value: formatQuantityWithUnit(material.qty, material.uom,
                          decimalPlaces: 6, trimTrailingZeros: true),
                    ),
                    DetailInfoRow(
                      label: 'Holat',
                      labelWidth: 56,
                      value: material.isMetalayzer ? 'Metalayzer bo‘ldi' : _paused ? 'Pauzada' : _startedAt != null ? 'Jarayonda' : 'Metalayzer bo‘lmagan',
                    ),
                  ],
                  if (planned && !showMode && cut?.mode != null)
                    DetailInfoRow(
                      label: 'Master tanlovi',
                      padding: const EdgeInsets.only(bottom: 4),
                      value: rezkaModeLabel(cut!.mode!),
                    ),
                  if (roll.material == null) Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      Text(
                        [
                          if (_paused) 'Qoldiq',
                          '${rawSplitDisplay(roll.kg)} kg',
                          if (length.isNotEmpty) '${rawSplitDisplay(length)} m',
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (cut != null)
                        Text(
                          '${cut.outputs.expand((o) => o.lanes).length} ta kadr · '
                          '${cut.outputs.length} ta rulon',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  if (cut == null) ...rawSplitOverrunNotes(roll.overruns),
                  if (cut != null) ...[
                    const Divider(height: 16),
                    RawSplitCutPlan(
                      cut: cut,
                      apparatusName: guide?.apparatusName,
                      showLaneDetails: !_finishing,
                      orderTitles: {
                        for (final order in roll.cuttingOrders)
                          order.code: order.title,
                      },
                    ),
                  ],
                ],
              ),
            ),
          if (roll != null && _source != null && !_finishing && !_issueSaved &&
              roll.revision != null && (_cut?.apparatusId ?? roll.wire['apparatus_id']) != null &&
              ((showRollActions && (_mayCancel || roll.wire['can_cancel_start'] == true)) ||
                  roll.material?.isMetalayzer == true)) ...[
            const SizedBox(height: 10),
            PreparationCorrection(
              apparatus: _cut?.apparatusId ?? roll.wire['apparatus_id'] as String,
              workId: roll.stockId, occurrence: roll.revision!,
              identity: '${roll.labelName} · ${roll.barcode}',
              cancelStart: roll.material?.isMetalayzer != true,
              enabled: !_locked,
              explanation: 'Metalayzer belgisi olib tashlanadi. Rulon pauzaga qaytadi, vazn va metraj saqlanadi.',
              onChanged: work.refresh,
            ),
          ],
          if ((showAction && showRollActions) || _source?.material?.isMetalayzer == false) ...[
            const SizedBox(height: 10),
            _workerAction(),
          ],
          if (cut != null && _finishing && _pending == null) ...[
            const SizedBox(height: 8),
            WorkerOrderDetailCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._printerFields(),
                  ..._measurementFields(),
                  if (error != null) error,
                ],
              ),
            ),
          ] else if (!_metal && cut == null && !_busy && error == null && _saved == null)
            Text(guide?.message ?? 'Kesim rejasi olinmadi. Qayta urinib ko‘ring.'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget._work != null) return _workerSheet();
    final label = widget.apparatusLabel == null ? null :
        _snapshot?.apparatusName ?? PreparationWorkerApparatus.fromJson(_snapshot?.apparatus)?.label ?? widget.apparatusLabel;
    if (label == null) return _form();
    if (_pending == null && _pendingIssue == null) {
      return RawSplitWorkerQueue(
        apparatusLabel: label,
        snapshot: _snapshot,
        selectedWarehouse: _selectedWarehouse,
        onChooseWarehouse: _chooseWarehouse,
        busy: _busy,
        error: _loadError ?? _error,
        onRefresh: () {
          setState(() => _error = null);
          return _reload();
        },
        onOpenRoll: _openWorkerRoll,
        onWindow: _changeWindow,
        limit: _limit,
        printerAction: _printerAction(),
        metalayzer: _metal,
      );
    }
    return _form();
  }

  Widget _printerAction() => IconButton(
        tooltip: 'Printer tanlash',
        onPressed: _busy ? null : _selectPrinter,
        icon: DevicePickerIcon(attention: _printer == null),
      );

  Widget _form() => AppShell(
        title: widget.apparatusLabel ?? 'Rezka',
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        contentPadding: EdgeInsets.zero,
        appBarBottomLoading: _busy,
        preferDrawerLeading: widget.apparatusLabel != null,
        drawer: const RawMaterialSplitDrawer(),
        bottom: const RawMaterialSplitDock(),
        actions: [
          if (widget.apparatusLabel == null) const WasteOperatorAction(),
          IconButton(
              tooltip: 'Rezka tarixi',
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context)
                      .pushNamed(AppRoutes.rawMaterialSplitHistory),
              icon: const Icon(Icons.history_rounded)),
          _printerAction(),
        ],
        child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            children: [
              if (_error != null) ...[
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 16),
              ],
              ..._retryFields(),
              if (_pendingIssue != null) ...[
                const UrduAwareText(
                    'Oldingi muammo qaydi natijasini tekshiring.'),
                if (_issueError != null)
                  Text(_issueError!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                OutlinedButton(
                    onPressed: _busy ? null : () => _saveIssue(retry: true),
                    child: const UrduAwareText('Muammo qaydini tekshirish')),
                const SizedBox(height: 24),
              ],
              if (_loadError case final message?) ...[
                UrduAwareText(message,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _busy ? null : _reload,
                    child: const UrduAwareText('Qayta urinish'),
                  ),
                ),
              ] else if (widget.apparatusLabel == null)
                UrduAwareText(
                    _snapshot == null
                        ? 'Omborlar yuklanmoqda'
                        : _snapshot!.warehouses.isEmpty
                            ? 'Ombor biriktirilmagan'
                            : 'Ombor: ${_snapshot!.warehouses.join(', ')}',
                    style: Theme.of(context).textTheme.bodySmall),
              if (widget.apparatusLabel == null) ...[
              const SizedBox(height: 16),
              TextField(
                  controller: _barcode,
                  enabled: !_locked,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                      labelText: 'Rulon QR / shtrix-kodi',
                      suffixIcon: IconButton(
                          tooltip: 'Rulonni topish',
                          onPressed: _locked ? null : () => _sourceLookup(),
                          icon: const Icon(Icons.arrow_forward_rounded))),
                  onSubmitted: (_) => _sourceLookup()),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                  onPressed: _locked ? null : () => _sourceLookup(scan: true),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const UrduAwareText('Skanerlash')),
              ],
              ..._printerFields(),
              if (_source case final source?) ...[
                const Divider(height: 32),
                Text(
                    source.guide == null
                        ? source.itemName
                        : '${source.itemName} · ${rawSplitDisplay(source.widthMm)} mm',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                UrduAwareText([
                  '${rawSplitDisplay(source.kg)} kg',
                  if (source.guide == null)
                    '${rawSplitDisplay(source.widthMm)} mm',
                  '${rawSplitDisplay(source.micron)} mkm',
                  if (source.lengthM case final length?
                      when length.trim().isNotEmpty)
                    '${rawSplitDisplay(length)} m',
                ].join(' · ')),
                UrduAwareText('Ombor: ${source.warehouse}',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                if (source.guide case final guide?)
                  _guidedInstructions(guide)
                else
                  _widthSummary(),
              ],
              ..._measurementFields(),
            ]),
      );

  List<Widget> _retryFields() => [
    if (_pending != null) ...[
      const UrduAwareText('Oldingi saqlash natijasini tekshiring.'),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: _busy ? null : () => _save(retry: true),
          child: const UrduAwareText('Tekshirish va chop etish')),
      const SizedBox(height: 24),
    ],
  ];

  List<Widget> _printerFields() => [
    if (_printer != null) ...[
      const SizedBox(height: 16),
      PrinterSelectionRow(
        label: _printer!.transport.apiValue,
        showWifiSelector: !_printer!.transport.isLocal,
        wifiPrinter: _wifiPrinter,
        onWifiChanged: _busy
            ? null
            : (value) {
              setState(() => _wifiPrinter = value);
              widget._work?.rememberPrinter(_printer!, value);
            },
      ),
    ],
  ];

  List<Widget> _measurementFields() => [
    if (_source != null && (_source!.guide?.ready ?? true)) ...[
      SizedBox(height: _source!.guide == null ? 8 : 16),
      for (var i = 0; i < _outputs.length; i++) ...[
        Row(children: [
          Expanded(
              child: UrduAwareText('${i + 1}-rulon',
                  style: Theme.of(context).textTheme.titleSmall)),
          if (_source!.guide == null) IconButton(
              tooltip: 'Rulonni olib tashlash',
              onPressed: _locked || _outputs.length <= 1
                  ? null
                  : () {
                      setState(() {
                        _outputs.removeAt(i).dispose();
                        _issueSaved = false;
                      });
                    },
              icon: const Icon(Icons.close))
        ]),
        if (_cut case final cut?)
          Text(rawSplitLaneSummary(cut.outputs[i].lanes),
              style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        if (_source!.guide == null && _source!.cuttingOrders.isNotEmpty) ...[
          PreparationCuttingOrderPicker(
            key: ObjectKey(_outputs[i]),
            orders: _source!.cuttingOrders,
            value: _outputs[i].orderId,
            unassignedLabel: 'Ombor uchun',
            onChanged: _locked ? null : (id) => setState(() {
              _outputs[i].orderId = id;
              final order = _source!.cuttingOrders.where((o) => o.id == id).firstOrNull;
              if (order != null) _outputs[i].width.text = formatRawQuantity(order.width);
              _issueSaved = false;
            }),
          ),
          const SizedBox(height: 8),
        ],
        if (widget._work != null) ...[
          _number(_outputs[i].width, 'Eni (mm)', readOnly: true),
          const SizedBox(height: 10),
          ...workerRezkaFrameFields(
            context,
            index: i,
            frame: _outputs[i],
            fieldsEnabled: !_locked,
            requiredField: true,
            showBobina: true,
            allowZeroBobina: true,
            netIncludesBobina: false,
            showDiameter: _source!.diameterEnabled,
            onChanged: (_) => setState(() => _error = null),
          ),
        ] else ...[
          Row(children: [
            Expanded(
                child: _number(_outputs[i].width, 'Eni (mm)',
                    readOnly: _source!.guide != null,
                    onDone: _source!.guide == null ? _confirmWidth : null,
                    error: _source!.guide == null ? _widthPlan.errors[i] : null)),
            const SizedBox(width: 12),
            Expanded(
              child: _source!.guide == null
                  ? _number(_outputs[i].gross, 'Og‘irlik (kg)')
                  : _number(_outputs[i].length, 'Metraj (m)'),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _number(_outputs[i].bobina, 'Babina (kg)')),
            const SizedBox(width: 12),
            Expanded(
              child: _source!.guide == null
                  ? _number(_outputs[i].length, 'Metraj (m)')
                  : _number(_outputs[i].gross, 'Og‘irlik (kg)'),
            ),
          ]),
        ],
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(_outputs[i].netLabel,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall))),
                const SizedBox(width: 12),
                Expanded(
                    child:
                        _source!.guide == null &&
                                i == _outputs.length - 1 && _widthPlan.canAdd
                            ? _addRollButton()
                            : const SizedBox.shrink()),
              ]),
        ),
        const SizedBox(height: 20),
      ],
      const Divider(height: 32),
      if (!_detach) _number(_waste, 'Atxot (kg) *'),
      const SizedBox(height: 16),
      if (_source!.guide == null) _issueForm(),
      if (_source!.guide == null)
      for (var i = 0; i < _outputs.length; i++)
        if (_widthPlan.errors[i] != null) ...[
          UrduAwareText('${i + 1}-rulon: ${_widthPlan.errors[i]}',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 8),
        ],
      Text(_balance),
      const SizedBox(height: 20),
      if (_source!.guide == null && _wasteWidthLabel != null) ...[
        Align(
            alignment: Alignment.center,
            child: Text(_wasteWidthLabel!,
                style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(height: 8),
      ],
      if (_source!.guide != null)
        Material(
          type: MaterialType.transparency,
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Apparat va kadrlar mos. Kesim va o‘lchovlarni tasdiqlayman.'),
            value: _confirmedGuidedCut,
            onChanged: _locked ? null : (value) {
              setState(() => _confirmedGuidedCut = value == true);
            },
          ),
        ),
      FilledButton.icon(
          onPressed: _locked || (_source!.guide != null && !_confirmedGuidedCut) ? null : () => _save(),
          icon: const Icon(Icons.print_outlined),
          label: const UrduAwareText('Saqlash va chop etish')),
    ],
  ];
}

class _WasteInputError implements Exception {}
