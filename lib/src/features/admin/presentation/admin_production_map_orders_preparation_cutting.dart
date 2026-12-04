part of 'admin_production_map_orders_screen.dart';

enum _CutMode {
  automatic('Avtomatik bichish', Icons.auto_awesome_outlined),
  selected('Tanlanganlardan bichish', Icons.checklist_rounded),
  manual('Qo‘lda bichish', Icons.content_cut);

  const _CutMode(this.title, this.icon);
  final String title;
  final IconData icon;
}

typedef _MicronRun = ({int micron, CuttingRun run});
typedef _CutGroup = ({int micron, CuttingLimits limits, List<CutOrder> orders});

List<_MicronRun> _planCutGroups(List<_CutGroup> groups) => [
      for (final group in groups)
        for (final run in planCuttingRuns(group.orders, group.limits))
          (micron: group.micron, run: run),
    ];

extension _PreparationCutting on _PreparationOrdersListState {
  List<AdminFabMenuAction> get _cutActions => [
        for (final mode in _CutMode.values)
          AdminFabMenuAction(
              title: mode.title, icon: mode.icon, onTap: () => _startCut(mode)),
      ];

  void _clearCutSelection() {
    _cutRevision++;
    _cutComputing = false;
    _cutRuns = [];
    _manualLanes = {};
    _chosenOrders.clear();
    _runIndex = 0;
  }

