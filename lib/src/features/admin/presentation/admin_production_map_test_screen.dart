import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/test_mode/test_mode_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../core/widgets/navigation/dock_gesture_overlay.dart';
import '../../../core/widgets/navigation/dock_system_bottom_inset.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import '../../werka/presentation/widgets/m3_picker_sheet.dart';
import '../../production/logic/canonical_apparatus_groups.dart';
import '../../production/logic/production_map_pechat_rules.dart';
import '../../production/logic/production_map_edit_policy.dart';
import '../../production/models/production_map_models.dart';
import '../state/calculate_order_store.dart';
import 'widgets/admin_create_hub_sheet.dart';
import 'widgets/admin_dock.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/localization/urdu_aware_text.dart';

import 'widgets/order_document_number_dialog.dart';

part 'admin_production_map_test_formula_widgets.dart';
part 'admin_production_map_test_helpers.dart';
part 'admin_production_map_test_sheet_widgets.dart';
part 'admin_production_map_test_node_edit_sheets.dart';
part 'admin_production_map_test_node_visual.dart';
part 'admin_production_map_test_painters.dart';
part 'admin_production_map_test_canvas_actions.dart';
part 'admin_production_map_test_canvas.dart';
part 'admin_production_map_test_definition_state.dart';
part 'admin_production_map_flexo_lak.dart';
part 'admin_production_map_test_graph_state.dart';
part 'admin_production_map_test_canvas__ProductionMapCanvasState_methods_01.dart';
part 'admin_production_map_test_canvas_helpers_part_01.dart';
part 'admin_production_map_test_graph_state__AdminProductionMapTestGraphState_methods_01.dart';
part 'admin_production_map_test_graph_state__AdminProductionMapTestGraphState_methods_02.dart';
part 'admin_production_map_test_graph_state__AdminProductionMapTestGraphState_methods_03.dart';

const _productionMapDockHeight = 60.0;

class AdminProductionMapTestScreen extends StatefulWidget {
  const AdminProductionMapTestScreen({
    super.key,
    this.orderContext,
    this.savedMap,
    this.readOnly = false,
    this.templateOnly = false,
    this.lockedNodeIds = const {},
    this.editRevision,
  });

  final ProductionMapOrderContext? orderContext;
  final ProductionMapDefinition? savedMap;
  final bool readOnly;
  final bool templateOnly;
  final Set<String> lockedNodeIds;
  final String? editRevision;

  @override
  State<AdminProductionMapTestScreen> createState() =>
      _AdminProductionMapTestScreenState();
}

