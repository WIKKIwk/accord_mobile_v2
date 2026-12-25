import '../../waste/presentation/waste_operator_screen.dart';
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/urdu_aware_text.dart';
import '../../../core/navigation/app_root_navigation.dart';
import '../../../core/print_service.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/presentation/progress_printer_picker.dart';
import '../../../core/widgets/scanner/raw_material_scan_dialog.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/lists/catalog_list_row.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import 'widgets/rezka_mode_options.dart';
import '../../shared/models/app_models.dart' show UserRole, AdminUserListEntry;
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/lists/menu_action_row.dart';
import '../../management/presentation/director_menu.dart';
import '../../management/presentation/widgets/director_dock.dart';
import '../models/preparation_models.dart';
import 'material_paddon_details_sheet.dart';
import 'material_paddon_receipt_dialog.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_journal_cut_card.dart';
import 'preparation_production_paddon_picker.dart';

part 'director_preparation.dart';
part 'preparation_production_notes.dart';
part 'preparation_production_sync.dart';

class PreparationProductionScreen extends StatefulWidget {
  const PreparationProductionScreen({Key? key})
      : this._(key: key, showPaddons: false);

  const PreparationProductionScreen.paddons({Key? key})
      : this._(key: key, showPaddons: true);

  const PreparationProductionScreen._({super.key, required this.showPaddons})
      : materialPaddonsOnly = false,
        paddonsTabActive = true,
        paddonsRevision = 0,
        paddonsSearchController = null,
        onPaddonsChanged = null;

  const PreparationProductionScreen.materialPaddonsTab({
    super.key,
    required this.paddonsTabActive,
    required this.paddonsRevision,
    required TextEditingController this.paddonsSearchController,
    required this.onPaddonsChanged,
  })  : showPaddons = true,
        materialPaddonsOnly = true;

  final bool showPaddons;

  final bool materialPaddonsOnly;
  final bool paddonsTabActive;
  final int paddonsRevision;
  final TextEditingController? paddonsSearchController;
  final VoidCallback? onPaddonsChanged;
  @override
  State<PreparationProductionScreen> createState() =>
      PreparationProductionScreenState();
}

class PreparationProductionOrderScreen extends StatefulWidget {
  const PreparationProductionOrderScreen({super.key, required this.orderId, this.masterRef});
  final String? masterRef;
  final String orderId;
  @override
  State<PreparationProductionOrderScreen> createState() =>
      _ProductionOrderState();
}

class PreparationProductionBatchScreen extends StatefulWidget {
  const PreparationProductionBatchScreen({super.key, required this.batchId, this.masterRef});
  final String? masterRef;
  final String batchId;
  @override
  State<PreparationProductionBatchScreen> createState() =>
      _ProductionBatchState();
}

class PreparationJournalPage<T> {
  const PreparationJournalPage(this.page, this.items);
  final PreparationProductionPage page;
  final List<T> items;
}

