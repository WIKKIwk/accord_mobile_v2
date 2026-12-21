import 'dart:async';

import '../../../core/widgets/display/square_icon_badge.dart';
import '../../waste/presentation/waste_operator_screen.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/inventory/inventory_view_store.dart';
import '../../../core/network/resilient_api_read.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/inline_retry_message.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/spring_bottom_sheet.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/lists/catalog_list_row.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../core/widgets/cards/summary_card.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../inventory/presentation/inventory_movements_screen.dart'
    show showInventoryAssetPreview;
import '../../inventory/presentation/inventory_transfer.dart';
import '../../shared/models/inventory_movement_models.dart';
import '../../shared/models/app_models.dart' show UserRole;
import '../models/preparation_models.dart';
import '../state/preparation_formula_library_store.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_input_dialog.dart';
import 'widgets/preparation_item_picker.dart';
import 'preparation_production_paddon_picker.dart';
import 'preparation_order_formula_screen.dart';
import 'preparation_formula_variants_screen.dart'
    show showPreparationFormulaCreateDialog, showPreparationFormulaRenameDialog;
import 'preparation_formula_shares_sheet.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'preparation_screen_forms.dart';
part 'preparation_order_consumption.dart';
part 'preparation_warehouse_rolls.dart';
part 'preparation_warehouse_management.dart';
part 'preparation_materials_screen.dart';
part 'preparation_formula_orders_screen.dart';
part 'preparation_formula_catalog_screen.dart';

const double _adminHomePanelCardGap = 4;

Future<void> _openPreparationScaleReceipt(
    BuildContext context, String? warehouse) async {
  await Navigator.of(context).pushNamed(
    AppRoutes.gscaleMode,
    arguments: warehouse,
  );
}

M3SegmentVerticalSlot _slotFor(int index, int length) {
  if (length <= 1) {
    return M3SegmentVerticalSlot.top;
  }
  if (index == 0) {
    return M3SegmentVerticalSlot.top;
  }
  if (index == length - 1) {
    return M3SegmentVerticalSlot.bottom;
  }
  return M3SegmentVerticalSlot.middle;
}

class PreparationScreen extends StatefulWidget {
  const PreparationScreen({super.key, this.warehouseOnly = false});
  final bool warehouseOnly;
  @override
  State<PreparationScreen> createState() => _PreparationScreenState();
}

class _PreparationScreenState extends State<PreparationScreen> {
  static const _recoveryDelays = [2, 4, 8, 15];
  final _scope = currentSessionReadScope();
  bool get _current => mounted && _scope == currentSessionReadScope();
  PreparationSnapshot? _snapshot;
  PreparationPendingCommand? _pending;
  String? _warehouse, _error;
  bool _loading = false, _saving = false;
  Timer? _recoveryTimer;
  int _recoveryStep = 0;
  bool get _locked => !_current || _loading || _saving || _pending != null;
  void _update(VoidCallback action) => setState(action);

  @override
  void initState() {
    super.initState();
    AppSession.instance.revision.addListener(_sessionChanged);
    _reload();
  }

  void _sessionChanged() {
    if (_current || !mounted) return;
    _recoveryTimer?.cancel();
    setState(() {
      _snapshot = null;
      _pending = null;
      _warehouse = null;
      _loading = false;
      _error = 'Akkaunt o‘zgargan. Sahifani qayta oching';
    });
  }

  @override
  void dispose() {
    _recoveryTimer?.cancel();
    AppSession.instance.revision.removeListener(_sessionChanged);
    super.dispose();
  }

