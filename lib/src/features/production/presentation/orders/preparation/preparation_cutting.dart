part of '../production_orders_screen.dart';

enum _CutMode {
  automatic('Avtomatik bichish', Icons.auto_awesome_outlined),
  selected('Tanlanganlardan bichish', Icons.checklist_rounded),
  manual('Qo‘lda bichish', Icons.content_cut);

  const _CutMode(this.title, this.icon);
  final String title;
  final IconData icon;
}

typedef _MicronRun = ({int micron, CuttingRun run});
typedef _CutGroup = ({
  int micron,
  CuttingLimits limits,
  List<CutOrder> orders,
  Set<double> variantWidths,
});
typedef _CutPlan = ({
  List<_MicronRun> regular,
  List<_MicronRun> withVariants,
  bool hasUnplanned,
});

_CutPlan _planCutGroups(
    ({List<_CutGroup> groups, double budget, bool selected}) input) {
  final regular = <_MicronRun>[];
  final withVariants = <_MicronRun>[];
  var budget = input.budget;
  var fits = true;
  var hasUnplanned = false;
  for (final group in input.groups) {
    final options = planCuttingOptions(group.orders, group.limits,
        variantWidths: group.variantWidths,
        budget: budget,
        selected: input.selected);
    regular
        .addAll(options.regular.map((run) => (micron: group.micron, run: run)));
    hasUnplanned = hasUnplanned || options.hasUnplanned;
    final proposed = options.proposed;
    if (proposed == null) {
      fits = false;
      continue;
    }
    withVariants
        .addAll(proposed.map((run) => (micron: group.micron, run: run)));
    budget = max(0.0,
        budget - proposed.fold(0.0, (sum, run) => sum + run.variantMetres));
  }
  return (
    regular: regular,
    withVariants: fits && budget < input.budget ? withVariants : [],
    hasUnplanned: hasUnplanned,
  );
}

extension _PreparationCutting on _PreparationOrdersListState {
  bool get _mixedCutting => _materialId == null && _window?.mixedCutting == true;

  List<FabMenuAction> get _cutActions => [
        if (_cutSelection.isNotEmpty && _canChangeMark)
          FabMenuAction(
            title: _markAction,
            icon: _phase == 'marked' ? Icons.undo_rounded : Icons.done_all_rounded,
            enabled: !_confirmingCut && !_loading && _error == null,
            onTap: _confirmCutChange,
          ),
        if (!_isReadyTab)
          for (final mode in _CutMode.values)
            FabMenuAction(
                title: mode.title, icon: mode.icon, onTap: () => _startCut(mode)),
      ];

  void _clearCutSelection({bool keepOrders = false}) {
    _cutRevision++;
    _cutComputing = false;
    _cutRuns = [];
    _manualCutDraft = null;
    _cutHasUnplanned = false;
    _variantCutRuns = [];
    _variantCutApproved = false;
    if (!keepOrders) {
      _manualLanes = {};
      _chosenOrders.clear();
    }
    _cutDetailsExpanded = false;
    _manualCutCollapsed = false;
    _runIndex = 0;
  }