/// Paged reads shared by the journal lists and detail screens.
abstract class _JournalState<W extends StatefulWidget, T> extends State<W>
    with WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  Timer? _timer;
  int _epoch = 0;
  int _loadedPages = 0;
  bool _busy = false, _queued = false, _valid = true, loading = true;
  bool hasMore = false;
  int? nextOffset;
  String? error;
  List<T> items = [];
  AppLifecycleState? _lifecycle;

  bool _scanningPaddon = false;

  FabMenuAction _paddonScanAction({VoidCallback? onChanged}) =>
      FabMenuAction(
        title: 'Paddon QR skaneri',
        icon: Icons.qr_code_scanner_rounded,
        onTap: () => _scanPaddon(onChanged: onChanged),
      );

  List<FabMenuAction> get _ordinaryJournalActions => [
    if (currentAccount &&
        AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri &&
        AppSession.instance.operationalCan('preparation.access'))
      _paddonScanAction(),
  ];

  Future<void> _scanPaddon({VoidCallback? onChanged}) async {
    if (_scanningPaddon || !currentAccount) return;
    _scanningPaddon = true;
    try {
      final scanned = await showRawMaterialScanDialog(
        context,
        title: 'Paddon QR skaneri',
        manualLabel: 'Paddon kodi',
      );
      if (!mounted || !currentAccount || scanned == null) {
        return;
      }
      final code = materialPaddonCodeFromQr(scanned);
      if (code == null) {
        throw const FormatException(
          'Xomashyo paddonining QR kodini skanerlang',
        );
      }
      final paddon = await MobileApi.instance.materialPaddonByCode(code);
      if (!mounted || !currentAccount) return;
      if (paddon == null) {
        throw const FormatException(
          'Paddon topilmadi yoki sizga biriktirilmagan',
        );
      }
      if (ModalRoute.isCurrentOf(context) == false) return;
      await showMaterialPaddonDetails(
        context,
        paddon,
        onChanged: onChanged ?? () {},
      );
    } catch (error) {
      if (!mounted || !currentAccount) return;
      final message = switch (error) {
        MobileApiException() => error.message,
        FormatException() => error.message,
        _ => 'Paddonni yuklab bo‘lmadi',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: UrduAwareText(message)));
    } finally {
      _scanningPaddon = false;
    }
  }

  Future<PreparationJournalPage<T>> request(int offset);
  String identity(T item);
  void received(PreparationProductionPage page) {}
  void clearSummary() {}

  bool get _pollPages => true;
  bool get _userReadBusy => _busy;
  bool get currentAccount => _valid && _scope == currentSessionReadScope();
  bool get canRefresh =>
      mounted &&
      currentAccount &&
      (_lifecycle == null || _lifecycle == AppLifecycleState.resumed) &&
      ModalRoute.of(context)?.isCurrent != false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = WidgetsBinding.instance.lifecycleState;
    AppSession.instance.revision.addListener(_sessionChanged);
    unawaited(load());
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_pollPages && canRefresh && !_busy) unawaited(load(silent: true));
    });
  }

  void _sessionChanged() {
    if (!mounted || currentAccount) return;
    _valid = false;
    _epoch++;
    _queued = false;
    _timer?.cancel();
    setState(() {
      items = [];
      clearSummary();
      hasMore = false;
      loading = false;
      error = 'Akkaunt o‘zgargan. Sahifani qayta oching';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasPaused =
        _lifecycle != null && _lifecycle != AppLifecycleState.resumed;
    _lifecycle = state;
    if (_pollPages &&
        wasPaused &&
        state == AppLifecycleState.resumed &&
        canRefresh &&
        !_busy) {
      unawaited(load(silent: true));
    }
  }

  Future<void> load({bool append = false, bool silent = false}) async {
    if (!mounted || !currentAccount) return;
    if (_busy) {
      if (!silent && !append) {
        _epoch++;
        _queued = true;
      }
      return;
    }
    final offset = append ? nextOffset : 0;
    if (offset == null) return;
    final epoch = ++_epoch;
    _busy = true;
    if (!silent) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      // Refresh exactly the window the user opened, rather than replacing a
      // paged journal with its first page every time the timer fires.
      final refreshPages =
          silent && !append && _loadedPages > 0 ? _loadedPages : 1;
      final refreshed = <T>[];
      var readOffset = offset;
      var readPages = 0;
      late PreparationJournalPage<T> result;
      while (readPages < refreshPages) {
        result = await request(readOffset);
        if (!mounted || !currentAccount || epoch != _epoch) return;
        if (result.page.hasMore &&
            (result.page.nextOffset ?? 0) <= readOffset) {
          throw const FormatException('Keyingi sahifa ma’lumoti noto‘g‘ri');
        }
        refreshed.addAll(result.items);
        readPages++;
        if (!result.page.hasMore) break;
        readOffset = result.page.nextOffset!;
      }
      setState(() {
        final merged = <String, T>{
          if (append)
            for (final item in items) identity(item): item,
          for (final item in refreshed) identity(item): item,
        };
        items = merged.values.toList(growable: false);
        _loadedPages = append ? _loadedPages + readPages : readPages;
        hasMore = result.page.hasMore;
        nextOffset = result.page.nextOffset;
        error = null;
        received(result.page);
      });
    } catch (failure) {
      if (mounted && currentAccount && epoch == _epoch) {
        setState(() => error = failure is MobileApiException
            ? failure.message
            : 'Ma’lumotlarni yuklab bo‘lmadi. Qayta urinib ko‘ring');
      }
    } finally {
      _busy = false;
      if (mounted && currentAccount) {
        if (epoch == _epoch) setState(() => loading = false);
        if (_queued) {
          _queued = false;
          unawaited(load());
        }
      }
    }
  }

  Widget _selectionBar(int count, List<FabMenuAction> actions) => Material(
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Row(
      children: [
        IconButton(
          tooltip: actions.last.title,
          icon: Icon(actions.last.icon),
          onPressed: actions.last.onTap,
        ),
        Text('$count ta', style: Theme.of(context).textTheme.labelLarge),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final action in actions.take(actions.length - 1))
                  Tooltip(
                    message: action.title,
                    child: TextButton(
                      onPressed: action.enabled ? action.onTap : null,
                      child: Text(switch (action.icon) {
                        Icons.edit_note_rounded => 'Eslatma',
                        Icons.content_cut_rounded => 'Rezka',
                        Icons.inventory_2_outlined => 'Paddon',
                        _ => action.title,
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget journal({
    List<Widget> children = const [],
    IndexedWidgetBuilder? rowBuilder,
    int? rowCount,
    Key? scrollKey,
    bool active = true,
    required String empty,
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(8, 8, 8, 136),
  }) {
    final count = rowCount ?? items.length;
    final leading = <Widget>[
      if (active && loading && count == 0)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: AppLoadingIndicator())),
      if (active && loading && count > 0) const LinearProgressIndicator(),
      if (active && error != null)
        Card.filled(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              UrduAwareText(error!),
              if (currentAccount)
                TextButton(
                  key: const ValueKey('production-retry'),
                  onPressed: _userReadBusy ? null : () => load(),
                  child: const UrduAwareText('Qayta urinish'),
                ),
            ]),
          ),
        ),
    ];
    final trailing = <Widget>[
      if (active && !loading && error == null && count == 0)
        Padding(padding: const EdgeInsets.all(24), child: UrduAwareText(empty)),
      if (active && hasMore && currentAccount)
        Padding(
          padding: const EdgeInsets.all(12),
          child: OutlinedButton(
            key: const ValueKey('production-load-more'),
            onPressed: _userReadBusy ? null : () => load(append: true),
            child: const UrduAwareText('Yana yuklash'),
          ),
        ),
    ];
    return AppRefreshIndicator(
      onRefresh: load,
      allowRefreshOnShortContent: true,
      notificationPredicate: (notification) =>
          active && defaultScrollNotificationPredicate(notification),
      child: CustomScrollView(
        key: scrollKey,
        physics: const TopRefreshScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: padding,
            sliver: SliverMainAxisGroup(slivers: [
              SliverList.list(children: [...leading, ...children]),
              if (rowBuilder != null)
                SliverList.builder(
                    itemCount: count, itemBuilder: rowBuilder),
              SliverList.list(children: trailing),
            ]),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _epoch++;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    AppSession.instance.revision.removeListener(_sessionChanged);
    super.dispose();
  }
}

enum _ProductionView { orders, batches, rolls, paddons }

class PreparationProductionScreenState
    extends _JournalState<PreparationProductionScreen, PreparationProductionRow>
    with
        SingleTickerProviderStateMixin,
        AutomaticKeepAliveClientMixin<PreparationProductionScreen>,
        _ProductionRollNotes<PreparationProductionScreen,
            PreparationProductionRow>,
        _ProductionJournalSync {
  late final _search =
      widget.paddonsSearchController ?? TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _searchDebounce;
  String _query = '', _status = 'all';
  String _paddonStatus = 'all';
  final _selectedBatches = <String, _ProductionNoteTarget>{};
  bool _statusExpanded = false;
  late _ProductionView _view = widget.showPaddons
      ? _ProductionView.paddons
      : _journalViews.first;
  bool get _showPaddons => _view == _ProductionView.paddons;
  @override
  _JournalFilter get _journalFilter => _filterFor(_view);

  _JournalFilter _filterFor(_ProductionView view) => (
        view: view,
        query: _query,
        status: view == _ProductionView.paddons ? _paddonStatus : _status,
      );

  static const _journalViews = [
    _ProductionView.orders,
    _ProductionView.batches,
    _ProductionView.rolls,
  ];
  late final _tabs = TabController(
    length: _journalViews.length,
    vsync: this,
  )..addListener(_syncViewFromTab);

  void _syncViewFromTab() {
    final view = _journalViews[_tabs.index];
    if (view != _view) _filter(view: view);
  }

  @override
  Future<PreparationJournalPage<PreparationProductionRow>> request(int offset) async {
    final api = MobileApi.instance;
    switch (_view) {
      case _ProductionView.orders:
        final page = await api.preparationProductionOrders(
            query: _query, status: _status, offset: offset);
        return PreparationJournalPage(page, page.orders);
      case _ProductionView.batches:
        final page = await api.preparationProductionBatches(
            query: _query, status: _status, offset: offset);
        return PreparationJournalPage(page, page.batches);
      case _ProductionView.rolls:
        final page = await api.preparationProductionRolls(
            query: _query, status: _status, offset: offset);
        return PreparationJournalPage(page, page.rolls);
      case _ProductionView.paddons:
        final page = await api.materialPaddons(
            query: _query, status: _paddonStatus, offset: offset);
        return PreparationJournalPage(page, page.paddons);
    }
  }

  @override
  String identity(PreparationProductionRow item) => item.journalKey;

  @override
  void clearSummary() {
    super.clearSummary();
    clearRollNotes();
    _selectedBatches.clear();
  }

  @override
  void initState() {
    super.initState();
    widget.paddonsSearchController?.addListener(_scheduleSearch);
  }

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _filter);
  }

  void _filter({_ProductionView? view, String? status}) {
    _searchDebounce?.cancel();
    if (!currentAccount) return;
    final query = String.fromCharCodes(_search.text.trim().runes.take(200));
    final nextView = view ?? _view;
    final activeStatus =
        nextView == _ProductionView.paddons ? _paddonStatus : _status;
    if (nextView == _view &&
        (status ?? activeStatus) == activeStatus &&
        query == _query) {
      return;
    }
    _stopJournalSync();
    _epoch++;
    _queued = false;
    setState(() {
      _view = nextView;
      if (status != null) {
        if (_showPaddons) {
          _paddonStatus = status;
        } else {
          _status = status;
        }
      }
      _query = query;
      _statusExpanded = false;
      _selectedRolls.clear();
      _selectedBatches.clear();
      _restoreJournal(_cachedJournal);
    });
    if (_cachedJournal == null) {
      unawaited(load());
    } else {
      _scheduleJournalWatch();
    }
  }

  @override
  bool get wantKeepAlive => widget.materialPaddonsOnly;

  @override
  bool get canRefresh => widget.paddonsTabActive && super.canRefresh;

  @override
  void didUpdateWidget(covariant PreparationProductionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.materialPaddonsOnly) return;
    if (widget.paddonsTabActive &&
        (!oldWidget.paddonsTabActive ||
            widget.paddonsRevision != oldWidget.paddonsRevision) &&
        currentAccount) {
      unawaited(load(silent: items.isNotEmpty));
    }
  }

  void addMaterialPaddon() {
    if (widget.materialPaddonsOnly &&
        widget.paddonsTabActive &&
        currentAccount &&
        AppSession.instance.operationalCan('gscale.print')) {
      unawaited(_receivePaddon());
    }
  }

  void scanMaterialPaddon() {
    if (widget.materialPaddonsOnly &&
        widget.paddonsTabActive &&
        currentAccount &&
        AppSession.instance.operationalCan('gscale.catalog.read')) {
      unawaited(_scanPaddon(onChanged: _refreshPaddons));
    }
  }

  Future<void> _receivePaddon() async {
    final result = await showMaterialPaddonReceipt(context);
    if (!mounted || !currentAccount || result == null || !_showPaddons) return;
    widget.onPaddonsChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: UrduAwareText(
          'Paddon ${result.code} ${result.empty ? 'ochildi' : 'kirim qilindi'}',
        ),
      ),
    );
    if (_query.isEmpty && _paddonStatus == 'all' && _search.text.isEmpty) {
      await load();
    } else {
      _search.clear();
      _filter(status: 'all');
    }
  }

  Future<void> _openPaddon(PreparationMaterialPaddon paddon) =>
      showMaterialPaddonDetails(
        context,
        paddon,
        onChanged: _refreshPaddons,
        refreshOnOpen: true,
      );

  void _refreshPaddons() {
    if (mounted && currentAccount && _showPaddons) {
      widget.onPaddonsChanged?.call();
      unawaited(load(silent: true));
    }
  }

  bool _canSelectBatch(PreparationProductionBatch batch) =>
      _view == _ProductionView.batches &&
      currentAccount &&
      AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri &&
      AppSession.instance.operationalCan('preparation.access') &&
      batch.canAttachNote;

  void _toggleBatch(PreparationProductionBatch batch) {
    if (!_canSelectBatch(batch)) return;
    setState(() {
      if (_selectedBatches.containsKey(batch.id)) {
        _selectedBatches.remove(batch.id);
      } else if (_selectedBatches.length < preparationNoteSelectionLimit) {
        _selectedBatches[batch.id] = _batchNoteTarget(batch, batch.note);
      }
    });
  }

  bool _isCurrentBatchSelection(Iterable<String> ids) =>
      mounted &&
      currentAccount &&
      _view == _ProductionView.batches &&
      ids.length == _selectedBatches.length &&
      ids.every(_selectedBatches.containsKey);

  Future<void> _editSelectedBatchNotes() async {
    if (!currentAccount || _selectedBatches.isEmpty) return;
    final targets = Map<String, _ProductionNoteTarget>.of(_selectedBatches);
    for (final batch in items.whereType<PreparationProductionBatch>()) {
      if (targets[batch.id] case final target?) {
        targets[batch.id] =
            _batchNoteTarget(batch, _latestNote(batch.note, target.note));
      }
    }
    bool currentSelection() => _isCurrentBatchSelection(targets.keys);
    final saved = await _editProductionBatchNotes(
      context,
      targets: targets,
      currentAccount: currentSelection,
      refresh: () => unawaited(load()),
    );
    if (saved == null || !currentSelection()) return;
    setState(_selectedBatches.clear);
    unawaited(load(silent: true));
  }

  Future<void> _attachSelectedBatches() async {
    if (!currentAccount || _selectedBatches.isEmpty) return;
    final ids = _selectedBatches.keys.toList(growable: false);
    final result = await showProductionPaddonPicker(
      context,
      batchIds: ids,
      currentAccount: () => _isCurrentBatchSelection(ids),
    );
    if (result != null && _isCurrentBatchSelection(result.batchIds)) {
      setState(_selectedBatches.clear);
    }
  }

  List<FabMenuAction> get _journalFabActions {
    final selectedCount = _selectedBatches.length;
    if (selectedCount == 0) {
      return _selectedRolls.isEmpty ? _paddonActions : _rollFabActions;
    }
    return [
      FabMenuAction(
        title: selectedCount == 1
            ? 'Partiyaga eslatma'
            : '$selectedCount ta partiyaga eslatma',
        icon: Icons.edit_note_rounded,
        onTap: _editSelectedBatchNotes,
      ),
      FabMenuAction(
        title: 'Paddonga biriktirish',
        icon: Icons.inventory_2_outlined,
        onTap: _attachSelectedBatches,
      ),
      FabMenuAction(
        title: 'Tanlovni bekor qilish',
        icon: Icons.close_rounded,
        onTap: () {
          if (mounted && currentAccount) setState(_selectedBatches.clear);
        },
      ),
    ];
  }

  List<FabMenuAction> get _paddonActions => [
    if (_showPaddons &&
        currentAccount &&
        !loading &&
        error == null &&
        AppSession.instance.operationalCan(
          widget.materialPaddonsOnly ? 'gscale.print' : 'preparation.access',
        ))
      FabMenuAction(
        title: 'Paddon qo‘shish',
        icon: Icons.inventory_2_outlined,
        onTap: _receivePaddon,
      ),
    if (currentAccount &&
        AppSession.instance.operationalCan(
          widget.materialPaddonsOnly
              ? 'gscale.catalog.read'
              : 'preparation.access',
        ))
      _paddonScanAction(onChanged: _refreshPaddons),
  ];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    if (widget.paddonsSearchController case final controller?) {
      controller.removeListener(_scheduleSearch);
    } else {
      _search.dispose();
    }
    _searchFocus.dispose();
    if (!widget.showPaddons) {
      _tabs
        ..removeListener(_syncViewFromTab)
        ..dispose();
    }
    super.dispose();
  }

  Widget _journalTab(_ProductionView view) {
    final active = view == _view;
    final rows = active ? items : _journalCache[_filterFor(view)]?.rows ?? const [];
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: journal(
          active: active,
          rowCount: rows.length,
          scrollKey: PageStorageKey(view),
          empty: view == _ProductionView.paddons
              ? 'Xomashyo paddonlari topilmadi.'
              : 'Hali ishlab chiqarish yozuvlari yo‘q.',
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 136),
          rowBuilder: (context, index) {
            final item = rows[index];
            final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(
              index, rows.length,
            );
            final row = switch (item) {
              PreparationProductionOrder() =>
                _productionOrderRow(context, item, slot),
              PreparationProductionBatch() => _productionBatchRow(
                  context,
                  item,
                  slot,
                  showOrder: true,
                  selecting: _selectedBatches.isNotEmpty,
                  selected: _selectedBatches.containsKey(item.id),
                  onLongPress: _canSelectBatch(item) ? () => _toggleBatch(item) : null,
                ),
              PreparationProductionRoll() => rollRow(item, slot, showMaterial: true),
              PreparationMaterialPaddon() =>
                _materialPaddonRow(item, slot, () => _openPaddon(item)),
            };
            return Padding(
              key: ValueKey('${view.name}:${item.journalKey}'),
              padding: const EdgeInsets.only(bottom: M3SegmentedListGeometry.gap),
              child: row,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.materialPaddonsOnly) {
      return _buildJournalContent();
    }
    final pageTitle = widget.showPaddons ? 'Paddonlar' : 'Ishlab chiqarish jurnali';
    return AppShell(
      title: pageTitle,
      subtitle: '',
      nativeTopBar: true,
      actions: const [WasteOperatorAction()],
      automaticallyImplyNativeLeading: false,
      profileActionListenable: _searchFocus,
      showProfileActionResolver: () => !_searchFocus.hasFocus,
      titleWidget: _buildJournalSearch(pageTitle),
      contentPadding: EdgeInsets.zero,
      drawer: PreparationDrawer(
        selectedRouteName: widget.showPaddons
            ? AppRoutes.preparationPaddons
            : AppRoutes.preparationProduction,
      ),
      bottom: PreparationDock(primaryFabActions: _journalFabActions),
      child: _buildJournalContent(),
    );
  }

  Widget _buildJournalSearch(String pageTitle) => IgnorePointer(
      ignoring: !currentAccount,
      child: AppSearchField(
        key: const ValueKey('production-search'),
        pageTitle: pageTitle,
        controller: _search,
        focusNode: _searchFocus,
        hintText: _showPaddons
            ? 'Paddon, partiya yoki xomashyo'
            : 'Nomi, buyurtma yoki QR',
        onChanged: (_) => _scheduleSearch(),
        onClear: () {
          _search.clear();
          _filter();
        },
        onBack: () {
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.pop();
          } else {
            AppRootNavigation.replaceRootRoute(context, AppRoutes.preparation);
          }
        },
      ),
    );

  Widget _buildJournalContent() => Column(
    children: [
      if (!widget.showPaddons)
        IgnorePointer(
          ignoring: !currentAccount,
          child: SurfaceTabBar(
            key: const ValueKey('production-view-tabs'),
            controller: _tabs,
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            tabs: const [
              Tab(
                key: ValueKey('production-view-orders'),
                child: UrduAwareText(
                  'Buyurtma natijalari',
                  textAlign: TextAlign.center,
                ),
              ),
              Tab(
                key: ValueKey('production-view-batches'),
                child: UrduAwareText('Rulon partiyalari', textAlign: TextAlign.center),
              ),
              Tab(
                key: ValueKey('production-view-rolls'),
                child: UrduAwareText('Alohida rulonlar', textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      if (currentAccount && (_selectedBatches.isNotEmpty || _selectedRolls.isNotEmpty))
        _selectionBar(_selectedBatches.length + _selectedRolls.length, _journalFabActions)
      else
        IgnorePointer(
          ignoring: !currentAccount,
          child: ExpandableFilterChip<String>(
            chipKey: ValueKey(_showPaddons
                ? 'paddon-balance-filter'
                : 'production-status-filter'),
            label: _showPaddons ? 'Qoldiq' : 'Holat',
            emptyLabel: 'Barchasi',
            icon: Icons.filter_list_rounded,
            selectedValue: _showPaddons ? _paddonStatus : _status,
            options: _showPaddons
                ? const [
                    FilterChipOption(
                        key: ValueKey('paddon-balance-all'),
                        value: 'all',
                        label: 'Barchasi'),
                    FilterChipOption(
                        key: ValueKey('paddon-balance-available'),
                        value: 'available',
                        label: 'Qoldig‘i bor'),
                    FilterChipOption(
                        key: ValueKey('paddon-balance-empty'),
                        value: 'empty',
                        label: 'Bo‘sh'),
                  ]
                : const [
                    FilterChipOption(
                        key: ValueKey('production-status-all'),
                        value: 'all',
                        label: 'Barchasi'),
                    FilterChipOption(
                        key: ValueKey('production-status-active'),
                        value: 'active',
                        label: 'Davom etmoqda'),
                    FilterChipOption(
                        key: ValueKey('production-status-completed'),
                        value: 'completed',
                        label: 'Yakunlangan'),
                  ],
            expanded: _statusExpanded,
            onToggle: () =>
                setState(() => _statusExpanded = !_statusExpanded),
            onSelect: (status) {
              setState(() => _statusExpanded = false);
              _filter(status: status);
            },
          ),
        ),
      Expanded(
        child: widget.showPaddons
            ? _journalTab(_ProductionView.paddons)
            : TabBarView(
                key: const ValueKey('production-view-pages'),
                controller: _tabs,
                physics: currentAccount
                    ? null
                    : const NeverScrollableScrollPhysics(),
                children: [
                  for (final view in _journalViews) _journalTab(view),
                ],
              ),
      ),
    ],
  );
}

Color _productionHeaderColor(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Color.alphaBlend(
    scheme.primaryContainer.withValues(alpha: 0.6),
    scheme.surfaceContainerLowest,
  );
}

class _ProductionOrderState extends _JournalState<
    PreparationProductionOrderScreen, PreparationProductionBatch> {
  PreparationProductionOrder? _order;
  @override
  Future<PreparationJournalPage<PreparationProductionBatch>> request(int offset) async {
    final page = await MobileApi.instance
        .preparationProductionOrder(widget.orderId, offset: offset, masterRef: widget.masterRef);
    return PreparationJournalPage(page, page.batches);
  }

  @override
  String identity(PreparationProductionBatch item) => item.id;
  @override
  void received(PreparationProductionPage page) =>
      _order = (page as PreparationProductionOrderPage).order;
  @override
  void clearSummary() => _order = null;
  @override
  void didUpdateWidget(PreparationProductionOrderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.masterRef != widget.masterRef || oldWidget.orderId != widget.orderId) {
      items = [];
      _order = null;
      unawaited(load());
    }
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: _order == null
            ? 'Buyurtma ishlab chiqarishi'
            : 'Buyurtma: ${_order!.displayCode}',
        subtitle: '',
        nativeTopBar: true,
        actions: [if (widget.masterRef == null) WasteOperatorAction(orderId: widget.orderId)],
        contentPadding: EdgeInsets.zero,
        bottom: widget.masterRef != null ? null : PreparationDock(primaryFabActions: _ordinaryJournalActions),
        child: journal(
            empty: 'Bu buyurtma bo‘yicha ishlab chiqarish yozuvi yo‘q.',
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 136),
            children: [
              M3SegmentSpacedColumn(children: [
                if (_order case final order?)
                  _JournalListRow(
                    key: const ValueKey('production-order-summary'),
                    slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                        0, items.length + 1),
                    icon: Icons.receipt_long_outlined,
                    backgroundColor: _productionHeaderColor(context),
                    title: order.title,
                    subtitle: [
                      order.customerName,
                      if (order.legacyNote case final note?
                          when note.text.isNotEmpty)
                        'Buyurtma eslatmasi: ${note.text}',
                    ].where((line) => line.isNotEmpty).join('\n'),
                    metrics:
                        '${order.rollCount} ta rulon • ${preparationDisplay(order.netKg)} kg • ${preparationDisplay(order.lengthM)} m',
                  ),
                for (final (index, batch) in items.indexed)
                  if (batch.cutting case final cut?)
                    PreparationJournalCutCard(cut: cut)
                  else
                    _productionBatchRow(
                      context,
                      batch,
                      M3SegmentedListGeometry.standaloneListSlotForIndex(
                          index + (_order == null ? 0 : 1),
                          items.length + (_order == null ? 0 : 1)),
                      masterRef: widget.masterRef,
                    ),
              ]),
            ]),
      );
}

class _ProductionBatchState extends _JournalState<
        PreparationProductionBatchScreen, PreparationProductionRoll>
    with
        _ProductionRollNotes<PreparationProductionBatchScreen,
            PreparationProductionRoll> {
  PreparationProductionBatch? _batch;
  PreparationOutputNote? _savedBatchNote;

  PreparationOutputNote? get _batchNote =>
      _latestNote(_batch?.note, _savedBatchNote);

  @override
  Future<PreparationJournalPage<PreparationProductionRoll>> request(int offset) async {
    final page = await MobileApi.instance
        .preparationProductionBatch(widget.batchId, offset: offset, masterRef: widget.masterRef);
    return PreparationJournalPage(page, page.rolls);
  }

  @override
  String identity(PreparationProductionRoll item) => item.journalKey;
  @override
  void received(PreparationProductionPage page) =>
      _batch = (page as PreparationProductionBatchPage).batch;
  @override
  void clearSummary() {
    _batch = null;
    _savedBatchNote = null;
    clearRollNotes();
  }

  @override
  void didUpdateWidget(PreparationProductionBatchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.masterRef != widget.masterRef || oldWidget.batchId != widget.batchId) {
      items = [];
      clearSummary();
      unawaited(load());
    }
  }

  Future<void> _editBatchNote(PreparationProductionBatch batch) async {
    if (!currentAccount || !batch.canAttachNote || _batch?.id != batch.id) {
      return;
    }
    bool currentBatch() => mounted && currentAccount && _batch?.id == batch.id;
    final saved = await _editProductionBatchNotes(
      context,
      targets: {batch.id: _batchNoteTarget(batch, _batchNote)},
      currentAccount: currentBatch,
      refresh: () => unawaited(load()),
    );
    if (saved == null || !currentBatch()) return;
    setState(() => _savedBatchNote = saved[batch.id]);
    unawaited(load(silent: true));
  }

  @override
  Widget build(BuildContext context) {
    final batch = _batch;
    final note = _batchNote;
    final headerColor = _productionHeaderColor(context);
    final showNote = widget.masterRef != null
        ? note?.text.isNotEmpty == true : batch?.canAttachNote == true;
    final headerCount = batch == null
        ? 0
        : showNote
            ? 3
            : 2;
    final rowCount = items.length + headerCount;
    M3SegmentVerticalSlot slot(int index) =>
        M3SegmentedListGeometry.standaloneListSlotForIndex(index, rowCount);
    return AppShell(
      title: _batch?.displayItem ?? 'Ishlab chiqarish jurnali',
      subtitle: '',
      nativeTopBar: true,
      contentPadding: EdgeInsets.zero,
      bottom: widget.masterRef != null ? null : PreparationDock(
        primaryFabActions: _selectedRolls.isNotEmpty
            ? _rollFabActions
            : [
                if (batch != null &&
                    batch.canAttachNote &&
                    batch.rollCount > 0 &&
                    currentAccount &&
                    AppSession.instance.operationalCan('preparation.access'))
                  FabMenuAction(
                    title: 'Paddonga biriktirish',
                    icon: Icons.inventory_2_outlined,
                    onTap: () => showProductionPaddonPicker(
                      context,
                      batchIds: [batch.id],
                      currentAccount: () =>
                          mounted && currentAccount && _batch?.id == batch.id,
                    ),
                  ),
                ..._ordinaryJournalActions,
              ],
      ),
      child: Column(children: [
        if (currentAccount && _selectedRolls.isNotEmpty)
          _selectionBar(_selectedRolls.length, _rollFabActions),
        Expanded(child: journal(
          empty: 'Hali rulon kirim qilinmagan.',
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 136),
          children: [
            M3SegmentSpacedColumn(children: [
              if (batch != null) ...[
                _JournalListRow(
                  key: const ValueKey('production-batch-summary'),
                  slot: slot(0),
                  icon: Icons.inventory_2_outlined,
                  backgroundColor: headerColor,
                  title: batch.active ? 'Davom etmoqda' : 'Yakunlangan',
                  subtitle:
                      '${batch.warehouse}\nBoshlangan: ${_date(batch.startedAt)}${batch.endedAt.isEmpty ? '' : '\nTugagan: ${_date(batch.endedAt)}'}',
                  metrics:
                      '${batch.rollCount} ta rulon • ${preparationDisplay(batch.netKg)} kg • ${preparationDisplay(batch.lengthM)} m',
                ),
                _ProductionRecipe(
                  key: const ValueKey('production-batch-recipe'),
                  formula: batch.formula,
                  slot: slot(1),
                  backgroundColor: headerColor,
                ),
                if (showNote)
                  _JournalListRow(
                    key: const ValueKey('production-batch-note'),
                    slot: slot(2),
                    icon: Icons.edit_note_rounded,
                    title: note?.text.isNotEmpty == true
                        ? 'Partiya eslatmasi'
                        : 'Partiyaga eslatma',
                    subtitle: note?.text ?? '',
                    metrics: note != null && note.text.isNotEmpty
                        ? _noteAudienceLabel(context, note.audience)
                        : '',
                    onTap: widget.masterRef == null && currentAccount ? () => _editBatchNote(batch) : null,
                  ),
              ],
              for (final (index, roll) in items.indexed)
                rollRow(
                  roll,
                  slot(index + headerCount),
                  batchOrderId: batch?.orderId ?? '',
                  batchNote: note,
                ),
            ]),
          ],
        )),
      ]),
    );
  }
}

