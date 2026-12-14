import 'dart:async';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import '../../../../core/inventory/inventory_view_store.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/session/session.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/widgets/display/asset_detail_row.dart';
import '../../../../core/widgets/feedback/detail_sheet.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/lists/m3_animated_list_entry.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../../core/widgets/cards/summary_card.dart';
import '../../../shared/models/inventory_movement_models.dart';
import 'raw_material_list_assignment.dart';
import 'raw_material_order_assignment_section.dart';
import 'material_sheet_action_style.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/localization/urdu_aware_text.dart';

part 'material_state_locations_tab_MaterialStateLocationsTabState_resplit_methods_01.dart';
part 'material_state_locations_tab_models_resplit_part_01.dart';

class MaterialStateLocationsTabState extends State<MaterialStateLocationsTab> {
  void _applyStateChange(void Function() update) => setState(update);

  late Future<_MaterialStateLocationsData> _future;
  _MaterialStateLocationsData? _data;
  InventoryViewLease<InventoryAsset>? _assetView;
  InventoryViewLease<InventoryLocation>? _locationView;
  late final String _inventoryReadScope;
  Timer? _searchDebounce;
  String _query = '';
  String _selectedStateId = '';
  String _busyAssetKey = '';
  bool _filterExpanded = false;
  int _applyingMutations = 0;
  final Set<String> _selectedAssetKeys = {};
  final Set<String> _exitingAssetKeys = {};
  final Set<String> _enteringAssetKeys = {};

  RawMaterialListAssignment? _assignmentFor(InventoryAsset asset) =>
      asset.orderAssignmentKnown
          ? rawMaterialListAssignmentForAsset(asset)
          : widget.orderAssignments[rawMaterialAssetBarcode(asset)];

  bool get _selectionMode => _selectedAssetKeys.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _inventoryReadScope = currentSessionReadScope();
    _future = _load();
  }

  @override
  void dispose() {
    _assetView?.removeListener(_handleStateViewChanged);
    _assetView?.dispose();
    _locationView?.removeListener(_handleStateViewChanged);
    _locationView?.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MaterialStateLocationsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.locations, oldWidget.locations) && _data != null) {
      _data = _MaterialStateLocationsData(
        assets: _data!.assets,
        locations: (widget.locations ?? const <InventoryLocation>[])
            .where((location) => location.active)
            .toList(growable: false),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_MaterialStateLocationsData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData) {
          return const Center(child: AppLoadingIndicator());
        }
        if (snapshot.hasError) {
          return AppRetryState(onRetry: reload);
        }
        final data = _data ??
            snapshot.data ??
            const _MaterialStateLocationsData(assets: [], locations: []);
        final stateNames = <String, String>{};
        for (final asset in data.assets) {
          final id = asset.physicalLocation.id.trim();
          if (id.isNotEmpty) {
            stateNames[id] = asset.physicalLocation.name.trim();
          }
        }
        final stateIds = stateNames.keys.toList(growable: false)
          ..sort((left, right) => stateNames[left]!.toLowerCase().compareTo(
                stateNames[right]!.toLowerCase(),
              ));
        final selectedStateId =
            stateNames.containsKey(_selectedStateId) ? _selectedStateId : '';
        final visibleAssets = data.assets.where((asset) {
          if (selectedStateId.isEmpty ||
              asset.physicalLocation.id != selectedStateId) {
            return false;
          }
          if (_query.isEmpty) {
            return true;
          }
          final orderAssignment = _assignmentFor(asset);
          return [
            asset.itemName,
            asset.itemCode,
            asset.identifier,
            asset.assetRef,
            if (orderAssignment != null) orderAssignment.orderLabel,
          ].any((value) => value.toLowerCase().contains(_query));
        }).toList(growable: false);
        return ColoredBox(
          color: AppTheme.shellStart(context),
          child: AppRefreshIndicator(
            onRefresh: reload,
            allowRefreshOnShortContent: true,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(4, 4, 4, widget.bottomPadding),
              children: [
                ExpandableFilterChip<String>(
                  key: const ValueKey('material-state-filter'),
                  chipKey: const ValueKey('material-state-filter-chip'),
                  label: 'State',
                  emptyLabel: 'Tanlanmagan',
                  icon: Icons.location_on_outlined,
                  selectedValue:
                      selectedStateId.isEmpty ? null : selectedStateId,
                  options: [
                    for (final stateId in stateIds)
                      FilterChipOption<String>(
                        value: stateId,
                        label: stateNames[stateId]!,
                        key: ValueKey('material-state-option-$stateId'),
                      ),
                  ],
                  expanded: _filterExpanded,
                  onToggle: () => setState(
                    () => _filterExpanded = !_filterExpanded,
                  ),
                  onSelect: (stateId) {
                    clearSelection();
                    setState(() {
                      _selectedStateId = stateId;
                      _filterExpanded = false;
                    });
                  },
                  optionKeyPrefix: 'material-state-option-chip',
                ),
                if (stateIds.isEmpty)
                  const _MaterialStateEmpty(
                    message: 'State’dagi mahsulot topilmadi',
                  )
                else if (selectedStateId.isEmpty)
                  const _MaterialStateEmpty(message: 'State tanlanmagan')
                else if (visibleAssets.isEmpty)
                  const _MaterialStateEmpty(message: 'Mahsulot topilmadi')
                else
                  M3SegmentSpacedColumn(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    children: [
                      for (var index = 0; index < visibleAssets.length; index++)
                        _buildAnimatedAssetRow(
                          asset: visibleAssets[index],
                          index: index,
                          visibleCount: visibleAssets.length,
                          locations: data.locations,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
