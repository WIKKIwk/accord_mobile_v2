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
typedef _CutGroup = ({
  int micron,
  CuttingLimits limits,
  List<CutOrder> orders,
  Set<double> variantWidths,
});
typedef _CutPlan = ({List<_MicronRun> regular, List<_MicronRun> withVariants});

_CutPlan _planCutGroups(
    ({List<_CutGroup> groups, double budget, bool selected}) input) {
  final regular = <_MicronRun>[];
  final withVariants = <_MicronRun>[];
  var budget = input.budget;
  var fits = true;
  for (final group in input.groups) {
    final runs = planCuttingRuns(group.orders, group.limits);
    regular.addAll(runs.map((run) => (micron: group.micron, run: run)));
    final proposed = planCuttingVariants(group.orders, group.limits, runs,
        variantWidths: group.variantWidths,
        budget: budget,
        selected: input.selected);
    withVariants
        .addAll(proposed.map((run) => (micron: group.micron, run: run)));
    fits = fits &&
        proposed.every((run) =>
            run.width >= group.limits.minimum - 1e-7 &&
            run.width <= group.limits.maximum + 1e-7);
    budget = max(0.0,
        budget - proposed.fold(0.0, (sum, run) => sum + run.variantMetres));
  }
  return (
    regular: regular,
    withVariants: fits && budget < input.budget ? withVariants : [],
  );
}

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
    _variantCutRuns = [];
    _variantCutApproved = false;
    _manualLanes = {};
    _chosenOrders.clear();
    _editingCutOrderId = null;
    _cutDetailsExpanded = false;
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

  List<CutOrder> _cutOrders(int micron, {bool selectionOnly = true}) => [
        for (final row in _rows)
          if (row.cuttingMicrons.contains(micron) &&
              (!selectionOnly ||
                  _cutMode != _CutMode.selected ||
                  _chosenOrders.contains(row.id)))
            if (_dimensions(row) case final order?) order,
      ];

  void _replan() {
    if (_cutMode == null) return;
    final revision = ++_cutRevision;
    _cutRuns = [];
    _variantCutRuns = [];
    _variantCutApproved = false;
    _cutComputing = false;
    if (!_cutDataReady) return;
    final ids = _rows.map((row) => row.id).toSet();
    _chosenOrders.retainAll(ids);
    _manualLanes.removeWhere((id, _) => !ids.contains(id));
    if (!ids.contains(_editingCutOrderId)) _editingCutOrderId = null;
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
        final run = manualCuttingRun(group.orders, _manualLanes, group.limits);
        _cutRuns = [(micron: group.micron, run: run)];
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
          _variantCutRuns = plan.withVariants;
          _runIndex = min(_runIndex, max(0, _cutRuns.length - 1));
        });
      }));
    } else {
      final plan = _planCutGroups(input);
      _cutRuns = plan.regular;
      _variantCutRuns = plan.withVariants;
    }
    _runIndex = min(_runIndex, max(0, _cutRuns.length - 1));
  }

  List<_MicronRun> get _shownCutRuns =>
      _variantCutApproved ? _variantCutRuns : _cutRuns;

  _MicronRun? get _activeCut =>
      !_cutDataReady || _shownCutRuns.isEmpty ? null : _shownCutRuns[_runIndex];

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
      '${_cutNumber(start)} m da bobina almashtiriladi',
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

  void _adjustLane(String id, int delta) => _updateCut(() {
        final n = (_manualLanes[id] ?? 0) + delta;
        if (n > 0) {
          _manualLanes[id] = n;
        } else {
          _manualLanes.remove(id);
        }
        _replan();
      });

  ({Widget? trailing, VoidCallback? onTap}) _cutControls(
      PreparationOrderListRow row) {
    final mode = _cutMode;
    if (mode == null) return (trailing: null, onTap: () => _showDetail(row));

    final active = _activeCut;
    final lanes = active?.run.lanes[row.id] ?? 0;
    final badge = lanes > 0 ? _CutLaneBadge(lanes) : null;
    if (mode == _CutMode.automatic) return (trailing: badge, onTap: null);

    final order = _dimensions(row);
    final microns = _cutMicrons;
    final matchingMicrons = row.cuttingMicrons.where(microns.contains);
    final number = row.orderNumber.isNotEmpty ? row.orderNumber : row.code;
    final unavailable = _cutDataReady
        ? order == null
            ? 'Bichish uchun en yoki metraj kiritilmagan'
            : matchingMicrons.isEmpty
                ? 'Bu xomashyo uchun mikron aniqlanmagan'
                : null
        : null;

    if (mode == _CutMode.selected) {
      final fits = order != null &&
          matchingMicrons.any((micron) {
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

    if (active == null) return (trailing: null, onTap: null);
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
    final isEditing = _editingCutOrderId == row.id;
    void edit() =>
        _updateCut(() => _editingCutOrderId = isEditing ? null : row.id);
    return (
      trailing: isEditing
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              _cutIconButton(
                icon: Icons.remove_rounded,
                tooltip: '$number kadrini kamaytirish',
                onPressed: lanes > 0 ? () => _adjustLane(row.id, -1) : null,
              ),
              Text(_cutNumber(lanes)),
              _cutIconButton(
                icon: Icons.add_rounded,
                tooltip: '$number kadrini oshirish',
                onPressed: () => _adjustLane(row.id, 1),
              ),
            ])
          : Tooltip(
              message: '$number kadrlarini tahrirlash',
              child: TextButton(
                style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: edit,
                child: lanes == 0
                    ? const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add_rounded, size: 16),
                        Text('Kadr'),
                      ])
                    : badge!,
              ),
            ),
      onTap: edit,
    );
  }

  Widget _cutSummary() {
    final mode = _cutMode!;
    final microns = _cutMicrons;
    final active = _activeCut;
    final limits = CuttingLimits.fromSettings(
        _cutSettings, active?.micron ?? microns.firstOrNull ?? 1);
    final run = active?.run;
    final hasPattern = run != null && run.lanes.isNotEmpty && limits != null;
    final details = hasPattern && _cutDetailsExpanded;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final limitNotice = hasPattern ? _cutLimitWarning(run, limits) : null;
    final heading = hasPattern
        ? '${_cutNumber(run.width)} mm · ${_cutNumber(run.metres)} m'
        : mode.title;
    final status = hasPattern ? limitNotice : _cutStatus(mode, microns, limits);
    final toggle = !hasPattern
        ? null
        : () => _updateCut(() => _cutDetailsExpanded = !_cutDetailsExpanded);

    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 8,
        end: appNavigationBarPrimaryButtonSize + 24,
        bottom: 8,
      ),
      child: Material(
        key: const ValueKey('preparation-cut-summary'),
        color: scheme.surfaceContainer,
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
                          child:
                              Text(heading, style: theme.textTheme.titleSmall),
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
              _cutIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Bichishni yopish',
                onPressed: () => _updateCut(() {
                  _cutRequest++;
                  _clearCutSelection();
                  _cutMode = null;
                }),
              ),
            ]),
            if (status != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 8),
                child: Text(
                  status,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: hasPattern ? scheme.error : scheme.onSurfaceVariant,
                  ),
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
            if (hasPattern && _variantCutRuns.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _variantCutApproved
                      ? () => _updateCut(() {
                            _variantCutApproved = false;
                            _runIndex = 0;
                          })
                      : _reviewCutVariants,
                  child: Text(_variantCutApproved
                      ? 'Variantsiz rejaga qaytish'
                      : 'Variantli bichimni ko‘rish'),
                ),
              ),
            if (details) _cutDetails(mode, active!, limits),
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
      return '«Apparat va ishchilar»da apparatning eng kichik va eng katta enini kiriting.';
    }
    if (microns.isEmpty || _rows.isEmpty) {
      return 'Bichish uchun mos buyurtma topilmadi.';
    }
    if (mode == _CutMode.manual && microns.length > 1) {
      return 'Qo‘lda bichish uchun ro‘yxatdagi mikron filtrini tanlang.';
    }
    if (mode == _CutMode.selected && _chosenOrders.isEmpty) {
      return 'Birga bichiladigan buyurtmalarni belgilang.';
    }
    if (_activeCut == null) {
      return 'Eni, metraji va mikroni mos buyurtma topilmadi.';
    }
    return 'Buyurtma yonidagi «Kadr»ni bosing.';
  }

  String? _cutLimitWarning(CuttingRun run, CuttingLimits limits) {
    final gap = limits.maximum - run.width;
    if (gap < -1e-7) return 'Maksimumdan ${_cutNumber(-gap)} mm oshdi';
    final shortage = limits.minimum - run.width;
    if (shortage > 1e-7) {
      return 'Minimumgacha ${_cutNumber(shortage)} mm yetmaydi';
    }
    return null;
  }

  Widget _cutDetails(_CutMode mode, _MicronRun active, CuttingLimits limits) {
    final run = active.run;
    final remainingWidth = limits.maximum - run.width;
    final canFill = mode == _CutMode.manual &&
        _cutOrders(active.micron).any((order) => order.width <= remainingWidth);
    final orderRows = _rows.where((row) => run.lanes.containsKey(row.id));
    final limiting =
        orderRows.where((row) => row.id == run.limitingOrderId).firstOrNull;
    final caption = [
      if (mode != _CutMode.manual)
        '${_runIndex + 1}/${_shownCutRuns.length} bichim',
      if (_micron == null) '${active.micron} µm',
    ].join(' · ');
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.29),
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
                    for (final row in orderRows)
                      _CutDetailLine(
                        _cutOrderLabel(row),
                        '${_cutNumber(run.lanes[row.id]!)} × ${_cutNumber(row.cuttingWidthMm!)} mm'
                        ' → ${_cutNumber(run.output(row.id))} m',
                      ),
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
                    if (remainingWidth >= -1e-7)
                      _CutDetailLine('Maksimumgacha',
                          '${_cutNumber(max(0, remainingWidth))} mm'),
                    if (run.width < limits.minimum - 1e-7)
                      _CutDetailLine(
                          'Keng rulon eni', '${_cutNumber(limits.minimum)} mm'),
                    if (limiting != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${_cutOrderLabel(limiting)} buyurtmasining qolgan '
                          '${_cutNumber(run.output(limiting.id))} m metraji '
                          '${_cutNumber(run.lanes[limiting.id]!)} kadrga taqsimlanadi. '
                          'Shu bichimda keng rulon ${_cutNumber(run.metres)} m yuradi.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (canFill)
                      TextButton(
                        onPressed: () => _updateCut(() {
                          _manualLanes = fillCuttingLanes(
                            _cutOrders(active.micron),
                            limits,
                            pinned: _manualLanes,
                          );
                          _replan();
                        }),
                        child: const Text('Bo‘sh enni to‘ldirish'),
                      ),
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

final _cutThousands = RegExp(r'\B(?=(?:\d{3})+$)');

String _cutNumber(num value) {
  final parts = formatQuantity(value.toDouble(),
          decimalPlaces: 3, trimTrailingZeros: true)
      .split('.');
  parts[0] = parts[0].replaceAll(_cutThousands, '\u202f');
  return parts.join('.');
}