String _nonEmpty(String preferred, String fallback, String otherwise) =>
    preferred.isNotEmpty
        ? preferred
        : fallback.isNotEmpty
            ? fallback
            : otherwise;

String _orderLabel(String code, String id, String title) => [
      _nonEmpty(code, id, ''),
      title
    ].where((line) => line.isNotEmpty).join(' • ');

Widget _productionOrderRow(
  BuildContext context,
  PreparationProductionOrder order,
  M3SegmentVerticalSlot slot, {
  String? masterRef,
}) =>
    _JournalListRow(
      key: ValueKey('production-order:${order.id}'),
      slot: slot,
      icon: Icons.receipt_long_outlined,
      title: _orderLabel(order.code, order.id, order.title),
      subtitle: [
        order.customerName,
        '${order.batchCount} ta ishlab chiqarish',
        if (order.activeBatchCount > 0)
          '${order.activeBatchCount} ta davom etmoqda',
        _date(order.lastActivityAt),
      ].where((line) => line.isNotEmpty).join(' • '),
      metrics:
          '${order.rollCount} ta rulon • ${preparationDisplay(order.netKg)} kg • ${preparationDisplay(order.lengthM)} m',
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PreparationProductionOrderScreen(orderId: order.id, masterRef: masterRef),
      )),
    );

