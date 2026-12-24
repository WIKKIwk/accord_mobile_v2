part of 'preparation_screen.dart';

typedef _WarehouseRollSelection = ({
  InventoryAsset asset,
  bool packable,
  String? receiptName,
});

extension _WarehouseRollActions on _PreparationWarehouseScreenState {
  bool get _canManageWarehouseRolls =>
      mounted &&
      _scope == currentSessionReadScope() &&
      !widget.locked &&
      _view == _WarehouseView.rolls && _hasStockViews &&
      AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri &&
      AppSession.instance.operationalCan('preparation.access');

  bool _canTransferWarehouseRoll(InventoryAsset roll) =>
      roll.isAvailable &&
      roll.qty > 0 &&
      roll.paddonCode == null &&
      roll.physicalLocation.kind == InventoryLocationKind.warehouse &&
      roll.physicalLocation.id.isNotEmpty &&
      roll.custodyWarehouseId == _warehouseIds[_warehouse];

  bool _canSelectWarehouseRoll(InventoryAsset roll) =>
      roll.custodyWarehouseId == _warehouseIds[_warehouse] &&
      (roll.canSelectForPreparationPaddon || _canTransferWarehouseRoll(roll));

  bool get _canPackSelectedRolls =>
      _selectedRolls.isNotEmpty &&
      _selectedRolls.values.every((selection) => selection.packable);

  bool get _canTransferSelectedRolls =>
      _selectedRolls.isNotEmpty &&
      _selectedRolls.values
          .every((selection) => _canTransferWarehouseRoll(selection.asset));