  Future<void> _startCut(_CutMode mode) async {
    if (!_current || _isReadyTab) return;
    if (_materialId == null && !_mixedCutting) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bichish uchun xomashyo tabini tanlang.')),
      );
      return;
    }
    _cutSelection.clear();
    _searchFocus.unfocus();
    final request = ++_cutRequest;
    _updateCut(() {
      _clearCutSelection();
      _cutMode = mode;
      _cutSettings = null;
      _cutSettingsError = null;
      _cutSettingsLoading = true;
    });
    // A cached prefix is sufficient for browsing, never for automatic planning.
    unawaited(_reload(force: true));
    try {
      final settings = await MobileApi.instance.preparationApparatusSettings();
      if (!_current || request != _cutRequest) return;
      _updateCut(() {
        if (settings?['worker_required'] == false) {
          _cutSettingsLoading = false;
          _cutSettingsError =
              'Navbatga topshirish uchun apparat sozlamalarida ishchi rejimini yoqing.';
          return;
        }
        _cutSettings = settings;
        _cutSettingsLoading = false;
        _replan();
      });
    } catch (_) {
      if (!_current || request != _cutRequest) return;
      _updateCut(() {
        _cutSettingsLoading = false;
        _cutSettingsError = 'Apparat sozlamalarini yuklab bo‘lmadi.';
      });
    }
  }

  List<int> get _cutMicrons =>
      _micron == null ? (_micronCounts.keys.toList()..sort()) : [_micron!];

  CutOrder? _dimensions(PreparationOrderListRow row, int micron) {
    final width = row.cuttingWidthMm;
    final metres = row.metresFor(micron);
    if (width == null ||
        !width.isFinite ||
        width <= 0 ||
        metres == null ||
        !metres.isFinite ||
        metres <= 0) {
      return null;
    }
    return (id: row.id, width: width, metres: metres);
  }

  bool get _cutDataReady => !_loading && _cutSnapshotReady;

  bool get _cutSnapshotReady =>
      _window != null &&
      (_materialId != null || _mixedCutting) &&
      _window!.nextCursor == null &&
      _window!.total == _rows.length &&
      _error == null &&
      !_cutSettingsLoading &&
      _cutSettingsError == null;

  List<CutOrder> _cutOrders(int micron, {bool selectionOnly = true}) => [
        for (final row in _rows)
          if (row.cuttingMicrons.contains(micron) &&
              (!selectionOnly ||
                  _cutMode != _CutMode.selected ||
                  _chosenOrders.contains(row.id)))
            if (_dimensions(row, micron) case final order?) order,
      ];

  void _replan({CuttingRun? manualRun}) {
    if (_cutMode == null) return;
    final revision = ++_cutRevision;
    _cutRuns = [];
    _manualCutDraft = null;
    _cutHasUnplanned = false;
    _variantCutRuns = [];
    _variantCutApproved = false;
    _cutComputing = false;
    if (!_cutDataReady) return;
    final ids = {
      for (final row in _rows)
        if (row.cuttingMicrons.any((m) =>
            _cutMicrons.contains(m) && _dimensions(row, m) != null))
          row.id,
    };
    _chosenOrders.retainAll(ids);
    _manualLanes.removeWhere((id, _) => !ids.contains(id));
    final groups = [
      for (final micron in _cutMicrons)
        if (CuttingLimits.fromSettings(_cutSettings, micron) case final limits?)
          (
            micron: micron,
            limits: limits,
            orders: _cutOrders(micron),
            variantWidths: _cutOrders(micron, selectionOnly: false)
                .map((order) => order.width)
                .toSet(),
          ),
    ];
    final budget = preparationVariantLimit(_cutSettings);
    final input = (
      groups: groups,
      budget: budget,
      selected: _cutMode == _CutMode.selected
    );
    if (_cutMode == _CutMode.manual) {
      if (groups.length == 1) {
        final group = groups.single;
        final run = manualRun ??
            manualCuttingRun(group.orders, _manualLanes, group.limits);
        final draft = (micron: group.micron, run: run);
        _manualCutDraft = draft;
        if (run.lanes.isNotEmpty && group.limits.allows(run.width)) {
          _cutRuns = [draft];
        }
        final proposal = proposeCuttingVariant(group.orders, run, group.limits,
            variantWidths: group.variantWidths,
            budget: budget,
            allowLonger: true);
        if (proposal != null) {
          _variantCutRuns = [(micron: group.micron, run: proposal)];
        }
      }
    } else if (groups.any((g) => g.orders.length > 40)) {
      _cutComputing = true;
      unawaited(compute(_planCutGroups, input).then((plan) {
        if (!_current || revision != _cutRevision) return;
        _updateCut(() {
          _cutComputing = false;
          _cutRuns = plan.regular;
          _cutHasUnplanned = plan.hasUnplanned;
          _variantCutRuns = plan.withVariants;
          _runIndex = min(_runIndex, max(0, _cutRuns.length - 1));
        });
      }));
    } else {
      final plan = _planCutGroups(input);
      _cutRuns = plan.regular;
      _cutHasUnplanned = plan.hasUnplanned;
      _variantCutRuns = plan.withVariants;
    }
    _runIndex = min(_runIndex, max(0, _cutRuns.length - 1));
  }

  List<_MicronRun> get _shownCutRuns =>
      _variantCutApproved ? _variantCutRuns : _cutRuns;

  _MicronRun? get _activeCut =>
      !_cutDataReady || _shownCutRuns.isEmpty ? null : _shownCutRuns[_runIndex];

  // A refresh blocks confirmation, but the last complete layout is still
  // available for local edits until the response replaces it.
  _MicronRun? get _cutForEditor {
    if (!_cutSnapshotReady) return null;
    return _shownCutRuns.isEmpty ? _manualCutDraft : _shownCutRuns[_runIndex];
  }

  bool _cutEditorCurrent(_MicronRun cut, int revision) =>
      _current &&
      revision == _cutRevision &&
      _submittingCutId == null &&
      _cutForEditor == cut;

  String _variantDescription(CuttingRun run, CuttingVariant variant) {
    final start = run.metres - variant.metres;
    final length =
        '${_cutNumber(variant.lanes)} × ${_cutNumber(variant.width)} mm'
        ' × ${_cutNumber(variant.metres)} m';
    if (variant.orderId == null) return length;
    final order = _rows.where((row) => row.id == variant.orderId).firstOrNull;
    return [
      if (order != null) _cutOrderLabel(order),
      length,
      '${_cutNumber(start)} m dan keyin astatka',
    ].join(' · ');
  }

  Future<void> _reviewCutVariants() async {
    if (!_current || !_cutDataReady || _variantCutRuns.isEmpty) return;
    final revision = _cutRevision;
    final proposal = _variantCutRuns;
    final total = proposal.fold(0.0, (sum, cut) => sum + cut.run.variantMetres);
    final limit = preparationVariantLimit(_cutSettings);
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Variantli bichimni tasdiqlash'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'Jami variant: ${_cutNumber(total)} m / ${_cutNumber(limit)} m'),
            for (var index = 0; index < proposal.length; index++)
              if (proposal[index].run.variants.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('${index + 1}-bichim · ${proposal[index].micron} µm · '
                    '${_cutNumber(proposal[index].run.width)} mm · '
                    '${_cutNumber(proposal[index].run.metres)} m'),
                for (final variant in proposal[index].run.variants)
                  Text(_variantDescription(proposal[index].run, variant)),
              ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tasdiqlash'),
          ),
        ],
      ),
    );
    if (approved != true ||
        !_current ||
        !_cutDataReady ||
        revision != _cutRevision) {
      return;
    }
    _updateCut(() {
      _variantCutApproved = true;
      _runIndex = 0;
      _cutDetailsExpanded = true;
    });
  }

  void _toggleOrder(String id) => _updateCut(() {
        if (!_chosenOrders.remove(id)) _chosenOrders.add(id);
        _runIndex = 0;
        _replan();
      });

  void _adjustLane(String id, int delta) {
    final current = _manualLanes[id] ?? 0;
    final count = current + delta;
    if (count <= 0 && current > 0 && _manualLanes.length == 1) {
      _closeCut();
      return;
    }
    final next = Map.of(_manualLanes);
    if (count > 0) {
      next[id] = count;
    } else {
      next.remove(id);
    }
    _setManualLanes(next);
  }

  void _setManualLanes(Map<String, int> next) {
    final draft = _manualCutDraft;
    if (draft == null) return;
    final limits = CuttingLimits.fromSettings(_cutSettings, draft.micron);
    if (limits == null) return;
    final orders = _cutOrders(draft.micron);
    final run = manualCuttingRun(orders, next, limits)
        .restoreLocks(draft.run, orders);
    if (run == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Yangi kadrga metraj qolmadi. Avval qulfni oching.'),
      ));
      return;
    }
    _updateCut(() {
      _manualLanes = next;
      _replan(manualRun: run);
    });
  }

  ({Widget? trailing, VoidCallback? onTap}) _cutControls(
      PreparationOrderListRow row) {
    final mode = _cutMode;
    if (mode == null && _cutSelection.isNotEmpty) {
      final enabled = _canSelectCut(row);
      return (
        trailing: Checkbox(
          value: _cutSelection.containsKey(row.id),
          semanticLabel: '${row.orderNumber} buyurtmasini tanlash',
          onChanged: enabled ? (_) => _toggleAlreadyCut(row) : null,
        ),
        onTap: enabled ? () => _toggleAlreadyCut(row) : null,
      );
    }
    if (mode == null && _phase == 'marked') {
      return (trailing: null, onTap: _canSelectCut(row) ? () => _toggleAlreadyCut(row) : null);
    }
    if (mode == null) return (trailing: null, onTap: () => _showDetail(row));

    final lanes = mode == _CutMode.manual
        ? _manualLanes[row.id] ?? 0
        : _activeCut?.run.lanes[row.id] ?? 0;
    final badge = lanes > 0 ? _CutLaneBadge(lanes) : null;
    if (mode == _CutMode.automatic) return (trailing: badge, onTap: null);

    final microns = _cutMicrons;
    final matchingMicrons = row.cuttingMicrons.where(microns.contains);
    final order = matchingMicrons
        .map((micron) => _dimensions(row, micron))
        .whereType<CutOrder>()
        .firstOrNull;
    final number = row.orderNumber.isNotEmpty ? row.orderNumber : row.code;
    String? unavailable;
    if (_cutDataReady && order == null) {
      if (matchingMicrons.isEmpty) {
        unavailable = 'Bu xomashyo uchun qalinlik aniqlanmagan';
      } else if (matchingMicrons.every((micron) => row.metresFor(micron) == 0)) {
        unavailable = 'Bichish uchun qoldiq metraj yo‘q';
      } else {
        unavailable = 'Bichish uchun en yoki metraj kiritilmagan';
      }
    }

    if (mode == _CutMode.selected) {
      final fits = order != null &&
          matchingMicrons.any((micron) {
            if (_dimensions(row, micron) == null) return false;
            final limits = CuttingLimits.fromSettings(_cutSettings, micron);
            return limits != null &&
                order.width + limits.extra <= limits.maximum;
          });
      final editable = _cutDataReady && fits;
      final reason = unavailable ??
          (_cutDataReady &&
                  !fits &&
                  microns.any((micron) =>
                      CuttingLimits.fromSettings(_cutSettings, micron) != null)
              ? 'Apparatning maksimal enidan katta'
              : null);
      final checkbox = SizedBox.square(
        dimension: 44,
        child: Checkbox(
          value: _chosenOrders.contains(row.id),
          onChanged: editable ? (_) => _toggleOrder(row.id) : null,
          semanticLabel: '$number buyurtmasini tanlash',
        ),
      );
      return (
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (badge != null) badge,
          if (reason == null)
            checkbox
          else
            Tooltip(message: reason, child: checkbox),
        ]),
        onTap: editable ? () => _toggleOrder(row.id) : null,
      );
    }

    if (_manualCutDraft == null || !_cutDataReady) {
      return (trailing: null, onTap: null);
    }
    if (unavailable != null) {
      return (
        trailing: Tooltip(
          message: unavailable,
          child: Icon(Icons.info_outline_rounded,
              size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        onTap: null,
      );
    }
    void add() => _adjustLane(row.id, 1);
    if (lanes == 0) {
      return (
        trailing: TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          onPressed: add,
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Kadr'),
        ),
        onTap: add,
      );
    }
    return (
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        _cutIconButton(
          icon: Icons.remove_rounded,
          tooltip: '$number kadrini kamaytirish',
          onPressed: () => _adjustLane(row.id, -1),
        ),
        Text(_cutNumber(lanes), style: Theme.of(context).textTheme.titleSmall),
        _cutIconButton(
          icon: Icons.add_rounded,
          tooltip: '$number kadrini oshirish',
          onPressed: add,
        ),
      ]),
      onTap: null,
    );
  }

  void _closeCut() => _updateCut(() {
    _cutRequest++;
    _clearCutSelection();
    _cutMode = null;
  });

  Widget _variantButton() => TextButton(
    onPressed: _variantCutApproved
        ? () => _updateCut(() {
              _variantCutApproved = false;
              _runIndex = 0;
            })
        : _reviewCutVariants,
    child: Text(_variantCutApproved
        ? 'Variantsiz rejaga qaytish'
        : _cutMode == _CutMode.manual
            ? 'Variantlar'
            : 'Variantli bichimni ko‘rish'),
  );

  Widget _cutSummary() {
    final mode = _cutMode!;
    final microns = _cutMicrons;
    final active = _activeCut;
    final limits = CuttingLimits.fromSettings(
        _cutSettings, active?.micron ?? microns.firstOrNull ?? 1);
    final run = active?.run;
    final hasPattern = run != null && limits != null;
    final details = hasPattern && _cutDetailsExpanded;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = hasPattern
        ? _cutHasUnplanned && !_variantCutApproved
            ? 'Qolgan metraj uchun en oralig‘iga mos bichim topilmadi.'
            : null
        : _cutStatus(mode, microns, limits);
    final draft = _manualCutDraft;
    final displayed = active ?? (mode == _CutMode.manual ? draft : null);
    if (limits != null && displayed != null &&
        displayed.run.lanes.isNotEmpty && _cutDataReady) {
      return _manualPanel(displayed, limits);
    }
    final toggle = !hasPattern
        ? null
        : () => _updateCut(() => _cutDetailsExpanded = !_cutDetailsExpanded);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Material(
        key: const ValueKey('preparation-cut-summary'),
        color: scheme.surfaceContainer,
        elevation: 4,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Semantics(
                  expanded: toggle == null ? null : details,
                  child: InkWell(
                    onTap: toggle,
                    child: Padding(
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(12, 8, 0, 8),
                      child: Row(children: [
                        Expanded(
                          child: hasPattern
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('${_cutNumber(run.width)} mm',
                                        style: theme.textTheme.titleSmall),
                                    Text(
                                      'Keng rulon yurishi: ${_cutNumber(run.metres)} m',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    if (run.rolls case final rolls?)
                                      Text(rolls.label(_cutNumber),
                                          style: theme.textTheme.labelMedium?.copyWith(
                                              color: scheme.primary)),
                                  ],
                                )
                              : Text(mode.title,
                                  style: theme.textTheme.titleSmall),
                        ),
                        if (toggle != null)
                          Tooltip(
                            message: details
                                ? 'Tafsilotlarni yig‘ish'
                                : 'Bichim tafsilotlari',
                            child: Icon(
                                details
                                    ? Icons.expand_more_rounded
                                    : Icons.expand_less_rounded,
                                size: 20),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
              if (mode == _CutMode.manual)
                NativeBackButtonSlot(
                  tooltip: 'Bichishni yopish',
                  onPressed: _closeCut,
                )
              else
                _cutIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Bichishni yopish',
                  onPressed: _closeCut,
                ),
            ]),
            if (status != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
                child: Text(
                  status,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            if (_cutSettingsError != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => _startCut(mode),
                  child: const Text('Qayta urinish'),
                ),
              ),
            if (_cutDataReady && _variantCutRuns.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _variantButton(),
              ),
            if (details) Flexible(child: _cutDetails(mode, active!, limits)),
          ],
        ),
      ),
    );
  }

  String _cutStatus(_CutMode mode, List<int> microns, CuttingLimits? limits) {
    if (_cutSettingsError != null) return _cutSettingsError!;
    if (_error != null) return _error!;
    if (!_cutDataReady || _cutComputing) return 'Bichish hisoblanmoqda…';
    if (limits == null) {
      return '«Apparat sozlamalari»da apparatning eng kichik va eng katta enini kiriting.';
    }
    if (microns.isEmpty || _rows.isEmpty) {
      return 'Bichish uchun mos buyurtma topilmadi.';
    }
    if (_rows.every((row) => row.remainingMetres != null &&
        row.cuttingMicrons.where(microns.contains).every((m) => row.metresFor(m) == 0))) {
      return 'Bichish uchun qoldiq metraj yo‘q.';
    }
    if (mode == _CutMode.manual && microns.length > 1) {
      return 'Qo‘lda bichish uchun ro‘yxatdagi qalinlik filtrini tanlang.';
    }
    if (mode == _CutMode.selected && _chosenOrders.isEmpty) {
      return 'Birga bichiladigan buyurtmalarni belgilang.';
    }
    if (mode == _CutMode.manual && _manualCutDraft?.run.lanes.isEmpty == true) {
      return 'Buyurtma yonidagi «Kadr»ni bosing.';
    }
    return 'Apparatning ${_cutNumber(limits.minimum)}–'
        '${_cutNumber(limits.maximum)} mm en oralig‘iga mos bichim topilmadi.';
  }

  bool _canFillCutWidth(_MicronRun cut, CuttingLimits limits) =>
      _cutOrders(cut.micron)
          .any((order) => order.width <= limits.maximum - cut.run.width);

  Widget _fillCutWidthButton(int micron, CuttingLimits limits) => TextButton(
        onPressed: () => _setManualLanes(fillCuttingLanes(
          _cutOrders(micron),
          limits,
          pinned: _manualLanes,
          reservedWidth: _manualCutDraft?.run.hadavoyWidth ?? 0,
        )),
        child: const Text('Enni to‘ldirish'),
      );

  double get _cutDetailsMaxHeight => MediaQuery.sizeOf(context).height * 0.29;

  Map<String, Object?> _cutSubmission(_MicronRun cut) {
    final run = cut.run;
    final plan = preparationCuttingPlanPayload(
      materialId: _window!.selectedMaterialId,
      mixedMaterials: _mixedCutting,
      micron: cut.micron,
      run: run,
      widths: {for (final row in _rows) if (row.cuttingWidthMm case final width?) row.id: width},
    );
    // A repeat tap or a missing response for the same plan must not
    // append another entry to the team's queue.
    final previous = {
      for (final row in _rows)
        if (run.lanes.containsKey(row.id) && row.lastJob > 0) row.id: row.lastJob,
    };
    // The same physical cut can be selected in either planning mode.
    final layout = Map.of(plan)..remove('manual_cut');
    final identity = previous.isEmpty ? layout : [layout, previous];
    return {...plan, 'request_id': 'cut-${sha256.convert(utf8.encode(jsonEncode(identity)))}'};
  }

  Future<({String warehouse, PreparationCuttingFormulaChoice formula})?>
      _confirmCut(_MicronRun cut, String? materialId, List<String> warehouses) async {
    if (warehouses.isEmpty) {
      await pickPreparationCuttingWarehouse(context, warehouses);
      return null;
    }
    String? warehouse = warehouses.length == 1 ? warehouses.single : null;
    PreparationCuttingFormulaChoice? formula;
    final material = _materials
        .where((item) => item.materialId == materialId)
        .firstOrNull?.materialName;
    final lanes = _manualGroups(cut.run).fold<int>(0, (sum, group) => sum + group.count);
    return showModalBottomSheet<({String warehouse, PreparationCuttingFormulaChoice formula})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Bichimni topshirish', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text('${material ?? formula?.materialName ?? 'Aralash xomashyo'} · ${cut.micron} µm'),
                Text('${cut.run.lanes.length} ta buyurtma · $lanes ta kadr'),
                for (final lane in cut.run.hadavoy)
                  Text('Hadavoy · ${_cutNumber(lane.width)} mm · ${_cutNumber(lane.metres)} m',
                      style: TextStyle(color: Theme.of(ctx).hadavoyText, fontWeight: FontWeight.w600)),
                Text('Jami ${_cutNumber(cut.run.metres)} m'),
                Text(cut.run.rolls?.label(_cutNumber) ??
                    'Rulon soni belgilanmagan. Bu qalinlik uchun maksimal metraj kiritilmagan.'),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.warehouse_outlined),
                  title: const Text('Tayyor rulonlar ombori'),
                  subtitle: Text(warehouse ?? 'Ombor tanlang'),
                  trailing: warehouses.length == 1 ? null : const Icon(Icons.chevron_right),
                  onTap: warehouses.length == 1 ? null : () async {
                    if (!_current) return;
                    final value = await pickPreparationCuttingWarehouse(ctx, warehouses);
                    if (value != null && ctx.mounted && _current) {
                      update(() => warehouse = value);
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.functions),
                  title: const Text('Formula'),
                  subtitle: Text(formula?.name ?? 'Formula tanlang'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (!_current) return;
                    final value = await showPreparationCuttingFormulaPicker(
                      context: ctx,
                      materialId: materialId,
                      assignedMaterialIds: _materials.map((item) => item.materialId),
                      current: () => _current,
                    );
                    if (value != null && ctx.mounted && _current) {
                      update(() => formula = value);
                    }
                  },
                ),
                FilledButton(
                  onPressed: warehouse == null || formula == null ? null : () =>
                      Navigator.pop(ctx, (warehouse: warehouse!, formula: formula!)),
                  child: const Text('Navbatga topshirish'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Bekor qilish'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitCut(Map<String, Object?> plan) async {
    if (!_current || !_cutDataReady || _submittingCutId != null) return;
    final id = plan['request_id'] as String;
    if (_submittedCutIds.contains(id)) return;
    _updateCut(() => _submittingCutId = id);
    try {
      final cut = _activeCut;
      if (cut == null || _cutSubmission(cut)['request_id'] != id) return;
      final snapshot = await MobileApi.instance.preparationSnapshot();
      if (!mounted || !_current) return;
      final mixed = plan['mixed_materials'] == true;
      final choice = await _confirmCut(cut,
          mixed ? null : plan['material_id'] as String, snapshot.assignedWarehouses);
      if (choice == null || !_current || !_cutDataReady) return;
      final (:warehouse, :formula) = choice;
      final active = _activeCut;
      if (active == null || _cutSubmission(active)['request_id'] != id) return;
      await MobileApi.instance.preparationSubmitCutting({
        ...plan,
        if (mixed) 'material_id': formula.materialId,
        'formula_variant_id': formula.id,
        'warehouse': warehouse,
      });
      if (!mounted || !_current) return;
      _updateCut(() => _submittedCutIds.add(id));
      unawaited(_store.invalidateAfterCut());
      unawaited(_reload(force: true));
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bichim ishchilar navbatiga topshirildi.')));
    } catch (error) {
      if (!mounted || !_current) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          error is MobileApiException ? error.message : 'Bichimni topshirib bo‘lmadi.')));
    } finally {
      if (_current) _updateCut(() => _submittingCutId = null);
    }
  }

  Widget _cutSubmitButton(_MicronRun? active) {
    final plan = active == null ? null : _cutSubmission(active);
    final id = plan?['request_id'];
    final submitted = _submittedCutIds.contains(id);
    return FilledButton(
      key: const ValueKey('preparation-cut-submit'),
      onPressed: plan == null || submitted || _submittingCutId != null
          ? null : () => unawaited(_submitCut(plan)),
      child: Text(submitted ? 'Topshirildi'
          : id != null && _submittingCutId == id ? 'Topshirilmoqda…' : 'Topshirish'),
    );
  }

  List<Widget> _cutInfo(_MicronRun active, CuttingLimits limits) {
    final run = active.run;
    final remainingWidth = limits.maximum - run.width;
    final orderRows = _rows.where((row) => run.lanes.containsKey(row.id));
    final limiting =
        orderRows.where((row) => row.id == run.limitingOrderId).firstOrNull;
    return [
      for (final row in orderRows)
        PreparationCuttingOrderSummary(
          label: _cutOrderLabel(row), lanes: run.lanes[row.id]!,
          width: row.cuttingWidthMm!, metres: run.output(row.id)),
      for (final variant in run.variants)
        _CutDetailLine(
            'Variant', _variantDescription(run, variant)),
      if (limits.extra > 0)
        _CutDetailLine(
            'Qo‘shimcha en', '${_cutNumber(limits.extra)} mm'),
      _CutDetailLine(
        'Apparat eni',
        '${_cutNumber(limits.minimum)}–${_cutNumber(limits.maximum)} mm',
      ),
      _CutDetailLine(remainingWidth < 0 ? 'Ortiqcha en' : 'Maksimumgacha',
          '${_cutNumber(remainingWidth.abs())} mm'),
      if (limiting != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${_cutOrderLabel(limiting)} buyurtmasining qolgan '
            '${_cutNumber(run.output(limiting.id))} m metraji '
            '${_cutNumber(run.lanes[limiting.id]!)} kadrga taqsimlanadi.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
    ];
  }

  Widget _cutDetails(_CutMode mode, _MicronRun active, CuttingLimits limits) {
    final caption = [
      if (mode != _CutMode.manual)
        '${_runIndex + 1}/${_shownCutRuns.length} bichim',
      if (_micron == null) '${active.micron} µm',
    ].join(' · ');
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: _cutDetailsMaxHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 0),
        child: Column(
          key: const ValueKey('preparation-cut-details'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            if (caption.isNotEmpty)
              Row(children: [
                Expanded(child: Text(caption)),
                if (_shownCutRuns.length > 1) ...[
                  _cutIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Oldingi bichim',
                    onPressed: _runIndex == 0
                        ? null
                        : () => _updateCut(() => _runIndex--),
                  ),
                  _cutIconButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Keyingi bichim',
                    onPressed: _runIndex + 1 == _shownCutRuns.length
                        ? null
                        : () => _updateCut(() => _runIndex++),
                  ),
                ],
              ]),
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey(_runIndex),
                primary: false,
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._cutInfo(active, limits),
                    _cutSubmitButton(active),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _cutIconButton({
  required IconData icon,
  required String tooltip,
  required VoidCallback? onPressed,
}) =>
    SizedBox.square(
      dimension: 44,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 20),
      ),
    );

class _CutLaneBadge extends StatelessWidget {
  const _CutLaneBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          '${_cutNumber(count)} kadr',
          style: theme.textTheme.labelSmall
              ?.copyWith(color: theme.colorScheme.onSecondaryContainer),
        ),
      ),
    );
  }
}

class _CutDetailLine extends StatelessWidget {
  const _CutDetailLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      );
}

String _cutOrderLabel(PreparationOrderListRow row) =>
    [row.code, row.title].where((part) => part.isNotEmpty).join(' · ');

String _cutNumber(num value) => preparationCuttingNumber(value);