Widget _productionBatchRow(
  BuildContext context,
  PreparationProductionBatch batch,
  M3SegmentVerticalSlot slot, {
  String? masterRef,
  bool showOrder = false,
  bool selecting = false,
  bool selected = false,
  VoidCallback? onLongPress,
}) =>
    _JournalListRow(
      key: ValueKey('production-batch:${batch.id}'),
      slot: slot,
      icon: selected
          ? Icons.check_circle_rounded
          : selecting
              ? Icons.radio_button_unchecked_rounded
              : Icons.inventory_2_outlined,
      onLongPress: onLongPress,
      title: batch.displayItem,
      subtitle: [
        if (showOrder && batch.orderId.isNotEmpty)
          _orderLabel(batch.orderCode, batch.orderId, batch.orderTitle),
        if (batch.id.startsWith('receipt:') && batch.batchCode == 'Opening WIP')
          batch.batchCode
        else
          batch.formulaName,
        '${batch.active ? 'Davom etmoqda' : 'Yakunlangan'} • ${batch.warehouse} • ${_date(batch.lastActivityAt)}',
      ].join('\n'),
      metrics:
          '${batch.rollCount} ta rulon • ${preparationDisplay(batch.netKg)} kg • ${preparationDisplay(batch.lengthM)} m',
      onTap: selecting
          ? onLongPress
          : () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => PreparationProductionBatchScreen(batchId: batch.id, masterRef: masterRef),
              )),
    );

