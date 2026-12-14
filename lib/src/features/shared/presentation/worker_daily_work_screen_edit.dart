part of 'worker_daily_work_screen.dart';

class _DailyWorkWipEditDialogState extends State<_DailyWorkWipEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _meter;
  late final TextEditingController _kg;
  late final TextEditingController _bobina;
  late final TextEditingController _diameter;
  late final TextEditingController _returnInk;
  late final TextEditingController _printLeftover;
  late final TextEditingController _filmLeftover;
  late final TextEditingController _rezkaBosmaWaste;
  late final TextEditingController _rezkaLaminationWaste;
  late final TextEditingController _rezkaEdgeWaste;
  late final TextEditingController _totalWaste;
  late final TextEditingController _description;

  AdminProgressBatch get _batch => widget.batch;
  bool get _isPechat => widget.operation.trim().toLowerCase() == 'print';
  bool get _isLaminatsiya => apparatusUsesLaminationWorkflow(widget.operation);
  bool get _isRezka => widget.operation.trim().toLowerCase() == 'cut';
  bool get _includesBobinaInNet =>
      _isRezka && _batch.payloadJson['include_bobina_in_net'] == true;
  bool get _showStandardWeights => _isPechat || _isLaminatsiya || _isRezka;
  bool get _showTotalWaste => _batch.totalWaste != null;
  bool get _showRezkaWaste =>
      _isRezka &&
      [
        _batch.totalWaste,
        _batch.rezkaBosmaWaste,
        _batch.rezkaLaminationWaste,
        _batch.rezkaEdgeWaste,
      ].any((value) => value != null);

  @override
  void initState() {
    super.initState();
    _meter = _numberController(_batch.finishedGoodsMeter ?? _batch.producedQty);
    _kg = _numberController(_batch.finishedGoodsKg);
    _bobina = _numberController(_batch.bobinaKg);
    _diameter = _numberController(_batch.diameter);
    _returnInk = _numberController(_batch.returnInkKg);
    _printLeftover = _numberController(_batch.laminationPrintLeftoverRolls);
    _filmLeftover = _numberController(_batch.laminationFilmLeftoverRolls);
    _rezkaBosmaWaste = _numberController(_batch.rezkaBosmaWaste);
    _rezkaLaminationWaste = _numberController(_batch.rezkaLaminationWaste);
    _rezkaEdgeWaste = _numberController(_batch.rezkaEdgeWaste);
    _totalWaste = _numberController(_batch.totalWaste);
    _description = TextEditingController(text: _batch.description);
  }

  TextEditingController _numberController(double? value) =>
      TextEditingController(
          text: value == null ? '' : formatRawQuantity(value));

  @override
  void dispose() {
    _description.dispose();
    _totalWaste.dispose();
    _rezkaEdgeWaste.dispose();
    _rezkaLaminationWaste.dispose();
    _rezkaBosmaWaste.dispose();
    _filmLeftover.dispose();
    _printLeftover.dispose();
    _returnInk.dispose();
    _diameter.dispose();
    _bobina.dispose();
    _kg.dispose();
    _meter.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  Widget _quantityField({
    required TextEditingController controller,
    required String label,
    required String suffix,
    bool requiredField = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) {
          return requiredField
              ? context.l10n.productionText(
                  'worker.daily.required_field',
                  values: {'label': label},
                )
              : null;
        }
        final parsed = double.tryParse(text.replaceAll(',', '.'));
        if (parsed == null || !parsed.isFinite || parsed <= 0) {
          return context.l10n.productionText(
            'worker.daily.positive_number',
          );
        }
        if (identical(controller, _bobina) &&
            bobinaExceedsGross(
              correctedRollGrossKg(
                previousFinishedGoodsKg: _batch.finishedGoodsKg,
                finishedGoodsKg: _parse(_kg),
                previousGrossQty: _batch.payloadJson['gross_qty'],
              ),
              parsed,
            )) {
          return context.l10n.productionText(
            'worker.progress.qty.bobina_exceeds_gross',
          );
        }
        return null;
      },
    );
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final meter = _parse(_meter)!;
    Navigator.of(context).pop(
      _DailyWorkWipCorrectionDraft(
        producedQty: meter,
        uom: _batch.uom.trim().isEmpty ? 'm' : _batch.uom.trim(),
        returnInkKg: _parse(_returnInk),
        laminationPrintLeftoverRolls: _parse(_printLeftover),
        laminationFilmLeftoverRolls: _parse(_filmLeftover),
        rezkaBosmaWaste: _parse(_rezkaBosmaWaste),
        rezkaLaminationWaste: _parse(_rezkaLaminationWaste),
        rezkaEdgeWaste: _parse(_rezkaEdgeWaste),
        totalWaste: _parse(_totalWaste),
        finishedGoodsKg: _parse(_kg),
        bobinaKg: _parse(_bobina),
        finishedGoodsMeter: meter,
        diameter: _parse(_diameter),
        description: _description.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          maxWidth: 480,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.edit_rounded, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n
                              .productionText('worker.daily.edit.title'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        UrduAwareText(
                          '${_dailyWorkProductTitle(_batch, 0)} • ${_dailyWorkDisplayCode(_batch)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _quantityField(
                          controller: _meter,
                          label: context.l10n.productionText(
                            _showStandardWeights
                                ? 'worker.daily.field.length'
                                : 'worker.daily.field.quantity',
                          ),
                          suffix: _batch.uom.trim().isEmpty
                              ? 'm'
                              : _batch.uom.trim(),
                          requiredField: true,
                        ),
                        if (_showStandardWeights) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _kg,
                            label: context.l10n.productionText(
                              'worker.daily.field.weight',
                            ),
                            suffix: 'kg',
                            requiredField: true,
                          ),
                          if (!_includesBobinaInNet) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _bobina,
                            label: context.l10n.productionText(
                              'worker.daily.field.roll',
                            ),
                            suffix: 'kg',
                            requiredField: true,
                          ),
                          ],
                        ],
                        if (_isRezka) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _diameter,
                            label: context.l10n.productionText(
                              'worker.daily.field.diameter',
                            ),
                            suffix: 'mm',
                            requiredField: true,
                          ),
                        ],
                        if (_isPechat && _batch.returnInkKg != null) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _returnInk,
                            label: context.l10n.productionText(
                              'worker.daily.field.returned_ink',
                            ),
                            suffix: 'kg',
                            requiredField: true,
                          ),
                        ],
                        if (_isLaminatsiya &&
                            _batch.laminationPrintLeftoverRolls != null) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _printLeftover,
                            label: context.l10n.productionText(
                              'worker.daily.field.print_leftover',
                            ),
                            suffix: 'ta',
                            requiredField: true,
                          ),
                        ],
                        if (_isLaminatsiya &&
                            _batch.laminationFilmLeftoverRolls != null) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _filmLeftover,
                            label: context.l10n.productionText(
                              'worker.daily.field.film_leftover',
                            ),
                            suffix: 'ta',
                            requiredField: true,
                          ),
                        ],
                        if (_showTotalWaste) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _totalWaste,
                            label: context.l10n.productionText(
                              'worker.daily.field.total_waste',
                            ),
                            suffix: 'kg',
                            requiredField: true,
                          ),
                        ],
                        if (_showRezkaWaste) ...[
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _rezkaBosmaWaste,
                            label: context.l10n.productionText(
                              'worker.daily.field.print_waste',
                            ),
                            suffix: 'kg',
                          ),
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _rezkaLaminationWaste,
                            label: context.l10n.productionText(
                              'worker.daily.field.lamination_waste',
                            ),
                            suffix: 'kg',
                          ),
                          const SizedBox(height: 10),
                          _quantityField(
                            controller: _rezkaEdgeWaste,
                            label: context.l10n.productionText(
                              'worker.daily.field.edge_waste',
                            ),
                            suffix: 'kg',
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _description,
                          minLines: 2,
                          maxLines: 4,
                          decoration: InputDecoration(
                            labelText: context.l10n.productionText(
                              'worker.daily.field.note',
                            ),
                            alignLabelWithHint: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        context.l10n.productionText('worker.action.cancel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('daily-work-wip-edit-save'),
                      onPressed: _submit,
                      child: Text(context.l10n.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyWorkCorrectionReasonDialog extends StatefulWidget {
  const _DailyWorkCorrectionReasonDialog();

  @override
  State<_DailyWorkCorrectionReasonDialog> createState() =>
      _DailyWorkCorrectionReasonDialogState();
}
