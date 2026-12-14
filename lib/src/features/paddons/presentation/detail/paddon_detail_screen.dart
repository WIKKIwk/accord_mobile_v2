import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/print_service.dart';
import '../../../../core/production/active_rezka_paddon_store.dart';
import '../../../../core/scanner/raw_material_barcode.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/session/state/app_session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/scanner/production_quick_scanner_panel.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../production/data/wip_qr_reprint.dart';
import '../../../shared/presentation/progress_printer_picker.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../../core/navigation/drawer_navigation.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import '../../logic/bobina_weights.dart';
import '../../logic/paddon_detail_seed.dart';
import '../../logic/paddon_products.dart';
import '../../logic/paddon_scope.dart';
import '../paddon_display.dart';
import '../widgets/paddon_detail_header.dart';
import '../widgets/paddon_wip_card.dart';

part 'paddon_item_actions.dart';
part 'paddon_detail_view.dart';
part 'paddon_print_workflow.dart';
part 'paddon_qr_addition.dart';

typedef PaddonDetailLoader = Future<AdminPaddonSnapshot> Function();

enum _PaddonEditMode { add, remove }

class PaddonDetailScreen extends StatefulWidget {
  const PaddonDetailScreen({
    super.key,
    required this.code,
    this.loader,
    this.apparatusLoader,
    this.initialSnapshot,
    this.snapshot,
    this.apparatus,
    this.bottom,
    this.footerBuilder,
    this.manageItems = true,
    this.showProductBreakdown = false,
    this.busy = false,
    this.apparatusId = '',
    this.apparatusName = '',
  });

  final String code;
  final String apparatusId;
  final String apparatusName;
  final PaddonDetailLoader? loader;
  final PaddonApparatusLoader? apparatusLoader;
  final PaddonDetailSeed? initialSnapshot;
  final AdminPaddonSnapshot? snapshot;
  final List<AdminApparatus>? apparatus;
  final Widget? bottom;
  final Widget Function(BuildContext, Future<void> Function())? footerBuilder;
  final bool manageItems;
  final bool showProductBreakdown;
  final bool busy;

  @override
  State<PaddonDetailScreen> createState() =>
      _PaddonDetailScreenState();
}

class _PaddonDetailScreenState extends State<PaddonDetailScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  late Future<AdminPaddonSnapshot> _future;
  List<AdminApparatus> _apparatus = const [];
  final _selectionListKey = GlobalKey();
  final Set<String> _selectedAvailableBatchIds = <String>{};
  final Set<String> _selectedAssignedBatchIds = <String>{};
  bool _busy = false;
  bool _printingQr = false;
  bool _selectionMode = false;
  _PaddonEditMode _editMode = _PaddonEditMode.add;
  int? _bobinaFilterUnits;
  final _qrScannerKey = GlobalKey();
  final Map<String, AdminProgressBatch> _scannedWips = {};
  final Map<String, String> _scannedBatchIdsByQr = {};
  final Set<String> _queuedQrValues = {};
  Future<void> _qrScanQueue = Future<void>.value();
  Object? _qrScanScope;
  int _qrScanGeneration = 0;
  int _qrLookupsPending = 0;
  bool _qrScanMode = false;
  bool _qrReviewOpen = false;
  String _qrScanStatus = '';
  ProductionQuickScanFeedback? _qrScanFeedback;
  Timer? _qrScanFeedbackTimer;

  void _setPrintingQr(bool value) => setState(() => _printingQr = value);
  void _updateQrScan(VoidCallback update) => setState(update);

  @override
  void initState() {
    super.initState();
    final initial =
        widget.snapshot ?? widget.initialSnapshot?.takeForCode(widget.code);
    _future = initial == null ? _load() : Future.value(initial);
    if (widget.apparatus == null) unawaited(_loadApparatus());
  }

  @override
  void dispose() {
    _qrScanFeedbackTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadApparatus() async {
    try {
      final catalog = await (widget.apparatusLoader?.call() ??
          MobileApi.instance.adminApparatus(limit: 10000));
      if (mounted) setState(() => _apparatus = catalog);
    } catch (_) {
      // The pallet remains usable with localized labels if the catalog fails.
    }
  }

  Set<String> get _selectedBatchIds => _editMode == _PaddonEditMode.add
      ? _selectedAvailableBatchIds
      : _selectedAssignedBatchIds;

  void _exitSelection() {
    if (_busy || !mounted) return;
    setState(() {
      _selectionMode = false;
      _editMode = _PaddonEditMode.add;
      _bobinaFilterUnits = null;
      _selectedAvailableBatchIds.clear();
      _selectedAssignedBatchIds.clear();
    });
  }

  void _toggleBobinaFilter(int weightUnits) {
    setState(() {
      _bobinaFilterUnits =
          _bobinaFilterUnits == weightUnits ? null : weightUnits;
      _selectedAvailableBatchIds.clear();
      _selectedAssignedBatchIds.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_qrScanMode ||
          (!_busy && _scannedWips.isEmpty && _qrLookupsPending == 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && !_qrReviewOpen) {
          unawaited(_leaveQrScanPage());
        }
      },
      child: AppShell(
        title: widget.code,
        subtitle: context.l10n.productionText('worker.paddon.detail.subtitle'),
        nativeTopBar: true,
        drawer: widget.manageItems
            ? AparatchiNavigationDrawer(
                selectedIndex: 2,
                apparatusLoader: () async => widget.apparatus ?? _apparatus,
                selectedRouteName: widget.apparatusId.isEmpty
                    ? AppRoutes.apparatusPaddons
                    : apparatusPaddonsRoute(widget.apparatusId,
                        apparatusName: widget.apparatusName),
                onNavigate: (routeName) =>
                    DrawerNavigation.openRoute(context, routeName),
              )
            : null,
        bottom: widget.bottom ?? _buildDock(context),
        contentPadding: EdgeInsets.zero,
        child: ColoredBox(
          color: AppTheme.shellStart(context),
          child: _buildBody(context),
        ),
      ),
    );
  }
}
