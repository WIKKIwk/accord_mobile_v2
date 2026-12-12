part of 'opening_wip_screen.dart';

class _OpeningWipWizard extends StatefulWidget {
  const _OpeningWipWizard({
    required this.orders,
    required this.apparatusCatalog,
    required this.queueSnapshot,
    this.progressDriverUrlPicker,
    this.onCreated,
  });
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final AdminApparatusQueueSnapshot queueSnapshot;
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;
  final VoidCallback? onCreated;

  @override
  State<_OpeningWipWizard> createState() => _OpeningWipWizardState();
}

class _OpeningWipRollControllers {
  final meter = TextEditingController();
  final kg = TextEditingController();
  final bobinaKg = TextEditingController();
  final diameter = TextEditingController();
  double? parse(TextEditingController controller) => double.tryParse(
        controller.text.trim().replaceAll(',', '.'),
      );
  String get fingerprint => [
        meter.text.trim(),
        kg.text.trim(),
        bobinaKg.text.trim(),
        diameter.text.trim(),
      ].join(',');

  void dispose() {
    meter.dispose();
    kg.dispose();
    bobinaKg.dispose();
    diameter.dispose();
  }
}

class _OpeningWipWizardState extends State<_OpeningWipWizard> {
  final _formKey = GlobalKey<FormState>();
  final _sourceFieldKey = GlobalKey<FormFieldState<String>>();
  final _rollCountController = TextEditingController(text: '1');
  final List<_OpeningWipRollControllers> _rollControllers = [
    _OpeningWipRollControllers(),
  ];

  ProductionMapSaved? _selectedOrder;
  String _sourceStageNodeId = '';

  AdminOpeningWipQuantityBasis _quantityBasis =
      AdminOpeningWipQuantityBasis.measured;