  Future<void> _toggleWarehouseRoll(InventoryAsset roll) async {
    if (!_canManageWarehouseRolls ||
        _resolvingRoll ||
        _transferringRolls ||
        !_canSelectWarehouseRoll(roll)) {
      return;
    }
    if (_selectedRolls.containsKey(roll.assetRef)) {
      _updateWarehouse(() => _selectedRolls.remove(roll.assetRef));
      return;
    }
    if (_selectedRolls.length >= preparationNoteSelectionLimit) return;
    final packable = roll.canSelectForPreparationPaddon;
    if (!packable || roll.splitOutputQr) {
      _updateWarehouse(() => _selectedRolls[roll.assetRef] =
          (asset: roll, packable: packable, receiptName: null));
      return;
    }
    final generation = _selectionGeneration;
    bool current() =>
        _canManageWarehouseRolls && _selectionGeneration == generation;
    final transferable = _canTransferWarehouseRoll(roll);
    String? receiptName;
    String? errorMessage;
    _updateWarehouse(() => _resolvingRoll = true);
    try {
      final barcode = roll.identifier.trim().toLowerCase();
      var offset = 0;
      while (current()) {
        final page = await MobileApi.instance.preparationProductionRolls(
          query: barcode,
          offset: offset,
        );
        if (!current()) return;
        final ownRoll = page.rolls
            .where((r) =>
                r.epc.trim().toLowerCase() == barcode &&
                r.receiptName.isNotEmpty)
            .firstOrNull;
        if (ownRoll != null) {
          receiptName = ownRoll.receiptName;
          break;
        }
        final next = page.nextOffset;
        if (!page.hasMore || next == null || next <= offset) break;
        offset = next;
      }
    } catch (error) {
      errorMessage = error.toString();
    } finally {
      if (mounted && _selectionGeneration == generation) {
        _updateWarehouse(() {
          _resolvingRoll = false;
          if (current() && (receiptName != null || transferable)) {
            _selectedRolls[roll.assetRef] = (
              asset: roll,
              packable: receiptName != null,
              receiptName: receiptName
            );
          }
        });
      }
    }
    if (mounted && current() && receiptName == null && !transferable) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: UrduAwareText(errorMessage ??
            'Bu rulon sizning ishlab chiqarish jurnalingizda topilmadi.'),
      ));
    }
  }

  Future<void> _attachWarehouseRolls() async {
    if (!_canManageWarehouseRolls ||
        !_canPackSelectedRolls ||
        _resolvingRoll ||
        _transferringRolls) {
      return;
    }
    final generation = _selectionGeneration;
    bool current() =>
        _canManageWarehouseRolls && _selectionGeneration == generation;
    final receiptNames = _selectedRolls.values
        .map((selection) => selection.receiptName)
        .whereType<String>()
        .toList();
    final includesSplitRoll = receiptNames.length != _selectedRolls.length;
    final result = includesSplitRoll
        ? await showInventoryPaddonPicker(context,
            assetRefs: _selectedRolls.keys.toList(),
            emptyPaddonWarehouse: _warehouse,
            currentAccount: current)
        : await showProductionPaddonPicker(context,
            receiptNames: receiptNames, currentAccount: current);
    if (result != null && current()) {
      _updateWarehouse(() {
        _clearRollSelection();
        _rollRefresh++;
      });
    }
  }

  Future<void> _transferWarehouseRolls() async {
    if (!_canManageWarehouseRolls ||
        !_canTransferSelectedRolls ||
        _resolvingRoll ||
        _transferringRolls) {
      return;
    }
    final generation = _selectionGeneration;
    bool current() =>
        _canManageWarehouseRolls && _selectionGeneration == generation;
    final rolls =
        _selectedRolls.values.map((selection) => selection.asset).toList();
    _updateWarehouse(() => _transferringRolls = true);
    try {
      final locations = await MobileApi.instance.inventoryLocations();
      if (!mounted || !current()) return;
      if (!locations.any((location) =>
          location.isWarehouse &&
          location.active &&
          location.warehouseId == rolls.first.custodyWarehouseId)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: UrduAwareText('Bu omborda oddiy transfer mavjud emas.'),
        ));
        return;
      }
      final draft = await showInventoryTransfer(
        context,
        assets: rolls,
        locations: locations,
        assignedWarehouseNames:
            _warehouses.map((name) => name.trim().toLowerCase()).toSet(),
        isCurrent: current,
      );
      if (draft == null || !current()) return;
      final transfer = await draft.submit();
      if (!mounted || _scope != currentSessionReadScope()) {
        return;
      }
      unawaited(InventoryViewStore.instance
          .reconcileAfterWrite()
          .onError((_, __) {}));
      if (!current()) return;
      _updateWarehouse(_clearRollSelection);
      final received = transfer.status == InventoryTransferStatus.received;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: UrduAwareText(received
            ? '${rolls.length} ta rulon ${draft.destination.name} omboriga ko‘chirildi'
            : 'O‘tkazma so‘rovi yuborildi'),
      ));
    } catch (error) {
      if (mounted && current()) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: UrduAwareText(error is MobileApiException
              ? error.message
              : 'O‘tkazma bajarilmadi. Qayta urinib ko‘ring.'),
        ));
      }
    } finally {
      if (mounted) _updateWarehouse(() => _transferringRolls = false);
    }
  }
}

class _PreparationWarehouseRolls extends StatefulWidget {
  const _PreparationWarehouseRolls({
    super.key,
    required this.warehouseId,
    required this.query,
    required this.selected,
    required this.refreshRevision,
    required this.selectionMode,
    required this.selectionEnabled,
    required this.isSelectable,
    required this.onToggle,
  });

  final String warehouseId;
  final String query;
  final Set<String> selected;
  final int refreshRevision;
  final bool selectionMode;
  final bool selectionEnabled;
  final bool Function(InventoryAsset) isSelectable;
  final ValueChanged<InventoryAsset> onToggle;

  @override
  State<_PreparationWarehouseRolls> createState() =>
      _PreparationWarehouseRollsState();
}