Widget _materialPaddonRow(
  PreparationMaterialPaddon paddon,
  M3SegmentVerticalSlot slot,
  VoidCallback onTap,
) => _JournalListRow(
  key: ValueKey('preparation-paddon:${paddon.id}'),
  slot: slot,
  icon: Icons.inventory_2_outlined,
  title: paddon.title,
  titleMaxLines: 2,
  subtitle: paddon.name.isEmpty
      ? paddon.warehouse
      : '${paddon.warehouse} • ${paddon.code}',
  metrics: materialPaddonBalance(paddon),
  onTap: onTap,
);

class _JournalListRow extends StatelessWidget {
  const _JournalListRow({
    super.key,
    required this.slot,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.metrics,
    this.backgroundColor,
    this.iconTint,
    this.titleMaxLines = 1,
    this.onTap,
    this.onLongPress,
  });

  final M3SegmentVerticalSlot slot;
  final IconData icon;
  final String title, subtitle, metrics;
  final Color? backgroundColor, iconTint;
  final int titleMaxLines;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CatalogListRow(
      slot: slot,
      addLeadingGap: false,
      icon: icon,
      title: l10n.uiText(title),
      titleMaxLines: titleMaxLines,
      subtitle: [
        if (subtitle.isNotEmpty) l10n.uiText(subtitle),
        if (metrics.isNotEmpty) l10n.uiText(metrics),
      ].join('\n'),
      subtitleMaxLines: 8,
      backgroundColor: backgroundColor,
      iconTint: iconTint,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

class _ProductionRecipe extends StatelessWidget {
  const _ProductionRecipe({
    super.key,
    required this.formula,
    this.slot,
    this.backgroundColor,
  });
  final Map<String, dynamic>? formula;
  final M3SegmentVerticalSlot? slot;
  final Color? backgroundColor;
  @override
  Widget build(BuildContext context) {
    final recipe = formula;
    if (recipe == null || recipe.isEmpty) {
      if (slot != null) {
        return CatalogListRow(
          slot: slot!,
          addLeadingGap: false,
          icon: Icons.functions_rounded,
          title: AppLocalizations.of(context).uiText('Formula qayd etilmagan'),
          subtitle: '',
          backgroundColor: backgroundColor,
        );
      }
      return Card.filled(
          color: backgroundColor,
          child: const Padding(
              padding: EdgeInsets.all(16),
              child: UrduAwareText('Formula qayd etilmagan')));
    }
    final additives = PreparationFormulaLine.listFromJson(recipe['additives']);
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        UrduAwareText('Shnek formulasi: ${recipe['variant_name'] ?? '—'}',
            style: slot == null
                ? Theme.of(context).textTheme.titleMedium
                : Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
        if (recipe['variant_code'] != null)
          UrduAwareText('Formula kodi: ${recipe['variant_code']}'),
        UrduAwareText(
            'Saqlangan tarkib • ${_date(recipe['captured_at']?.toString() ?? '')}'),
        if (additives.isNotEmpty) ...[
          const SizedBox(height: 12),
          UrduAwareText('Umumiy qo‘shimchalar',
              style: Theme.of(context).textTheme.titleSmall),
          const UrduAwareText('Butun tayyor aralashmadan'),
          for (final line in additives)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UrduAwareText(
                '${line.name.isEmpty ? line.itemCode : line.name}'
                ' · ${preparationDisplay(line.percent)}%',
              ),
            ),
        ],
        for (final screw
            in (recipe['formulas'] as List? ?? const []).whereType<Map>()) ...[
          const SizedBox(height: 12),
          UrduAwareText(
              'Shnek ${screw['name']} • ${preparationDisplay(screw['share_percent']?.toString() ?? '—')}%',
              style: Theme.of(context).textTheme.titleSmall),
          for (final line
              in (screw['lines'] as List? ?? const []).whereType<Map>())
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: UrduAwareText(
                    '${line['name'] ?? line['item_code']}'
                    '${line['additive'] == true ? ' (qo‘shimcha)' : ''}'
                    ' — ${preparationDisplay(line['percent']?.toString() ?? '—')}%')),
        ],
      ]),
    );
    if (slot != null) {
      return M3SegmentFilledSurface(
        slot: slot!,
        cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot!),
        backgroundColor: backgroundColor,
        child: content,
      );
    }
    return Card.filled(color: backgroundColor, child: content);
  }
}