class _AdminProductionMapTestScreenState
    extends State<AdminProductionMapTestScreen> {
  static const _nodeGap = 18.0;
  static const _nodeStepX = 280.0;
  static const _nodeStepY = 132.0;
  static const _minNodeX = -2400.0;
  static const _minNodeY = -1600.0;
  static const _maxNodeX = 6000.0;
  static const _maxNodeY = 6000.0;

  late final bool _orderMode;
  late final String _newOrderDraftId;
  late final List<ProductionMapNode> nodes;
  late final List<ProductionMapEdge> edges;
  late final Set<String> _lockedNodeIds;
  String? _editRevision;
  late String _savedGraphSignature;

  int _nextNodeIndex = 1;
  String? _connectingFromNodeID;
  String _connectingFromBranch = '';
  Offset? _connectionPreviewEnd;
  bool _savingMap = false;
  late String _orderNumber;
  late String _savedOrderMapId;
  CalculateOrderTemplate? _templateDraft;
  CalculateOrderTemplate? _lastSavedTemplate;
  List<AdminApparatus> _apparatusCatalog = const [];
  bool _apparatusCatalogLoading = true;
  Object? _apparatusCatalogError;

  @override
  void initState() {
    super.initState();
    final savedMap = widget.savedMap;
    _editRevision = widget.editRevision;
    _lockedNodeIds = Set<String>.unmodifiable(
      widget.lockedNodeIds
          .map((nodeId) => nodeId.trim())
          .where((nodeId) => nodeId.isNotEmpty),
    );
    _orderMode = !widget.templateOnly &&
        (widget.orderContext != null ||
            (savedMap?.id.trim().startsWith('zakaz-') ?? false));
    _newOrderDraftId = savedMap == null && _orderMode
        ? 'zakaz-draft-${DateTime.now().microsecondsSinceEpoch}'
        : '';
    nodes = savedMap != null
        ? List<ProductionMapNode>.from(savedMap.nodes)
        : _orderMode
            ? _orderFlowNodes(widget.orderContext!)
            : _defaultTestNodes();
    edges = savedMap != null
        ? List<ProductionMapEdge>.from(savedMap.edges)
        : _orderMode
            ? _orderFlowEdges()
            : _defaultTestEdges();
    _syncNextNodeIndexFromExistingNodes();
    _savedGraphSignature = _graphSignature;
    _orderNumber = (widget.orderContext?.pendingOrderId.isNotEmpty ?? false)
        ? widget.orderContext!.templateDraft!.orderNumber
        : savedMap?.orderNumber.trim() ?? '';
    _savedOrderMapId = savedMap?.id.trim() ?? '';
    _templateDraft = widget.orderContext?.templateDraft;
    unawaited(_loadCanonicalApparatusCatalog());
  }

  void _updateScreenState(VoidCallback callback) {
    setState(callback);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final viewMetrics = MediaQueryData.fromView(View.of(context));
    final systemBottomInset = dockLayoutBottomInset(
      viewMetrics,
      thinGestureBottom: DockGestureOverlayScope.thinGestureBottomOf(context),
    );
    final dockHeight = appNavigationBarDockHeight(
      height: _productionMapDockHeight,
      systemBottomInset: systemBottomInset,
    );
    final fabBottom = math.max(
      0.0,
      appNavigationBarPrimaryButtonBottom(dockHeight: dockHeight) - dockHeight,
    );
    // System back (swipe) must also return the saved template to the caller.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        final nav = Navigator.of(context);
        if (nav.canPop()) {
          nav.pop(_lastSavedTemplate);
        }
      },
      child: _buildShell(context, scheme, fabBottom),
    );
  }

  Widget _buildShell(
    BuildContext context,
    ColorScheme scheme,
    double fabBottom,
  ) {
    return AppShell(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () {
          final nav = Navigator.of(context);
          if (nav.canPop()) {
            nav.pop(_lastSavedTemplate);
          } else {
            nav.pushNamedAndRemoveUntil(AppRoutes.adminHome, (route) => false);
          }
        },
      ),
      title: _mapTitle,
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      actions: [
        if ((_orderMode || widget.templateOnly) && !widget.readOnly)
          AppShellIconAction(
            key: const ValueKey('production-map-save'),
            icon:
                _savingMap ? Icons.hourglass_top_rounded : Icons.save_outlined,
            onTap: _saveMap,
          ),
      ],
      contentPadding: EdgeInsets.zero,
      animateOnEnter: false,
      bottom: const AdminDock(
        activeTab: AdminDockTab.home,
        showPrimaryFab: false,
      ),
      child: ColoredBox(
        color: scheme.surface,
        child: Stack(
          children: [
            Positioned.fill(
              child: _ProductionMapCanvas(
                readOnly: widget.readOnly,
                apparatusCatalog: _apparatusCatalog,
                lockedNodeIds: _lockedNodeIds,
                nodes: nodes,
                edges: edges,
                connectingFromNodeID: _connectingFromNodeID,
                connectingFromBranch: _connectingFromBranch,
                connectionPreviewEnd: _connectionPreviewEnd,
                onNodeTap: (node) => _editNode(nodes.indexOf(node)),
                onNodeDelete: (node) => _deleteNode(nodes.indexOf(node)),
                onNodeMoved: _moveNode,
                onConnectionStart: _startConnection,
                onConnectionUpdate: _updateConnectionPreview,
                onConnectionEnd: _finishConnection,
                onConnectionCancel: _cancelConnection,
                onEdgeDelete: _removeEdge,
              ),
            ),
            if (!widget.readOnly)
              Positioned(
                left: 10,
                bottom: fabBottom,
                child: AdminFabOverlayActionMenu(
                  actions: _mapToolActions(),
                  closedLabel: 'Element qo‘shish',
                  openLabel: 'Yopish',
                  closedIcon: Icons.add_rounded,
                  alignEnd: false,
                  columns: 2,
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool _isNodeLocked(String nodeId) {
    return _lockedNodeIds.contains(nodeId.trim());
  }
}