class _PreparationWarehouseRollsState
    extends State<_PreparationWarehouseRolls> {
  static const _pageSize = 50;
  final _scope = currentSessionReadScope();
  int _offset = 0;
  Timer? _searchDebounce;
  late InventoryViewLease<InventoryAsset> _view = _openView();

  InventoryViewLease<InventoryAsset> _openView() =>
      InventoryViewStore.instance.assets(
        warehouseId: widget.warehouseId,
        query: widget.query,
        assetKind: InventoryAssetKind.rawMaterial,
        stockUse: InventoryStockUse.preparedRoll,
        includePreparedPaddons: true,
        includeOrderAssignment: false,
        limit: _pageSize + 1,
        offset: _offset,
      );

  @override
  void didUpdateWidget(covariant _PreparationWarehouseRolls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      unawaited(_view.refresh());
    }
    if (oldWidget.query == widget.query) return;
    _searchDebounce?.cancel();
    _searchDebounce =
        Timer(const Duration(milliseconds: 350), () => _setPage(0));
  }

  void _setPage(int offset) {
    _view.dispose();
    setState(() {
      _offset = offset;
      _view = _openView();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _view,
      builder: (context, _) {
        final rolls = _view.rows
                ?.where(
                    (roll) => roll.stockUse == InventoryStockUse.preparedRoll)
                .toList() ??
            const <InventoryAsset>[];
        final count = rolls.length > _pageSize ? _pageSize : rolls.length;
        if (_view.rows == null && _view.loading) {
          return const Center(child: AppLoadingIndicator());
        }
        return AppRefreshIndicator(
          onRefresh: _view.refresh,
          allowRefreshOnShortContent: true,
          child: ListView.builder(
            key: ValueKey(_offset),
            physics: const TopRefreshScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              4,
              4,
              4,
              MediaQuery.viewPaddingOf(context).bottom + 136,
            ),
            itemCount: count + 1,
            itemBuilder: (context, index) {
              if (index == count) {
                if (_view.error case final error?) {
                  return TextButton(
                      onPressed: _view.refresh, child: Text(error));
                }
                return Column(
                  children: [
                    if (count == 0)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child:
                            UrduAwareText('Bu omborda tayyor rulon topilmadi.'),
                      ),
                    if (_offset > 0 || rolls.length > _pageSize)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_offset > 0)
                            TextButton(
                              onPressed: () => _setPage(_offset - _pageSize),
                              child: const UrduAwareText('Oldingi'),
                            ),
                          if (rolls.length > _pageSize)
                            TextButton(
                              onPressed: () => _setPage(_offset + _pageSize),
                              child: const UrduAwareText('Keyingi'),
                            ),
                        ],
                      ),
                  ],
                );
              }
              final roll = rolls[index];
              final selected = widget.selected.contains(roll.assetRef);
              final selectable = widget.isSelectable(roll);
              final showSelection = widget.selectionMode && selectable;
              final VoidCallback? toggle = widget.selectionEnabled && selectable
                  ? () => widget.onToggle(roll)
                  : null;
              return Semantics(
                selected: showSelection ? selected : null,
                child: CatalogListRow(
                  slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                      index, count),
                  key: ValueKey('warehouse-roll-${roll.assetRef}'),
                  title: roll.itemName,
                  iconTint: roll.isHadavoy ? Theme.of(context).hadavoyText : null,
                  onTap: widget.selectionMode
                      ? toggle
                      : () {
                          if (_scope == currentSessionReadScope()) {
                            showInventoryAssetPreview(context, roll);
                          }
                        },
                  onLongPress: toggle,
                  backgroundColor: selected
                      ? Theme.of(context).colorScheme.primaryContainer
                      : roll.isHadavoy ? Theme.of(context).hadavoySurface : null,
                  subtitle: roll.paddonCode != null
                      ? 'Paddonda · ${roll.paddonCode}'
                      : roll.isPreparationReceiptWithoutQr
                          ? 'QR kodisiz kirim'
                          : roll.identifier,
                  // The row handles all taps, so the leading badge retains
                  // the same width while a receipt lookup is pending.
                  icon: showSelection
                      ? selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked
                      : Icons.inventory_2_outlined,
                  value:
                      '${preparationDisplay(roll.qty.toString())} ${roll.uom}',
                ),
              );
            },
          ),
        );
      },
    );
  }
}