String _date(String raw) {
  final value = DateTime.tryParse(raw)?.toLocal();
  if (value == null) return raw.isEmpty ? '—' : raw;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(value.day)}.${two(value.month)}.${value.year} ${two(value.hour)}:${two(value.minute)}';
}

Widget _rollNoteDetails(BuildContext context, PreparationOutputNote note) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        UrduAwareText(note.text),
        Text(_noteAudienceLabel(context, note.audience)),
      ],
    );

Future<void> _showRoll(
  BuildContext context,
  PreparationProductionRoll roll,
  String orderId, {
  PreparationOutputNote? batchNote,
  PreparationOutputNote? rollNote,
}) {
  final scope = currentSessionReadScope();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (sheetContext) => RpsQrReprintSheet(
      payload: roll.epc,
      itemName: roll.itemName.isEmpty ? roll.itemCode : roll.itemName,
      showInlineDragHandle: false,
      showCloseButton: false,
      reprintButtonKey: ValueKey('production-roll-reprint-${roll.epc}'),
      onReprint: AppSession.instance.operationalProfile?.role == UserRole.director
          ? null : () => _reprintRoll(sheetContext, roll, orderId, scope),
      errorMessage: (error) => error is MobileApiException
          ? error.message
          : error is PlatformException && error.message?.isNotEmpty == true
              ? error.message!
              : error.toString().replaceFirst('Bad state: ', ''),
      detailsContent: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (batchNote != null && batchNote.text.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: const UrduAwareText('Partiya eslatmasi'),
              subtitle: _rollNoteDetails(context, batchNote),
            ),
          if (rollNote != null && rollNote.text.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: const UrduAwareText('Rulon eslatmasi'),
              subtitle: _rollNoteDetails(context, rollNote),
            ),
          _ProductionRecipe(formula: roll.formula),
        ],
      ),
      details: [
        RpsQrDetail('Kirim raqami', roll.receiptName),
        RpsQrDetail('Netto', '${preparationDisplay(roll.netKg)} kg'),
        if (roll.grossKg != null)
          RpsQrDetail('Brutto', '${preparationDisplay(roll.grossKg!)} kg'),
        if (roll.lengthM != null)
          RpsQrDetail('Metraj', '${preparationDisplay(roll.lengthM!)} m'),
        if (roll.widthMm != null)
          RpsQrDetail('Eni', '${preparationDisplay(roll.widthMm!)} mm'),
        if (roll.micron != null)
          RpsQrDetail('Mikron', '${preparationDisplay(roll.micron!)} mkm'),
        RpsQrDetail('Ombor', roll.warehouse),
        RpsQrDetail('Chop etilgan', _date(roll.printedAt)),
      ],
    ),
  );
}

