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
  List<AdminFabMenuAction> get _cutActions => [
        for (final mode in _CutMode.values)
          AdminFabMenuAction(
              title: mode.title, icon: mode.icon, onTap: () => _startCut(mode)),
      ];

  void _clearCutSelection() {
    _cutRevision++;
    _cutComputing = false;
    _cutRuns = [];
    _manualCutDraft = null;
    _cutHasUnplanned = false;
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
    if (_materialId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bichish uchun xomashyo tabini tanlang.')),
      );
      return;
    }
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
    _manualCutDraft = null;
    _cutHasUnplanned = false;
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

    final lanes = mode == _CutMode.manual
        ? _manualLanes[row.id] ?? 0
        : _activeCut?.run.lanes[row.id] ?? 0;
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
            if (!hasPattern &&
                _cutDataReady &&
                draft != null &&
                limits != null &&
                draft.run.lanes.isNotEmpty &&
                _canFillCutWidth(draft, limits))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _fillCutWidthButton(draft.micron, limits),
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
        onPressed: () => _updateCut(() {
          _manualLanes = fillCuttingLanes(
            _cutOrders(micron),
            limits,
            pinned: _manualLanes,
          );
          _replan();
        }),
        child: const Text('Bo‘sh enni to‘ldirish'),
      );

  double get _cutDetailsMaxHeight => MediaQuery.sizeOf(context).height * 0.29;

  Map<String, Object?> _cutSubmission(_MicronRun cut) {
    final run = cut.run;
    final rows = _rows.where((row) => run.lanes.containsKey(row.id)).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final plan = <String, Object?>{
      'material_id': _window!.selectedMaterialId,
      'micron': cut.micron,
      'width_mm': run.width,
      'parent_metres': run.metres,
      'orders': [
        for (final row in rows)
          {'order_id': row.id, 'width_mm': row.cuttingWidthMm,
            'lanes': run.lanes[row.id], 'metres': run.output(row.id)},
      ],
      'variants': [
        for (final variant in run.variants)
          {'order_id': variant.orderId, 'width_mm': variant.width,
            'lanes': variant.lanes, 'metres_per_lane': variant.metres},
      ],
    };
    // A repeat tap or a missing response for the same approved plan must not
    // append another entry to the team's queue.
    return {...plan, 'request_id': 'cut-${sha256.convert(utf8.encode(jsonEncode(plan)))}'};
  }

  Future<PreparationFormulaCatalogEntry?> _pickCutFormula(String materialId) {
    Future<List<PreparationFormulaCatalogEntry>>? catalogRequest;
    String subtitle(PreparationFormulaCatalogEntry entry) => [
          entry.code,
          if (entry.materialOnly)
            entry.materialName
          else
            entry.setName.isEmpty ? entry.productTitle : entry.setName,
          ...entry.orderCodes,
        ].where((text) => text.isNotEmpty).join(' • ');

    return showModalBottomSheet<PreparationFormulaCatalogEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.32),
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (sheetContext) =>
          M3AsyncPickerSheet<PreparationFormulaCatalogEntry>(
        title: 'Shnek formulasini tanlang',
        hintText: 'Formula nomi, kodi yoki buyurtmani qidirish',
        supportingText: 'Shu xomashyo uchun ulushlari to‘liq formulalar',
        pageSize: 80,
        loadPage: (query, offset, limit) async {
          if (!_current) throw StateError('Akkaunt o‘zgargan');
          try {
            final entries = await (catalogRequest ??=
                MobileApi.instance.preparationFormulaCatalog());
            if (!_current) throw StateError('Akkaunt o‘zgargan');
            return entries
                .where((entry) =>
                    entry.materialId.toLowerCase() == materialId.toLowerCase() &&
                    entry.sharesComplete &&
                    searchMatches(query, [entry.name, subtitle(entry)]))
                .skip(offset)
                .take(limit)
                .toList();
          } catch (_) {
            catalogRequest = null;
            rethrow;
          }
        },
        itemTitle: (entry) => entry.name,
        itemSubtitle: subtitle,
        itemKey: (entry) => entry.id,
        onSelected: (entry) async {
          if (!_current || ModalRoute.of(sheetContext)?.isCurrent != true) {
            return;
          }
          FocusScope.of(sheetContext).unfocus();
          final confirmed = await showM3ConfirmDialog(
            context: sheetContext,
            title: 'Bichimni topshirish',
            message: '«${entry.name}» formulasi bilan bichim ishchilar '
                'navbatiga qo‘shiladi.',
            cancelLabel: 'Bekor qilish',
            confirmLabel: 'Tasdiqlash',
          );
          if (confirmed == true &&
              _current &&
              sheetContext.mounted &&
              ModalRoute.of(sheetContext)?.isCurrent == true) {
            Navigator.of(sheetContext).pop(entry);
          }
        },
      ),
    );
  }

  Future<void> _submitCut(Map<String, Object?> plan) async {
    if (!_current || !_cutDataReady || _submittingCutId != null) return;
    final id = plan['request_id'] as String;
    if (_submittedCutIds.contains(id)) return;
    _updateCut(() => _submittingCutId = id);
    try {
      final formula = await _pickCutFormula(plan['material_id'] as String);
      if (formula == null || !_current) return;
      final active = _activeCut;
      if (active == null || _cutSubmission(active)['request_id'] != id) return;
      await MobileApi.instance.preparationSubmitCutting({
        ...plan,
        'formula_variant_id': formula.id,
      });
      if (!_current) return;
      _updateCut(() => _submittedCutIds.add(id));
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bichim ishchilar navbatiga topshirildi.')));
    } catch (error) {
      if (!_current) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          error is MobileApiException ? error.message : 'Bichimni topshirib bo‘lmadi.')));
    } finally {
      if (_current) _updateCut(() => _submittingCutId = null);
    }
  }

  Widget _cutDetails(_CutMode mode, _MicronRun active, CuttingLimits limits) {
    final run = active.run;
    final remainingWidth = limits.maximum - run.width;
    final canFill = mode == _CutMode.manual && _canFillCutWidth(active, limits);
    final orderRows = _rows.where((row) => run.lanes.containsKey(row.id));
    final limiting =
        orderRows.where((row) => row.id == run.limitingOrderId).firstOrNull;
    final plan = _cutSubmission(active);
    final submissionId = plan['request_id'] as String;
    final submitted = _submittedCutIds.contains(submissionId);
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
                    _CutDetailLine('Maksimumgacha',
                        '${_cutNumber(max(0, remainingWidth))} mm'),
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
                    if (canFill) _fillCutWidthButton(active.micron, limits),
                    FilledButton(
                      key: const ValueKey('preparation-cut-submit'),
                      onPressed: submitted || _submittingCutId != null
                          ? null : () => unawaited(_submitCut(plan)),
                      child: Text(submitted ? 'Topshirildi'
                          : _submittingCutId == submissionId ? 'Topshirilmoqda…' : 'Topshirish'),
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

String _cutNumber(num value) => preparationCuttingNumber(value);