  Future<void> _startCut(_CutMode mode) async {
    if (!_current) return;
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

  CutOrder? _dimensions(PreparationOrderListRow row) {
    final width = row.cuttingWidthMm;
    final metres = row.cuttingLengthM;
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

  bool get _cutDataReady =>
      _window != null &&
      _window!.nextCursor == null &&
      _window!.total == _rows.length &&
      _error == null &&
      !_loading &&
      !_cutSettingsLoading &&
      _cutSettingsError == null;

  List<CutOrder> _cutOrders(int micron) => [
        for (final row in _rows)
          if (row.cuttingMicrons.contains(micron) &&
              (_cutMode != _CutMode.selected || _chosenOrders.contains(row.id)))
            if (_dimensions(row) case final order?) order,
      ];

  void _replan() {
    if (_cutMode == null) return;
    final revision = ++_cutRevision;
    _cutRuns = [];
    _cutComputing = false;
    if (!_cutDataReady) return;
    final ids = _rows.map((row) => row.id).toSet();
    _chosenOrders.retainAll(ids);
    _manualLanes.removeWhere((id, _) => !ids.contains(id));
    final groups = [
      for (final micron in _cutMicrons)
        if (CuttingLimits.fromSettings(_cutSettings, micron) case final limits?)
          (micron: micron, limits: limits, orders: _cutOrders(micron)),
    ];
    if (_cutMode == _CutMode.manual) {
      if (groups.length == 1) {
        final group = groups.single;
        final run = manualCuttingRun(group.orders, _manualLanes, group.limits);
        _cutRuns = [(micron: group.micron, run: run)];
      }
    } else if (groups.any((g) => g.orders.length > 40)) {
      _cutComputing = true;
      unawaited(compute(_planCutGroups, groups).then((runs) {
        if (!_current || revision != _cutRevision) return;
        _updateCut(() {
          _cutComputing = false;
          _cutRuns = runs;
          _runIndex = min(_runIndex, max(0, runs.length - 1));
        });
      }));
    } else {
      _cutRuns = _planCutGroups(groups);
    }
    _runIndex = min(_runIndex, max(0, _cutRuns.length - 1));
  }

  _MicronRun? get _activeCut =>
      !_cutDataReady || _cutRuns.isEmpty ? null : _cutRuns[_runIndex];

  void _toggleOrder(String id) => _updateCut(() {
        if (!_chosenOrders.remove(id)) _chosenOrders.add(id);
        _runIndex = 0;
        _replan();
      });

  void _adjustLane(String id, int delta) => _updateCut(() {
        final n = (_manualLanes[id] ?? 0) + delta;
        if (n > 0) {
          _manualLanes[id] = n;
        } else {
          _manualLanes.remove(id);
        }
        _replan();
      });

  Widget _cutRow(PreparationOrderListRow row, Widget card) {
    final mode = _cutMode!;
    final active = _activeCut;
    final order = _dimensions(row);
    final thicknesses = row.cuttingMicrons.where(_cutMicrons.contains).toList();
    final eligible = order != null && thicknesses.isNotEmpty;
    final fits = eligible &&
        thicknesses.any((micron) {
          final limits = CuttingLimits.fromSettings(_cutSettings, micron);
          return limits != null && order.width + limits.extra <= limits.maximum;
        });
    final manual = mode == _CutMode.manual && _cutMicrons.length == 1;
    final editable = _cutDataReady &&
        eligible &&
        (mode == _CutMode.manual ? manual && active != null : fits);
    final lanes = active?.run.lanes[row.id] ?? 0;
    final output = active?.run.output(row.id) ?? 0;
    final number = row.orderNumber.isNotEmpty ? row.orderNumber : row.code;
    final info = [
      if (eligible) '${thicknesses.join('/')} µm',
      if (order != null)
        '${_cutNumber(order.width)} mm · ${_cutNumber(order.metres)} m',
    ];
    return Material(
      color: lanes > 0
          ? Theme.of(context).colorScheme.secondaryContainer
          : Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
            onTap: mode == _CutMode.selected && editable
                ? () => _toggleOrder(row.id)
                : null,
            child: card),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              if (mode == _CutMode.selected)
                Checkbox(
                    value: _chosenOrders.contains(row.id),
                    onChanged: editable ? (_) => _toggleOrder(row.id) : null,
                    semanticLabel: '$number buyurtmasini tanlash'),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    if (info.isNotEmpty) Text(info.join(' · ')),
                    if (_cutDataReady && !eligible)
                      Text(order == null
                          ? 'Bichish uchun en yoki metraj kiritilmagan'
                          : 'Bu xomashyo uchun mikron aniqlanmagan')
                    else if (_cutDataReady &&
                        CuttingLimits.fromSettings(
                                _cutSettings, thicknesses.firstOrNull ?? 1) !=
                            null &&
                        !fits)
                      const Text('Apparatning maksimal enidan katta'),
                    if (lanes > 0)
                      Text('$lanes kadr · ${_cutNumber(output)} m chiqadi'),
                  ])),
              if (manual) ...[
                IconButton(
                    tooltip: '$number kadrini kamaytirish',
                    onPressed: editable && lanes > 0
                        ? () => _adjustLane(row.id, -1)
                        : null,
                    icon: const Icon(Icons.remove)),
                Text('$lanes'),
                IconButton(
                    tooltip: '$number kadrini oshirish',
                    onPressed: editable ? () => _adjustLane(row.id, 1) : null,
                    icon: const Icon(Icons.add)),
              ],
            ])),
      ]),
    );
  }

  Widget _cutSummary() {
    final mode = _cutMode!;
    final microns = _cutMicrons;
    final active = _activeCut;
    final limits = CuttingLimits.fromSettings(
        _cutSettings, active?.micron ?? microns.firstOrNull ?? 1);
    final run = active?.run;
    final missing = _cutSettingsError;
    String message;
    if (missing != null) {
      message = missing;
    } else if (_error != null) {
      message = _error!;
    } else if (!_cutDataReady || _cutComputing) {
      message = 'Bichish hisoblanmoqda…';
    } else if (limits == null) {
      message =
          '«Apparat va ishchilar»da apparatning eng kichik va eng katta enini kiriting.';
    } else if (microns.isEmpty || _rows.isEmpty) {
      message = 'Bichish uchun mos buyurtma topilmadi.';
    } else if (mode == _CutMode.manual && microns.length > 1) {
      message = 'Qo‘lda bichish uchun ro‘yxatdagi mikron filtrini tanlang.';
    } else if (mode == _CutMode.selected && _chosenOrders.isEmpty) {
      message = 'Birga bichiladigan buyurtmalarni belgilang.';
    } else if (run == null) {
      message = 'Eni, metraji va mikroni mos buyurtma topilmadi.';
    } else if (run.lanes.isEmpty) {
      message = 'Buyurtma yonidagi + bilan kadr qo‘shing.';
    } else {
      final low = limits.minimum - run.width;
      final high = limits.maximum - run.width;
      final feedback = high < -1e-7
          ? '${_cutNumber(-high)} mm oshdi'
          : low > 1e-7
              ? 'Minimumgacha ${_cutNumber(low)} mm yetmaydi'
              : 'Maksimumgacha ${_cutNumber(max(0, high))} mm';
      message =
          '${_cutNumber(run.width)} mm · $feedback\nKeng rulon: ${_cutNumber(run.metres)} m';
      if (low > 1e-7) {
        message += ' · ${_cutNumber(limits.minimum)} mm en bilan';
      }
    }
    final canFill = mode == _CutMode.manual &&
        limits != null &&
        run != null &&
        run.lanes.isNotEmpty &&
        active != null &&
        _cutOrders(active.micron)
            .any((order) => order.width <= limits.maximum - run.width);
    return ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.32),
        child: Material(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 76, 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(mode.title,
                              style: Theme.of(context).textTheme.titleSmall)),
                      IconButton(
                          tooltip: 'Bichishni yopish',
                          onPressed: () => _updateCut(() {
                                _cutRequest++;
                                _clearCutSelection();
                                _cutMode = null;
                              }),
                          icon: const Icon(Icons.close),
                          visualDensity: VisualDensity.compact),
                    ]),
                    if (limits != null && _cutDataReady)
                      Text(
                          'Apparat ${_cutNumber(limits.minimum)}–${_cutNumber(limits.maximum)} mm'
                          '${limits.extra > 0 ? ' · qo‘shimcha ${_cutNumber(limits.extra)} mm' : ''}'),
                    Text(message,
                        style: run != null &&
                                limits != null &&
                                run.width > limits.maximum
                            ? TextStyle(
                                color: Theme.of(context).colorScheme.error)
                            : null),
                    if (missing != null)
                      TextButton(
                          onPressed: () => _startCut(mode),
                          child: const Text('Qayta urinish')),
                    if (canFill)
                      TextButton(
                          onPressed: () => _updateCut(() {
                                _manualLanes = fillCuttingLanes(
                                    _cutOrders(active.micron), limits,
                                    pinned: _manualLanes);
                                _replan();
                              }),
                          child: const Text('Bo‘sh enni to‘ldirish')),
                    if (active != null &&
                        mode != _CutMode.manual &&
                        run != null)
                      Row(children: [
                        if (_cutRuns.length > 1)
                          IconButton(
                              tooltip: 'Oldingi bichim',
                              onPressed: _runIndex == 0
                                  ? null
                                  : () => _updateCut(() => _runIndex--),
                              icon: const Icon(Icons.chevron_left)),
                        Flexible(
                            child: Text(
                                '${active.micron} µm · ${_runIndex + 1}/${_cutRuns.length} bichim')),
                        if (_cutRuns.length > 1)
                          IconButton(
                              tooltip: 'Keyingi bichim',
                              onPressed: _runIndex + 1 >= _cutRuns.length
                                  ? null
                                  : () => _updateCut(() => _runIndex++),
                              icon: const Icon(Icons.chevron_right)),
                      ]),
                  ]),
            )));
  }
}

String _cutNumber(double value) =>
    formatQuantity(value, decimalPlaces: 3, trimTrailingZeros: true);