Future<String?> _reprintRoll(
  BuildContext context,
  PreparationProductionRoll roll,
  String orderId,
  String scope,
) async {
  bool currentSession() =>
      context.mounted && scope == currentSessionReadScope();
  if (!currentSession()) throw const RpsQrReprintCancelled();
  final prepared = await MobileApi.instance.adminPrepareRawMaterialStockReprint(
    barcode: roll.epc,
    orderId: orderId,
  );
  final barcode = roll.epc.trim().toUpperCase();
  if (prepared.reprintId.trim().isEmpty ||
      prepared.stock.barcode.trim().toUpperCase() != barcode ||
      prepared.printRequest.epc.trim().toUpperCase() != barcode ||
      (roll.receiptName.trim().isNotEmpty &&
          prepared.stock.sourceReceiptId.trim() != roll.receiptName.trim())) {
    throw const MobileApiException(
      code: 'raw_material_stock_reprint_identity_mismatch',
      message: 'Serverdagi QR identifikatori mos kelmadi',
    );
  }
  if (!context.mounted || !currentSession()) {
    throw const RpsQrReprintCancelled();
  }
  final printer = await pickProgressPrinter(context);
  if (!currentSession() || printer == null) {
    throw const RpsQrReprintCancelled();
  }
  if (printer.transport.isLocal) {
    final result = await PrintService.printRps(
      prepared.printRequest,
      printerProfile: printer.offlinePrinter,
      bluetoothPrinter: printer.bluetoothPrinter,
      transport: printer.transport,
    );
    if (!result.ok) throw StateError('Printer QR kodini chop etmadi');
  } else {
    final server = printer.server;
    if (server == null) throw StateError('Printer serveri tanlanmadi');
    final response = await http
        .post(
          Uri.parse('${server.endpoint.baseUrl}/v1/mobile/driver/print'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            ...prepared.printRequest.toJson(),
            if (printer.printer.isNotEmpty) 'printer': printer.printer,
            if (printer.printMode.isNotEmpty) 'print_mode': printer.printMode,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body);
    if (response.statusCode < 200 ||
        response.statusCode > 299 ||
        payload is! Map ||
        payload['ok'] != true) {
      final detail = payload is Map
          ? (payload['detail'] ?? payload['error'])?.toString().trim() ?? ''
          : '';
      throw StateError(
          detail.isEmpty ? 'Printer QR kodini chop etmadi' : detail);
    }
  }
  if (!currentSession()) {
    return 'QR chop etildi, lekin server tasdig‘i saqlanmadi';
  }
  try {
    await MobileApi.instance.adminConfirmRawMaterialStockReprint(
      barcode: prepared.stock.barcode,
      reprintId: prepared.reprintId,
    );
    return null;
  } catch (_) {
    return 'QR chop etildi, lekin server tasdig‘i saqlanmadi';
  }
}