  AdminOpeningWipRecord? _createdRecord;
  final Set<String> _printedBatchIds = {};
  String _idempotencyKey = '';
  String _idempotencyFingerprint = '';
  String _error = '';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedOrder = widget.orders.isEmpty ? null : widget.orders.first;
    _sourceStageNodeId = _availableSourceStages.isEmpty
        ? ''
        : _availableSourceStages.first.nodeId;
  }

  @override
  void dispose() {
    _rollCountController.dispose();
    for (final controller in _rollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<ProductionMapChainStage> get _availableSourceStages =>
      openingWipSourceStages(_selectedOrder, widget.queueSnapshot.stageStates);

  ProductionMapChainStage? get _selectedSourceStage {
    for (final stage in _availableSourceStages) {
      if (stage.nodeId.trim() == _sourceStageNodeId.trim()) return stage;
    }
    return null;
  }

  String get _sourceApparatus =>
      _selectedSourceStage?.apparatusId?.trim() ?? '';

  AdminApparatus? get _sourceApparatusDefinition {
    for (final apparatus in widget.apparatusCatalog) {
      if (apparatus.id.trim() == _sourceApparatus) return apparatus;
    }
    return null;
  }

  bool get _requiresDiameter =>
      _sourceApparatusDefinition?.operation.trim().toLowerCase() == 'cut';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final order = _selectedOrder;
    final availableSourceStages = _availableSourceStages;
    final requiresDiameter = _requiresDiameter;
    final created = _createdRecord;
    final needsRetry =
        created != null && _printedBatchIds.length < created.batches.length;
    final allPrinted =
        created != null && _printedBatchIds.length >= created.batches.length;
    return PopScope(
      canPop: !_submitting,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.orders.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      context.l10n.adminText(
                        'production.opening_wip.no_eligible',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    key: const ValueKey('opening-wip-fields'),
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      AbsorbPointer(
                        absorbing: _submitting || needsRetry,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: InkWell(
                                key: const ValueKey('opening-wip-order'),
                                onTap: _openOrderPicker,
                                borderRadius: BorderRadius.circular(12),
                                child: InputDecorator(
                                  decoration: _openingWipInputDecoration(
                                    labelText: context.l10n.adminText(
                                      'production.opening_wip.order',
                                    ),
                                  ).copyWith(
                                    suffixIcon: const Icon(
                                      Icons.arrow_drop_down_rounded,
                                    ),
                                  ),
                                  isEmpty: order == null,
                                  child: Text(
                                    order == null
                                        ? context.l10n.adminText(
                                            'production.opening_wip.order',
                                          )
                                        : _orderLabel(order),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodyLarge,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            KeyedSubtree(
                              key: const ValueKey(
                                  'opening-wip-source-apparatus'),
                              child: DropdownButtonFormField<String>(
                                key: _sourceFieldKey,
                                initialValue: _sourceStageNodeId.isEmpty
                                    ? null
                                    : _sourceStageNodeId,
                                decoration: _openingWipInputDecoration(
                                  labelText: context.l10n.adminText(
                                    'production.opening_wip.source_apparatus',
                                  ),
                                ),
                                isExpanded: true,
                                items: [
                                  for (final stage in availableSourceStages)
                                    DropdownMenuItem(
                                      value: stage.nodeId,
                                      child: Text(
                                        stage.displayTitle.trim().isEmpty
                                            ? _apparatusLabel(
                                                stage.apparatusId!)
                                            : stage.displayTitle.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: availableSourceStages.isEmpty
                                    ? null
                                    : (value) {
                                        setState(() {
                                          _sourceStageNodeId = value ?? '';
                                          for (final roll in _rollControllers) {
                                            if (!_requiresDiameter) {
                                              roll.diameter.clear();
                                            }
                                          }
                                        });
                                      },
                                validator: (value) {
                                  if (availableSourceStages.isEmpty) {
                                    return context.l10n.adminText(
                                      'production.opening_wip.location_missing',
                                    );
                                  }
                                  return _requiredText(value);
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const ValueKey('opening-wip-roll-count'),
                              controller: _rollCountController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              decoration: _openingWipInputDecoration(
                                labelText: context.l10n.adminText(
                                  'production.opening_wip.roll_count',
                                ),
                              ),
                              onChanged: _syncRollControllers,
                              validator: (value) {
                                final count = int.tryParse(value?.trim() ?? '');
                                return count == null || count < 1 || count > 500
                                    ? context.l10n.adminText(
                                        'production.opening_wip.invalid_roll_count',
                                      )
                                    : null;
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<
                                AdminOpeningWipQuantityBasis>(
                              key: const ValueKey(
                                'opening-wip-quantity-basis',
                              ),
                              initialValue: _quantityBasis,
                              decoration: _openingWipInputDecoration(
                                labelText: context.l10n.adminText(
                                  'production.opening_wip.quantity_basis',
                                ),
                              ),
                              items: [
                                for (final basis in const [
                                  AdminOpeningWipQuantityBasis.measured,
                                  AdminOpeningWipQuantityBasis.estimated,
                                ])
                                  DropdownMenuItem(
                                    value: basis,
                                    child: Text(
                                      context.l10n.adminText(
                                        'production.opening_wip.basis_${basis.apiValue}',
                                      ),
                                    ),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _quantityBasis = value);
                                }
                              },
                            ),
                            for (var index = 0;
                                index < _rollControllers.length;
                                index++) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  border:
                                      Border.all(color: scheme.outlineVariant),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      context.l10n.adminText(
                                        'production.opening_wip.roll_title',
                                        values: {'index': '${index + 1}'},
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 10),
                                    _metricField(
                                      key: ValueKey(
                                        'opening-wip-roll-meter-$index',
                                      ),
                                      controller: _rollControllers[index].meter,
                                      labelKey:
                                          'production.opening_wip.finished_meter',
                                      unit: 'm',
                                    ),
                                    const SizedBox(height: 10),
                                    _metricField(
                                      key: ValueKey(
                                        'opening-wip-roll-kg-$index',
                                      ),
                                      controller: _rollControllers[index].kg,
                                      labelKey:
                                          'production.opening_wip.finished_kg',
                                      unit: 'kg',
                                    ),
                                    const SizedBox(height: 10),
                                    _metricField(
                                      key: ValueKey(
                                        'opening-wip-roll-bobina-$index',
                                      ),
                                      controller:
                                          _rollControllers[index].bobinaKg,
                                      labelKey:
                                          'production.opening_wip.bobina_kg',
                                      unit: 'kg',
                                    ),
                                    if (requiresDiameter) ...[
                                      const SizedBox(height: 10),
                                      _metricField(
                                        key: ValueKey(
                                          'opening-wip-roll-diameter-$index',
                                        ),
                                        controller:
                                            _rollControllers[index].diameter,
                                        labelKey:
                                            'production.opening_wip.diameter',
                                        unit: 'mm',
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error,
                          key: const ValueKey('opening-wip-error'),
                          style: TextStyle(color: scheme.error),
                        ),
                      ],
                      if (widget.orders.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const ValueKey('opening-wip-submit'),
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.print_rounded),
                          label: Text(
                            created == null || allPrinted
                                ? context.l10n.adminText(
                                    'production.opening_wip.create_print',
                                  )
                                : context.l10n.adminText(
                                    'production.opening_wip.retry_print',
                                    values: {
                                      'printed': _printedBatchIds.length,
                                      'total': created.batches.length,
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openOrderPicker() async {
    if (_submitting || widget.orders.isEmpty) {
      return;
    }
    final picked = await showModalBottomSheet<ProductionMapSaved>(
      context: context,
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.32),
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (context) {
        return M3AsyncPickerSheet<ProductionMapSaved>(
          title: context.l10n.adminText('raw_material.order_select'),
          hintText: context.l10n.adminText('raw_material.order_search'),
          pageSize: 50,
          loadPage: (query, offset, limit) async {
            final filtered =
                filterProductionOrders(orders: widget.orders, query: query);
            return filtered.skip(offset).take(limit).toList(growable: false);
          },
          itemTitle: _orderLabel,
          itemSubtitle: (item) => item.map.id.trim(),
          itemKey: (item) => item.map.id,
          itemSelected: (item) =>
              item.map.id.trim() == _selectedOrder?.map.id.trim(),
          listBuilder:
              (context, orders, scrollController, loadingMore, onItemTap) {
            final snapshot = widget.queueSnapshot;
            return ListView(
              controller: scrollController,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                OpenedOrderList(
                  orders: orders,
                  apparatusCatalog: widget.apparatusCatalog,
                  customerNameByMapId: snapshot.orderCustomers,
                  orderStatusesByOrderId: snapshot.orderStatuses,
                  orderControlsByOrderId: snapshot.orderControls,
                  queueStatesByApparatus: snapshot.queueStates,
                  stageStatesByOrderId: snapshot.stageStates,
                  queueActionControlsByApparatus: snapshot.queueActionControls,
                  visibleOrderIdsByApparatus: snapshot.visibleOrderIds,
                  selectedOrderId: _selectedOrder?.map.id.trim() ?? '',
                  onInfoOrder: onItemTap,
                  onLongPressOrder: (_) {},
                ),
                if (loadingMore)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(child: AppLoadingIndicator()),
                  ),
              ],
            );
          },
          onSelected: (item) => Navigator.of(context).pop(item),
        );
      },
    );
    if (picked == null || !mounted) {
      return;
    }
    _selectOrder(picked);
  }

  void _syncRollControllers(String rawCount) {
    final count = int.tryParse(rawCount.trim());
    if (count == null || count < 1 || count > 500) return;
    setState(() {
      while (_rollControllers.length < count) {
        _rollControllers.add(_OpeningWipRollControllers());
      }
      while (_rollControllers.length > count) {
        _rollControllers.removeLast().dispose();
      }
    });
  }

  void _selectOrder(ProductionMapSaved? order) {
    final sourceStages = openingWipSourceStages(
      order,
      widget.queueSnapshot.stageStates,
    );
    final nextSourceNodeId =
        sourceStages.isEmpty ? '' : sourceStages.first.nodeId;
    setState(() {
      _selectedOrder = order;
      _sourceStageNodeId = nextSourceNodeId;
      for (final roll in _rollControllers) {
        if (!_requiresDiameter) roll.diameter.clear();
      }
    });
    _sourceFieldKey.currentState?.didChange(
      nextSourceNodeId.isEmpty ? null : nextSourceNodeId,
    );
  }

  AdminOpeningWipBatchInput _rollInput(_OpeningWipRollControllers roll) {
    return AdminOpeningWipBatchInput(
      quantityBasis: _quantityBasis,
      finishedGoodsMeter: roll.parse(roll.meter)!,
      finishedGoodsKg: roll.parse(roll.kg)!,
      bobinaKg: roll.parse(roll.bobinaKg)!,
      diameter: _requiresDiameter ? roll.parse(roll.diameter) : null,
    );
  }

  String _currentFingerprint({
    required ProductionMapSaved order,
    required String sourceApparatus,
    required String sourceStageNodeId,
    required int rollCount,
  }) {
    return [
      order.map.id.trim(),
      sourceApparatus,
      sourceStageNodeId,
      '$rollCount',
      _quantityBasis.apiValue,
      _rollControllers.map((roll) => roll.fingerprint).join(';'),
    ].join('|');
  }

  String _submissionIdempotencyKey({
    required ProductionMapSaved order,
    required String sourceApparatus,
    required String sourceStageNodeId,
    required int rollCount,
    bool forceNew = false,
  }) {
    final fingerprint = _currentFingerprint(
      order: order,
      sourceApparatus: sourceApparatus,
      sourceStageNodeId: sourceStageNodeId,
      rollCount: rollCount,
    );
    if (forceNew ||
        _idempotencyKey.isEmpty ||
        _idempotencyFingerprint != fingerprint) {
      _idempotencyFingerprint = fingerprint;
      final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
      _idempotencyKey = 'mobile:opening-wip:$stamp';
    }
    return _idempotencyKey;
  }

  Future<bool> _confirmDuplicateOpeningWip() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('opening-wip-duplicate-confirm'),
        title: Text(
          dialogContext.l10n.adminText(
            'production.opening_wip.duplicate_title',
          ),
        ),
        content: Text(
          dialogContext.l10n.adminText(
            'production.opening_wip.duplicate_body',
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('opening-wip-duplicate-no'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              dialogContext.l10n.adminText(
                'production.opening_wip.duplicate_no',
              ),
            ),
          ),
          FilledButton(
            key: const ValueKey('opening-wip-duplicate-yes'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              dialogContext.l10n.adminText(
                'production.opening_wip.duplicate_yes',
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final created = _createdRecord;
    final needsRetry =
        created != null && _printedBatchIds.length < created.batches.length;
    if (!needsRetry && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final sourceStageNodeId = _sourceFieldKey.currentState?.value?.trim() ?? '';
    ProductionMapChainStage? sourceStage;
    for (final candidate in _availableSourceStages) {
      if (candidate.nodeId.trim() == sourceStageNodeId) {
        sourceStage = candidate;
        break;
      }
    }
    if (!needsRetry && sourceStage == null) {
      setState(() {
        _error = context.l10n.adminText(
          'production.opening_wip.location_missing',
        );
      });
      return;
    }
    var forceNewKey = false;
    if (!needsRetry && created != null) {
      final order = _selectedOrder;
      final selectedSource = sourceStage;
      final rollCount = int.tryParse(_rollCountController.text.trim());
      if (order != null && selectedSource != null && rollCount != null) {
        final fingerprint = _currentFingerprint(
          order: order,
          sourceApparatus: selectedSource.apparatusId!.trim(),
          sourceStageNodeId: selectedSource.nodeId,
          rollCount: rollCount,
        );
        if (fingerprint == _idempotencyFingerprint) {
          final confirmed = await _confirmDuplicateOpeningWip();
          if (!mounted || !confirmed) return;
          forceNewKey = true;
        }
      }
    }
    final printer = await pickProgressPrinter(
      context,
      driverUrlPicker: widget.progressDriverUrlPicker,
    );
    if (!mounted || printer == null) return;
    setState(() {
      _submitting = true;
      _error = '';
    });
    try {
      var record = needsRetry ? created : null;
      if (record == null) {
        final order = _selectedOrder!;
        final selectedSource = sourceStage!;
        final sourceApparatus = selectedSource.apparatusId!.trim();
        final rollCount = int.parse(_rollCountController.text.trim());
        final batches = [
          for (var index = 0; index < rollCount; index++)
            _rollInput(_rollControllers[index]),
        ];
        record = await MobileApi.instance.adminCreateOpeningWip(
          AdminOpeningWipCreateInput(
            idempotencyKey: _submissionIdempotencyKey(
              order: order,
              sourceApparatus: sourceApparatus,
              sourceStageNodeId: selectedSource.nodeId,
              rollCount: rollCount,
              forceNew: forceNewKey,
            ),
            orderId: order.map.id,
            sourceApparatus: sourceApparatus,
            sourceStageNodeId: selectedSource.nodeId,
            batches: batches,
          ),
        );
        if (!mounted) return;
        if (record.intake.sourceApparatus.trim() != sourceApparatus ||
            record.intake.sourceStageNodeId.trim() !=
                selectedSource.nodeId.trim()) {
          throw const MobileApiException(
            code: 'opening_wip_source_mismatch',
            message:
                'Tanlangan chiqish apparati serverda saqlanmadi. QR chop etilmadi.',
          );
        }
        setState(() {
          _createdRecord = record;
          _printedBatchIds.clear();
        });
        widget.onCreated?.call();
      }

      for (final batch in record.batches) {
        if (_printedBatchIds.contains(batch.batchId)) continue;
        await printOpeningWipBatch(batch: batch, printer: printer);
        if (!mounted) return;
        setState(() => _printedBatchIds.add(batch.batchId));
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is MobileApiException
              ? error.message
              : context.l10n.adminText(
                  'production.opening_wip.print_failed',
                  values: {
                    'printed': _printedBatchIds.length,
                    'total': _createdRecord?.batches.length ?? 0,
                  },
                );
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _orderLabel(ProductionMapSaved order) {
    final number = order.map.orderNumber.trim().isEmpty
        ? order.map.id.trim()
        : order.map.orderNumber.trim();
    final title = order.map.title.trim();
    return title.isEmpty ? number : '$number • $title';
  }

  String _apparatusLabel(String apparatusId) {
    return canonicalApparatusDisplayLabel(
      apparatusId,
      widget.apparatusCatalog,
    );
  }

  String? _requiredText(String? value) {
    return value?.trim().isEmpty != false
        ? context.l10n.adminText('production.opening_wip.required')
        : null;
  }

  InputDecoration _openingWipInputDecoration({
    required String labelText,
    String? suffixText,
  }) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, {double width = 1}) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      labelText: labelText,
      suffixText: suffixText,
      border: border(scheme.outline),
      enabledBorder: border(scheme.outline),
      focusedBorder: border(scheme.primary, width: 1.6),
      errorBorder: border(scheme.error, width: 1.2),
      focusedErrorBorder: border(scheme.error, width: 1.4),
    );
  }

  Widget _metricField({
    required Key key,
    required TextEditingController controller,
    required String labelKey,
    required String unit,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: _openingWipInputDecoration(
        labelText: context.l10n.adminText(labelKey),
        suffixText: unit,
      ),
      validator: (value) {
        final parsed = double.tryParse(
          (value ?? '').trim().replaceAll(',', '.'),
        );
        return parsed == null || !parsed.isFinite || parsed <= 0
            ? context.l10n.adminText(
                'production.opening_wip.invalid_quantity',
              )
            : null;
      },
    );
  }
}