  void _recoverWhenVisible() {
    final delay = Duration(seconds: _recoveryDelays[_recoveryStep]);
    _recoveryTimer = Timer(delay, () {
      if (!_current) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if ((lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          ModalRoute.of(context)?.isCurrent == false ||
          _loading ||
          _saving) {
        _recoverWhenVisible();
        return;
      }
      if (_recoveryStep < _recoveryDelays.length - 1) _recoveryStep++;
      unawaited(_reload(recovering: true));
    });
  }

  Future<void> _reload({bool recovering = false}) async {
    if (!_current || _loading || _saving) return;
    _recoveryTimer?.cancel();
    if (!recovering) _recoveryStep = 0;
    setState(() {
      _loading = true;
      if (!recovering) _error = null;
    });
    try {
      final pending = await MobileApi.instance.preparationPendingCommand();
      if (_current) setState(() => _pending = pending);
      final snapshot = await MobileApi.instance.preparationSnapshot();
      if (!_current) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
        _recoveryStep = 0;
        if (!snapshot.assignedWarehouses.contains(_warehouse)) {
          _warehouse = snapshot.assignedWarehouses.length == 1
              ? snapshot.assignedWarehouses.first
              : null;
        }
      });
    } catch (e) {
      if (!_current) return;
      final transient = isTransientApiReadFailure(e) ||
          e is MobileApiException &&
              const {502, 503, 504}.contains(e.statusCode);
      setState(() => _error = transient
          ? 'ERP bilan aloqa uzildi. Qayta ulanmoqda.'
          : e.toString());
      if (transient) _recoverWhenVisible();
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  /// Parent snapshot'dagi eng so'nggi material ro'yxati.
  /// [_submit] ichida [_reload] bo'lgani uchun mutation'dan keyin chaqirilsa
  /// yangi ma'lumot qaytaradi — qo'shimcha network so'rovsiz.
  List<PreparationMaterial> _syncedMaterials() =>
      _snapshot?.materials ?? const [];

  List<String> _syncedAssignedWarehouses() =>
      _snapshot?.assignedWarehouses ?? const [];

  List<String> _syncedMaterialWarehouses() =>
      _snapshot?.materialWarehouses ?? const [];

  List<dynamic> _syncedHistory() => _snapshot?.history ?? const [];

  Future<void> _submit(String kind, Map<String, dynamic> payload) async {
    if (_saving || !_current) return;
    setState(() => _saving = true);
    try {
      await MobileApi.instance.preparationSubmit(kind, payload);
      if (!mounted || !_current) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: UrduAwareText('Saqlandi')));
    } catch (e) {
      if (mounted && _current) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (_current) {
        setState(() => _saving = false);
        await _reload();
      }
    }
  }

  Future<void> _openAndReload(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (_current) {
      await _reload();
    }
  }

  PreparationWarehouseScreen _warehouseScreen(PreparationSnapshot data) =>
      PreparationWarehouseScreen(
        warehouses: data.assignedWarehouses,
        assignedWarehouses: data.assignedWarehouses,
        materialWarehouses: data.materialWarehouses,
        initialWarehouse: _warehouse,
        materials: data.materials,
        history: data.history,
        locked: _locked,
        onWarehouseSelected: (w) => _update(() => _warehouse = w),
        onReceive: _receive,
        onReload: _reload,
        freshMaterials: _syncedMaterials,
        freshHistory: _syncedHistory,
        freshAssignedWarehouses: _syncedAssignedWarehouses,
        freshMaterialWarehouses: _syncedMaterialWarehouses,
        freshManagedWarehouses: () => _snapshot?.managedWarehouses ?? const [],
        freshAssignedWarehouseIds: () =>
            _snapshot?.assignedWarehouseIds ?? const {},
      );

  Future<void> _openWarehouse(PreparationSnapshot data) =>
      _openAndReload(_warehouseScreen(data));

  Future<void> _startSeriyoReceipt(PreparationSnapshot data) async {
    final warehouses = data.assignedWarehouses
        .where((w) =>
            _receivableSeriyo(data.materials, w, data.materialWarehouses)
                .isNotEmpty)
        .toList();
    if (warehouses.isEmpty || _locked) return;
    final warehouse = warehouses.contains(_warehouse)
        ? _warehouse
        : warehouses.length == 1
            ? warehouses.single
            : await pickPreparationItem<String>(
                context,
                title: 'Seriyo kirimi uchun ombor tanlang',
                items: warehouses,
                label: (w) => w,
                subtitle: (_) => '',
              );
    if (!mounted || warehouse == null || _locked) return;
    setState(() => _warehouse = warehouse);
    final material = await _pickSeriyo(
        context, warehouse, data.materials, data.materialWarehouses);
    if (material != null && mounted && _warehouse == warehouse) {
      await _receive(material);
    }
  }

  List<FabMenuAction> _fabActions(PreparationSnapshot data) => [
        if (_current && !_saving && _pending == null &&
            data.assignedWarehouses.any((w) =>
                _receivableSeriyo(data.materials, w, data.materialWarehouses)
                    .isNotEmpty))
          FabMenuAction(
            title: 'Seriyo kirimi',
            icon: Icons.add_circle_outline_rounded,
            enabled: !_locked,
            onTap: () => _startSeriyoReceipt(data),
          ),
        if (_current && !_saving && _pending == null &&
            RouteAccess.canOpen(AppRoutes.gscaleMode))
          FabMenuAction(
            title: 'Rulonni tortish',
            icon: Icons.scale_outlined,
            enabled: !_locked,
            onTap: () async {
              if (_locked) return;
              await _openPreparationScaleReceipt(context, _warehouse);
              if (_current) await _reload();
            },
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = _snapshot;
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;

    if (widget.warehouseOnly && data != null) return _warehouseScreen(data);
    return AppShell(
      title: 'Tayyorlov masteri',
      subtitle: 'Tayyorlov va xomashyo ta’minoti',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      contentPadding: EdgeInsets.zero,
      actions: const [WasteOperatorAction()],
      drawer: const PreparationDrawer(),
      bottom: PreparationDock(
          primaryFabActions: data == null ? null : _fabActions(data)),
      child: data == null && _loading && _error == null
          ? const Center(child: AppLoadingIndicator())
          : AppRefreshIndicator(
              onRefresh: _reload,
              allowRefreshOnShortContent: true,
              child: ListView(
                physics: const TopRefreshScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomPadding),
                children: [
                  const SizedBox(height: _adminHomePanelCardGap),
                  if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _adminHomePanelCardGap,
                      ),
                      child: SummaryCard(
                        slot: M3SegmentVerticalSlot.top,
                        cornerRadius: M3SegmentedListGeometry.cornerLarge,
                        borderRadiusOverride: BorderRadius.circular(
                          M3SegmentedListGeometry.cornerLarge,
                        ),
                        backgroundColor: scheme.errorContainer,
                        title: 'Xatolik yuz berdi',
                        subtitle: _error,
                        value: 'Qayta urinish',
                        onTap: _loading || _saving ? null : _reload,
                        leading: Icon(
                          Icons.error_outline_rounded,
                          color: scheme.onErrorContainer,
                        ),
                        elevation: 4,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_pending != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _adminHomePanelCardGap,
                      ),
                      child: SummaryCard(
                        slot: M3SegmentVerticalSlot.top,
                        cornerRadius: M3SegmentedListGeometry.cornerLarge,
                        borderRadiusOverride: BorderRadius.circular(
                          M3SegmentedListGeometry.cornerLarge,
                        ),
                        backgroundColor: scheme.tertiaryContainer,
                        title: 'Tasdiqlanmagan operatsiya',
                        subtitle: _pending!.kind == 'receipts'
                            ? 'Kirim: ${_pending!.payload['kg']} kg'
                            : _pending!.kind == 'materials'
                                ? 'Xomashyo: ${_pending!.payload['name']}'
                                : 'Order: ${_pending!.payload['order_id']}',
                        value: 'Tekshirish',
                        leading: Icon(
                          Icons.pending_actions_rounded,
                          color: scheme.onTertiaryContainer,
                        ),
                        onTap: _saving
                            ? null
                            : () => _submit(
                                  _pending!.kind,
                                  _pending!.payload,
                                ),
                        elevation: 4,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (data != null) ...[
                    if (data.assignedWarehouses.isEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: _adminHomePanelCardGap,
                        ),
                        child: Card.filled(
                          margin: EdgeInsets.zero,
                          color: scheme.tertiaryContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              M3SegmentedListGeometry.cornerLarge,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.warehouse_outlined,
                                  color: scheme.onTertiaryContainer,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: UrduAwareText(
                                    'Sizga ombor biriktirilmagan. Admin foydalanuvchi kartasidan ombor biriktirishi kerak.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: scheme.onTertiaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    M3SegmentSpacedColumn(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _adminHomePanelCardGap,
                      ),
                      children: [
                        for (final (slot, title, open) in [
                          (
                            M3SegmentVerticalSlot.top,
                            'Ombor',
                            () => _openWarehouse(data)
                          ),
                          (
                            M3SegmentVerticalSlot.middle,
                            'Seriyolarim',
                            () => _openAndReload(
                                const PreparationMaterialsScreen())
                          ),
                          if (RouteAccess.canOpen(
                              AppRoutes.preparationTransfers))
                            (
                              M3SegmentVerticalSlot.middle,
                              'Transfer va tarix',
                              () => Navigator.of(context).pushNamed(
                                  AppRoutes.preparationTransfers)
                            ),
                          if (RouteAccess.canOpen(AppRoutes.supplySequence))
                            (
                              M3SegmentVerticalSlot.middle,
                              'Buyurtmalar',
                              () => Navigator.of(context)
                                  .pushNamed(AppRoutes.supplySequence)
                            ),
                          (
                            M3SegmentVerticalSlot.middle,
                            context.l10n.preparationQueueTitle,
                            () => Navigator.of(context)
                                .pushNamed(AppRoutes.preparationWorkMap)
                          ),
                          (
                            M3SegmentVerticalSlot.middle,
                            'Ishlab chiqarish jurnali',
                            () => Navigator.of(context)
                                .pushNamed(AppRoutes.preparationProduction)
                          ),
                          if (RouteAccess.canOpen(AppRoutes.preparationPaddons))
                            (
                              M3SegmentVerticalSlot.middle,
                              'Paddonlar',
                              () => Navigator.of(context)
                                  .pushNamed(AppRoutes.preparationPaddons)
                            ),
                          (
                            M3SegmentVerticalSlot.bottom,
                            'Formulalar',
                            () => _openAndReload(
                                const PreparationFormulaOrdersScreen())
                          ),
                        ])
                          SummaryCard(
                            slot: slot,
                            cornerRadius: slot == M3SegmentVerticalSlot.middle
                                ? M3SegmentedListGeometry.cornerMiddle
                                : M3SegmentedListGeometry.cornerLarge,
                            backgroundColor: scheme.surfaceContainerLowest,
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              14,
                              12,
                              14,
                            ),
                            title: localizeUrduUiText(title),
                            value: '',
                            showChevron: false,
                            onTap: open,
                            elevation: 4,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
