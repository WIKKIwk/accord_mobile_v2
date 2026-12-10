part of 'admin_production_map_orders_screen.dart';

class _RezkaFrameInput {
  const _RezkaFrameInput({
    this.meterQty,
    this.kgQty,
    this.bobinaKg,
    this.diameter,
    this.issueNote = '',
    this.peremotkaReason = '',
  });
  final double? meterQty;
  final double? kgQty;
  final double? bobinaKg;
  final double? diameter;
  final String issueNote;
  final String peremotkaReason;
  bool get isIssue => issueNote.trim().isNotEmpty;
  Map<String, dynamic> toJson() => {
        if (meterQty != null) 'produced_qty': meterQty,
        if (kgQty != null) 'gross_qty': kgQty,
        if (kgQty != null) 'finished_goods_kg': kgQty,
        if (meterQty != null) 'finished_goods_meter': meterQty,
        if (bobinaKg != null) 'bobina_kg': bobinaKg,
        if (diameter != null) 'diameter': diameter,
        if (issueNote.trim().isNotEmpty) 'issue_note': issueNote.trim(),
        if (peremotkaReason.isNotEmpty) 'peremotka_reason': peremotkaReason,
      };
}

class _RezkaFrameControllers {
  final meter = TextEditingController();
  final meterFocusNode = FocusNode();
  final kg = TextEditingController();
  final kgFocusNode = FocusNode();
  final bobina = TextEditingController();
  final bobinaFocusNode = FocusNode();
  final diameter = TextEditingController();
  final diameterFocusNode = FocusNode();
  final issueNote = TextEditingController();

  void dispose() {
    issueNote.dispose();
    meter.dispose();
    meterFocusNode.dispose();
    kg.dispose();
    kgFocusNode.dispose();
    bobina.dispose();
    bobinaFocusNode.dispose();
    diameter.dispose();
    diameterFocusNode.dispose();
  }
}

class _RezkaPrintRequest {
  const _RezkaPrintRequest({required this.index, this.input});

  final int index;
  final _RezkaFrameInput? input;
}

class _ProgressQtyInput {
  const _ProgressQtyInput({
    this.meterQty,
    this.kgQty,
    this.bobinaKg,
    this.diameter,
    this.returnInkKg,
    this.laminationPrintLeftoverRolls,
    this.laminationFilmLeftoverRolls,
    this.rezkaBosmaWaste,
    this.rezkaLaminationWaste,
    this.rezkaEdgeWaste,
    this.totalWaste,
    this.finishedGoodsKg,
    this.finishedGoodsMeter,
    this.returnedPaintItems = const [],
    this.returnedPaintImageId = '',
    this.description = '',
    this.isIssue = false,
    this.fullCompletionReportRequired = false,
    this.closingOutputBatchId = '',
    this.rezkaFrames = const [],
    this.rezkaOutputCycle = '',
    this.rezkaRecordedFrameCount = 0,
  });
  final double? meterQty;
  final double? kgQty;
  final double? bobinaKg;
  final double? diameter;
  final double? returnInkKg;
  final double? laminationPrintLeftoverRolls;
  final double? laminationFilmLeftoverRolls;
  final double? rezkaBosmaWaste;
  final double? rezkaLaminationWaste;
  final double? rezkaEdgeWaste;
  final double? totalWaste;
  final double? finishedGoodsKg;
  final double? finishedGoodsMeter;
  final List<ReturnedPaintItemInput> returnedPaintItems;
  final String returnedPaintImageId;
  final String description;
  final bool isIssue;
  final bool fullCompletionReportRequired;
  final String closingOutputBatchId;
  final List<_RezkaFrameInput> rezkaFrames;
  final String rezkaOutputCycle;
  final int rezkaRecordedFrameCount;
}

Future<_ProgressQtyInput?> _showProgressQtyDialog(
  BuildContext context,
  String action, {
  required ProductionMapSaved order,
  required String apparatus,
  required bool isBosma,
  required bool isLaminatsiya,
  required bool isRezka,
  List<AdminApparatus> apparatusCatalog = const [],
  ReturnedPaintDraft? returnedPaintDraft,
  bool fullCompletionReportRequired = false,
  String closingOutputBatchId = '',
  bool rezkaTotalWasteOnlyReport = false,
  bool workerHandoff = false,
  bool removeRollFromApparatus = false,
  bool astatkaReport = false,
  AdminLaminationAstatkaSnapshot? laminationAstatka,
  bool freezeRequestSafeStop = false,
  String stageNodeId = '',
  List<int> rezkaOutputKadrCounts = const [],
  AdminRezkaOutputReport? rezkaOutputReport,
  ValueChanged<AdminRezkaOutputReport>? onRezkaOutputReportChanged,
  Future<AdminRezkaOutputReport?> Function()? reloadRezkaOutputReport,
  Future<void> Function(_ProgressQtyInput)? submitRezkaProgress,
  Future<String?> Function(BuildContext)? progressDriverUrlPicker,
}) async {
  final draft = returnedPaintDraft ??
      await ReturnedPaintDraftStore.instance.load(
        scope: '${returnedPaintWorkerDraftScope(
          actorRef: AppSession.instance.profile?.ref ?? '',
          orderId: order.map.id,
          apparatus: apparatus,
        )}${astatkaReport && isBosma ? ':astatka' : ''}',
      );
  if (!context.mounted) return null;
  return showDialog<_ProgressQtyInput>(
    context: context,
    barrierColor: Colors.black54,
    barrierDismissible: false,
    builder: (context) => _ProgressQtyDialog(
      action: action,
      order: order,
      apparatus: apparatus,
      apparatusCatalog: apparatusCatalog,
      isBosma: isBosma,
      isLaminatsiya: isLaminatsiya,
      isRezka: isRezka,
      returnedPaintDraft: draft,
      fullCompletionReportRequired: fullCompletionReportRequired,
      closingOutputBatchId: closingOutputBatchId,
      rezkaTotalWasteOnlyReport: rezkaTotalWasteOnlyReport,
      workerHandoff: workerHandoff,
      removeRollFromApparatus: removeRollFromApparatus,
      astatkaReport: astatkaReport,
      laminationAstatka: laminationAstatka,
      freezeRequestSafeStop: freezeRequestSafeStop,
      stageNodeId: stageNodeId,
      rezkaOutputKadrCounts: rezkaOutputKadrCounts,
      rezkaOutputReport: rezkaOutputReport,
      onRezkaOutputReportChanged: onRezkaOutputReportChanged,
      reloadRezkaOutputReport: reloadRezkaOutputReport,
      submitRezkaProgress: submitRezkaProgress,
      progressDriverUrlPicker: progressDriverUrlPicker,
    ),
  );
}

Future<_ProgressQtyInput?> _showProgressQtyDialogForApparatus(
  BuildContext context, {
  required String action,
  required AdminApparatus? apparatus,
  required ProductionMapSaved order,
  List<AdminApparatus> apparatusCatalog = const [],
  ReturnedPaintDraft? returnedPaintDraft,
  bool fullCompletionReportRequired = false,
  String closingOutputBatchId = '',
  bool rezkaTotalWasteOnlyReport = false,
  bool workerHandoff = false,
  bool removeRollFromApparatus = false,
  bool astatkaReport = false,
  AdminLaminationAstatkaSnapshot? laminationAstatka,
  bool freezeRequestSafeStop = false,
  String stageNodeId = '',
  List<int> rezkaOutputKadrCounts = const [],
  AdminRezkaOutputReport? rezkaOutputReport,
  ValueChanged<AdminRezkaOutputReport>? onRezkaOutputReportChanged,
  Future<AdminRezkaOutputReport?> Function()? reloadRezkaOutputReport,
  Future<void> Function(_ProgressQtyInput)? submitRezkaProgress,
  Future<String?> Function(BuildContext)? progressDriverUrlPicker,
}) {
  final apparatusId = apparatus?.id ?? '';
  apparatus = productionMapWorkflowApparatus(order.map, apparatus);
  final operation = apparatus?.operation.trim() ?? '';
  return _showProgressQtyDialog(
    context,
    action,
    order: order,
    apparatus: apparatusId,
    apparatusCatalog: apparatusCatalog,
    isBosma: operation == 'print',
    isLaminatsiya: apparatus?.usesLaminationWorkflow ?? false,
    isRezka: operation == 'cut',
    returnedPaintDraft: returnedPaintDraft,
    fullCompletionReportRequired: fullCompletionReportRequired,
    closingOutputBatchId: closingOutputBatchId,
    rezkaTotalWasteOnlyReport: rezkaTotalWasteOnlyReport,
    workerHandoff: workerHandoff,
    removeRollFromApparatus: removeRollFromApparatus,
    astatkaReport: astatkaReport,
    laminationAstatka: laminationAstatka,
    freezeRequestSafeStop: freezeRequestSafeStop,
    stageNodeId: stageNodeId,
    rezkaOutputKadrCounts: rezkaOutputKadrCounts,
    rezkaOutputReport: rezkaOutputReport,
    onRezkaOutputReportChanged: onRezkaOutputReportChanged,
    reloadRezkaOutputReport: reloadRezkaOutputReport,
    submitRezkaProgress: submitRezkaProgress,
    progressDriverUrlPicker: progressDriverUrlPicker,
  );
}

Widget _progressQtySectionLabel(BuildContext context, String label) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: theme.textTheme.labelLarge?.copyWith(
        color: scheme.primary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _ProgressQtyDialog extends StatefulWidget {
  const _ProgressQtyDialog({
    required this.action,
    required this.order,
    required this.apparatus,
    this.apparatusCatalog = const [],
    required this.isBosma,
    required this.isLaminatsiya,
    required this.isRezka,
    required this.returnedPaintDraft,
    required this.fullCompletionReportRequired,
    required this.closingOutputBatchId,
    required this.rezkaTotalWasteOnlyReport,
    required this.workerHandoff,
    required this.removeRollFromApparatus,
    required this.astatkaReport,
    this.laminationAstatka,
    required this.freezeRequestSafeStop,
    this.stageNodeId = '',
    required this.rezkaOutputKadrCounts,
    this.rezkaOutputReport,
    this.onRezkaOutputReportChanged,
    this.reloadRezkaOutputReport,
    this.submitRezkaProgress,
    this.progressDriverUrlPicker,
  });
  final String action;
  final ProductionMapSaved order;
  final String apparatus;
  final List<AdminApparatus> apparatusCatalog;
  final bool isBosma;
  final bool isLaminatsiya;
  final bool isRezka;
  final ReturnedPaintDraft returnedPaintDraft;
  final bool fullCompletionReportRequired;
  final String closingOutputBatchId;
  final bool rezkaTotalWasteOnlyReport;
  final bool workerHandoff;
  final bool removeRollFromApparatus;
  final bool astatkaReport;
  final AdminLaminationAstatkaSnapshot? laminationAstatka;
  final bool freezeRequestSafeStop;
  final String stageNodeId;
  final List<int> rezkaOutputKadrCounts;
  final AdminRezkaOutputReport? rezkaOutputReport;
  final ValueChanged<AdminRezkaOutputReport>? onRezkaOutputReportChanged;
  final Future<AdminRezkaOutputReport?> Function()? reloadRezkaOutputReport;
  final Future<void> Function(_ProgressQtyInput)? submitRezkaProgress;
  final Future<String?> Function(BuildContext)? progressDriverUrlPicker;

  @override
  State<_ProgressQtyDialog> createState() => _ProgressQtyDialogState();
}

class _ProgressQtyDialogState extends State<_ProgressQtyDialog> {
  final _progressReadScope = currentSessionReadScope();
  final _meterController = TextEditingController();
  final _kgController = TextEditingController();
  final _bobinaController = TextEditingController();
  final _bobinaFocusNode = FocusNode();
  final _diameterController = TextEditingController();
  final _printLeftoverController = TextEditingController();
  final _filmLeftoverController = TextEditingController();
  final _rezkaBosmaWasteController = TextEditingController();
  final _rezkaLaminationWasteController = TextEditingController();
  final _rezkaEdgeWasteController = TextEditingController();
  final _wasteController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _completionError = '';
  bool _bobinaGrossErrorSubmitted = false;
  bool _descriptionFieldRevealed = false;
  late final List<_RezkaFrameControllers> _rezkaFrameControllers;
  final Set<int> _rezkaFrameIssuePrompted = <int>{};

  AdminRezkaOutputReport? _rezkaReport;
  bool? _rezkaBobinaMode;
  String _rezkaAtomicSaveEpoch = '';
  bool _rezkaPeremotkaSupported = false;
  _RezkaFrameInput? _rezkaAutofillReference;
  final Set<int> _rezkaAutofilledWidths = {};
  int? _rezkaReferenceFrameIndex;
  String? _rezkaReferenceCycle;
  final Set<String> _rezkaAcknowledgedDeviations = <String>{};
  _RezkaCorrectionFocus? _rezkaCorrectionFocus;
  bool _rezkaCorrectionFocusScheduled = false;
  bool _rezkaPrintBusy = false;
  bool _rezkaIssueBusy = false;
  bool _rezkaPrintQueueProcessing = false;
  bool _rezkaPrintQueuePaused = false;
  final List<_RezkaPrintRequest> _rezkaPrintQueue = <_RezkaPrintRequest>[];
  final Set<int> _rezkaQueuedFrameIndexes = <int>{};
  bool _rezkaSyncRequired = false;
  bool _rezkaConfirmationBusy = false;
  final Map<int, String> _rezkaPrintStatus = {};
  // A saved WIP alone does not confirm that its label was printed.
  final Set<int> _rezkaPrintedFrameIndexes = <int>{};

  _ProgressPrinterOption? _rezkaPrinter;

  bool get _progressQtyBusy =>
      _rezkaPrintBusy ||
      _rezkaIssueBusy ||
      _rezkaPrintQueueProcessing ||
      _rezkaConfirmationBusy;

  bool get _duplicateRezkaLabelsForStage {
    if (!widget.isRezka || widget.order.map.duplicateRezkaLabels != true) {
      return false;
    }
    final map = widget.order.map;
    final stages = productionMapLinearWorkStages(map)
        .where((stage) => stage.isApparatus)
        .toList(growable: false);
    var stageNodeId = widget.stageNodeId.trim();
    if (stageNodeId.isEmpty) {
      final matches = stages
          .where((stage) => stage.apparatusId == widget.apparatus.trim())
          .toList(growable: false);
      if (matches.length != 1) return false;
      stageNodeId = matches.single.nodeId;
    } else if (!stages.any((stage) => stage.nodeId.trim() == stageNodeId)) {
      return false;
    }
    return productionMapNextWorkStagesForNode(
      map: map,
      stageNodeId: stageNodeId,
    ).isEmpty;
  }

  void _updateRezkaPrint(VoidCallback update) {
    if (mounted) {
      setState(update);
      _scheduleRezkaCorrectionFocus();
    }
  }

  Future<void> _cancelProgressQtyDialog() async {
    if (_progressQtyBusy) return;
    if (_rezkaPrintQueue.isNotEmpty) {
      final discardQueue = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.l10n.productionText(
            'worker.rezka.print.queue_discard_title',
          )),
          content: Text(context.l10n.productionText(
            'worker.rezka.print.queue_discard_body',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(context.l10n.productionText('worker.action.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(context.l10n.productionText(
                'worker.rezka.print.queue_discard',
              )),
            ),
          ],
        ),
      );
      if (!mounted || discardQueue != true) return;
      setState(() {
        _rezkaPrintQueue.clear();
        _rezkaQueuedFrameIndexes.clear();
        _rezkaPrintQueuePaused = false;
      });
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    _rezkaFrameControllers = [
      for (var index = 0; index < _rezkaFrameCount; index += 1)
        _RezkaFrameControllers(),
    ];
    _restoreRezkaOutputReport(widget.rezkaOutputReport);
    for (final frame in _rezkaFrameControllers) {
      frame.meter.addListener(_onRezkaFrameInputChanged);
      frame.kg.addListener(_onRezkaFrameInputChanged);
      frame.bobina.addListener(_onRezkaFrameInputChanged);
      frame.diameter.addListener(_onRezkaFrameInputChanged);
      frame.issueNote.addListener(_onRezkaFrameInputChanged);
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _wasteController.dispose();
    _rezkaEdgeWasteController.dispose();
    _rezkaLaminationWasteController.dispose();
    _rezkaBosmaWasteController.dispose();
    _filmLeftoverController.dispose();
    _printLeftoverController.dispose();
    _diameterController.dispose();
    _bobinaController.dispose();
    _bobinaFocusNode.dispose();
    _kgController.dispose();
    _meterController.dispose();
    for (final frame in _rezkaFrameControllers) {
      frame.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: _buildContent(context),
      );

  void _revealDescriptionField() {
    if (!mounted || _descriptionFieldRevealed) {
      return;
    }
    setState(() => _descriptionFieldRevealed = true);
  }

  void _setCompletionError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _descriptionFieldRevealed = true;
      _completionError = message;
    });
  }

  void _onRezkaFrameInputChanged() {
    if (!mounted) {
      return;
    }
    for (var index = 0; index < _rezkaFrameControllers.length; index += 1) {
      final frame = _rezkaFrameControllers[index];
      if (_rezkaFrameMetricsComplete(frame)) {
        _rezkaFrameIssuePrompted.remove(index);
        if (frame.issueNote.text.trim().isNotEmpty) {
          frame.issueNote.clear();
        }
      }
    }
    setState(() {});
    _scheduleBobinaFormValidation();
  }

  double? _parseQty(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  Future<void> _openReturnedPaintSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ReturnedPaintSheet(
        draft: _returnedPaintDraft,
        orderId: widget.order.map.id,
        apparatus: widget.apparatus,
        allowImageEditing: true,
      ),
    );
  }

  Widget _qtyField({
    required TextEditingController controller,
    required String label,
    required String error,
    Key? key,
    String suffix = '',
    bool? requiredField,
    bool positive = false,
    bool allowZero = false,
    bool enabled = true,
    FocusNode? focusNode,
    ValueChanged<String>? onChanged,
    String? Function(String?)? additionalValidator,
  }) {
    return TextFormField(
      key: key,
      enabled: enabled,
      focusNode: focusNode,
      controller: controller,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: appSurfaceInputDecoration(
        context,
        labelText: label,
        suffixText: suffix.isEmpty ? null : suffix,
      ).copyWith(
        helperMaxLines: 3,
        helperText: identical(controller, _wasteController) &&
                (_isComplete || _isAstatkaReport || _isBosmaClosingReport || _isWorkerHandoff)
            ? 'Shu hisobotga tegishli, buyurtma uchun qo‘lda qayd etilgan chiqindini ham jami kg ga kiriting.'
            : null,
      ),
      validator: (value) {
        final trimmed = (value ?? '').trim();
        final fieldMustBeFilled =
            requiredField ?? (!_isComplete || !_requiresFullCompletionReport);
        if (trimmed.isEmpty) {
          return fieldMustBeFilled ? error : null;
        }
        final qty = _parseQty(trimmed);
        if (qty == null || !qty.isFinite || qty < 0) {
          return context.l10n.productionText(
            'worker.progress.qty.invalid_number',
          );
        }
        if (!allowZero &&
            (positive || !_isComplete || !_requiresFullCompletionReport) &&
            qty == 0) {
          return context.l10n.productionText(
            'worker.progress.qty.positive_number',
          );
        }
        return additionalValidator?.call(value);
      },
    );
  }

  String? _rezkaBobinaGrossError(String? value, String grossText) {
    if (!_bobinaGrossErrorSubmitted ||
        !bobinaExceedsGross(_parseQty(grossText), _parseQty(value ?? ''))) {
      return null;
    }
    return context.l10n.productionText(
      'worker.progress.qty.bobina_exceeds_gross',
    );
  }

  void _scheduleBobinaFormValidation() {
    if (!_bobinaGrossErrorSubmitted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _bobinaGrossErrorSubmitted) {
        _formKey.currentState?.validate();
      }
    });
  }

  void _focusInvalidBobinaField(int invalidFrameIndex) {
    final focusNode = invalidFrameIndex >= 0
        ? _rezkaFrameControllers[invalidFrameIndex].bobinaFocusNode
        : _bobinaFocusNode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusScope.of(context).requestFocus(focusNode);
      final fieldContext = focusNode.context;
      if (fieldContext != null) {
        unawaited(
          Scrollable.ensureVisible(
            fieldContext,
            alignment: 0.35,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  bool _hasPositiveQty(TextEditingController controller) {
    final qty = _parseQty(controller.text);
    return qty != null && qty.isFinite && qty > 0;
  }

  bool _rezkaFrameMetricsComplete(_RezkaFrameControllers frame) {
    final values = [
      _parseQty(frame.meter.text),
      _parseQty(frame.kg.text),
      if (!_rezkaNetIncludesBobina) _parseQty(frame.bobina.text),
      _parseQty(frame.diameter.text),
    ];
    return !_rezkaBobinaTooLarge(frame) &&
        values.every(
          (value) => value != null && value.isFinite && value > 0,
        );
  }

  bool _rezkaBobinaTooLarge(_RezkaFrameControllers frame) =>
      !_rezkaNetIncludesBobina &&
      bobinaExceedsGross(_parseQty(frame.kg.text), _parseQty(frame.bobina.text));

  bool _rezkaFrameHasAnyMetric(_RezkaFrameControllers frame) {
    return [frame.meter, frame.kg, frame.bobina, frame.diameter].any(
      (controller) => controller.text.trim().isNotEmpty,
    );
  }

  bool _rezkaFrameIssueAllowed(
    int index,
    _RezkaFrameControllers frame,
  ) {
    return (widget.action == 'roll_complete' || widget.action == 'complete') &&
        widget.isRezka &&
        _rezkaFrameIssuePrompted.contains(index) &&
        !_rezkaFrameMetricsComplete(frame);
  }

  List<_RezkaFrameInput>? _readRezkaFrameInputs({
    String fallbackIssueNote = '',
  }) {
    if (!_showRezkaFrameInputs) {
      return const [];
    }
    final frames = <_RezkaFrameInput>[];
    for (var index = 0; index < _rezkaFrameControllers.length; index += 1) {
      final saved = _rezkaReport?.frameAt(index);
      if (saved != null) {
        frames.add(_rezkaInputFromSaved(saved));
        continue;
      }
      final frame = _rezkaFrameControllers[index];
      final meter = _parseQty(frame.meter.text);
      final kg = _parseQty(frame.kg.text);
      final bobina = _rezkaNetIncludesBobina
          ? null
          : _parseQty(frame.bobina.text);
      final diameter = _parseQty(frame.diameter.text);
      final issueNote = frame.issueNote.text.trim().isEmpty
          ? fallbackIssueNote.trim()
          : frame.issueNote.text.trim();
      if (issueNote.isNotEmpty) {
        if (!_rezkaFrameIssueAllowed(index, frame)) {
          return null;
        }
        frames.add(_RezkaFrameInput(issueNote: issueNote));
        continue;
      }
      if (!_rezkaFrameMetricsComplete(frame)) {
        return null;
      }
      frames.add(
        _RezkaFrameInput(
          meterQty: meter,
          kgQty: kg,
          bobinaKg: bobina,
          diameter: diameter,
        ),
      );
    }
    return frames;
  }

  Future<void> _confirmProgressQty() async {
    if (_progressQtyBusy) return;
    if (_showRezkaFrameInputs &&
        ((_canPrintRezkaFrames && widget.reloadRezkaOutputReport != null) ||
            _rezkaSyncRequired ||
            _rezkaPrintQueue.isNotEmpty)) {
      _updateRezkaPrint(() => _rezkaConfirmationBusy = true);
      try {
        final latest = await widget.reloadRezkaOutputReport?.call();
        if (!mounted) return;
        if (latest == null ||
            latest.cycleId != _rezkaReport?.cycleId ||
            latest.frames.any((slot) => slot.index > _rezkaFrameCount)) {
          throw const MobileApiException(
            code: 'rezka_output_cycle_conflict',
            message: '',
          );
        }
        _updateRezkaPrint(() {
          _restoreRezkaOutputReport(latest);
          _rezkaSyncRequired = false;
        });
        if (_rezkaPrintQueue.any((request) {
          final reason = request.input?.peremotkaReason ?? '';
          return reason.isNotEmpty &&
              latest.frameAt(request.index)?.peremotkaReason != reason;
        })) {
          _setCompletionError(_rezkaText('peremotka_pending'));
          return;
        }
        _updateRezkaPrint(() {
          // Transfer paused print drafts to the validated production action.
          // Saved slots retain their QR; unsaved controller values stay intact.
          for (final request in _rezkaPrintQueue) {
            if (latest.frameAt(request.index) == null) {
              _rezkaPrintStatus.remove(request.index);
            }
          }
          _rezkaPrintQueue.clear();
          _rezkaQueuedFrameIndexes.clear();
          _rezkaPrintQueuePaused = false;
        });
      } catch (_) {
        if (mounted) {
          _rezkaSyncRequired = true;
          _setCompletionError(context.l10n.productionText('worker.error.sync'));
        }
        return;
      } finally {
        if (mounted) {
          _updateRezkaPrint(() => _rezkaConfirmationBusy = false);
        }
      }
    }
    if (mounted) await _submit();
  }

  Future<void> _submit() async {
    if (_progressQtyBusy || _rezkaPrintQueue.isNotEmpty || _rezkaSyncRequired) {
      return;
    }
    setState(() => _completionError = '');
    final description = _descriptionController.text.trim();
    final hasRawOutput = <TextEditingController>[
      _meterController,
      _kgController,
      _bobinaController,
      _diameterController,
      _printLeftoverController,
      _filmLeftoverController,
      _rezkaBosmaWasteController,
      _rezkaLaminationWasteController,
      _rezkaEdgeWasteController,
      _wasteController,
      for (final frame in _rezkaFrameControllers) ...[
        frame.meter,
        frame.kg,
        frame.bobina,
        frame.diameter,
      ],
    ].any((controller) => controller.text.trim().isNotEmpty);
    final frameIssueMode = _showRezkaFrameInputs &&
        !_isFreezeRequestSafeStop &&
        (widget.action == 'roll_complete' || widget.action == 'complete');
    if (frameIssueMode) {
      final incompleteFrameIndexes = [
        for (var index = 0; index < _rezkaFrameControllers.length; index += 1)
          if (_rezkaReport?.frameAt(index)?.isIssue != true &&
              !_rezkaFrameMetricsComplete(_rezkaFrameControllers[index]))
            index,
      ];
      final hasNewIncompleteFrame = incompleteFrameIndexes.any(
        (index) => !_rezkaFrameIssuePrompted.contains(index),
      );
      if (hasNewIncompleteFrame) {
        setState(() {
          _rezkaFrameIssuePrompted.addAll(incompleteFrameIndexes);
          _descriptionFieldRevealed = true;
        });
        return;
      }
    }
    if (_isFreezeRequestSafeStop && !hasRawOutput) {
      if (description.isNotEmpty) {
        Navigator.of(context).pop(
          _ProgressQtyInput(description: description, isIssue: true),
        );
      } else {
        _setCompletionError(
          context.l10n.productionText(
            'worker.freeze.safe_stop.output_or_issue_required',
          ),
        );
      }
      return;
    }
    if (_isComplete &&
        !_isBosmaClosingReport &&
        description.isNotEmpty &&
        !_showRezkaFrameInputs) {
      Navigator.of(context).pop(
        _ProgressQtyInput(description: description, isIssue: true),
      );
      return;
    }
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) {
      _revealDescriptionField();
    }

    final meterQty = _parseQty(_meterController.text);
    final kgQty = _parseQty(_kgController.text);
    final bobinaKg = _parseQty(_bobinaController.text);
    final diameter = _parseQty(_diameterController.text);
    final invalidBobinaFrameIndex = _showRezkaFrameInputs
        ? _rezkaFrameControllers.indexWhere(_rezkaBobinaTooLarge)
        : -1;
    final hasInvalidRezkaBobina = widget.isRezka &&
        (_showRezkaFrameInputs
            ? invalidBobinaFrameIndex >= 0
            : bobinaExceedsGross(kgQty, bobinaKg));
    if (hasInvalidRezkaBobina) {
      setState(() => _bobinaGrossErrorSubmitted = true);
      _formKey.currentState?.validate();
      _focusInvalidBobinaField(invalidBobinaFrameIndex);
      return;
    }
    if (_requiresPaintReport &&
        widget.isBosma &&
        returnedPaintDraftHasInvalidValues(_returnedPaintDraft)) {
      _setCompletionError(
        context.l10n.productionText(
          'worker.progress.qty.returned_paint_invalid',
        ),
      );
      return;
    }
    final returnedPaintItems = _returnedPaintItems;
    final rawReturnInkKg = _requiresPaintReport
        ? returnedPaintAstatkaTotal(returnedPaintItems)
        : null;
    final returnInkKg =
        rawReturnInkKg != null && rawReturnInkKg.isFinite && rawReturnInkKg > 0
            ? rawReturnInkKg
            : null;
    final returnedPaintImageId = _requiresPaintReport
        ? (_returnedPaintDraft.image?.imageId.trim() ?? '')
        : '';
    final returnedPaintFieldCount =
        returnedPaintFilledFieldCount(returnedPaintItems);
    final rasxotFieldCount = returnedPaintFilledFieldCountForUsage(
      returnedPaintItems,
      'rasxot',
    );
    final astatkaFieldCount = returnedPaintFilledFieldCountForUsage(
      returnedPaintItems,
      'astatka',
    );
    final returnedPaintValid = returnedPaintReportCanClose(
      items: returnedPaintItems,
      imageId: returnedPaintImageId,
    );
    if (_requiresPaintReport && widget.isBosma && !returnedPaintValid) {
      _setCompletionError(
        returnedPaintFieldCount > 0
            ? context.l10n.productionText(
                'worker.progress.qty.returned_paint_min',
                values: {
                  'rasxot': rasxotFieldCount,
                  'astatka': astatkaFieldCount,
                },
              )
            : context.l10n.productionText(
                'worker.progress.qty.returned_paint_image',
              ),
      );
      return;
    }
    if (_isComplete && _integratedLaminationAstatka && !formValid) return;
    final printLeftoverRolls = _parseQty(_printLeftoverController.text);
    final filmLeftoverRolls = _isFlexoLak ? 0.0 : _parseQty(_filmLeftoverController.text);
    final rezkaBosmaWaste = _parseQty(_rezkaBosmaWasteController.text);
    final rezkaLaminationWaste =
        _parseQty(_rezkaLaminationWasteController.text);
    final rezkaEdgeWaste = _parseQty(_rezkaEdgeWasteController.text);
    final totalWaste = _parseQty(_wasteController.text);
    if (_isBosmaClosingReport) {
      if (!formValid) return;
      Navigator.of(context).pop(_ProgressQtyInput(
        totalWaste: totalWaste,
        returnedPaintItems: returnedPaintItems,
        returnedPaintImageId: returnedPaintImageId,
        returnInkKg: rawReturnInkKg,
        description: description,
        closingOutputBatchId: widget.closingOutputBatchId,
      ));
      return;
    }
    final allFrameMetricsEmpty = _rezkaFrameControllers.every(
      (frame) => !_rezkaFrameHasAnyMetric(frame),
    );
    final frameIssueFallback =
        (widget.action == 'roll_complete' || widget.action == 'complete') &&
                widget.isRezka &&
                allFrameMetricsEmpty
            ? description
            : '';
    final rezkaFrameInputs = _readRezkaFrameInputs(
      fallbackIssueNote: frameIssueFallback,
    );
    if (_showRezkaFrameInputs && rezkaFrameInputs == null) {
      _setCompletionError(
        context.l10n.productionText(
          widget.action == 'roll_complete'
              ? 'worker.freeze.safe_stop.output_or_issue_required'
              : 'worker.progress.qty.completion_reason',
        ),
      );
      return;
    }
    _RezkaFrameInput? firstRezkaFrame;
    for (final frame in rezkaFrameInputs ?? const <_RezkaFrameInput>[]) {
      if (!frame.isIssue) {
        firstRezkaFrame = frame;
        break;
      }
    }
    final effectiveMeterQty = firstRezkaFrame?.meterQty ?? meterQty;
    final effectiveKgQty = firstRezkaFrame?.kgQty ?? kgQty;
    final effectiveBobinaKg = firstRezkaFrame?.bobinaKg ?? bobinaKg;
    final effectiveDiameter = firstRezkaFrame?.diameter ?? diameter;
    final hasMeter = effectiveMeterQty != null &&
        effectiveMeterQty.isFinite &&
        effectiveMeterQty > 0;
    final hasKg =
        effectiveKgQty != null && effectiveKgQty.isFinite && effectiveKgQty > 0;
    final hasBobina = effectiveBobinaKg != null &&
        effectiveBobinaKg.isFinite &&
        effectiveBobinaKg > 0;
    final hasDiameter = effectiveDiameter != null &&
        effectiveDiameter.isFinite &&
        effectiveDiameter > 0;
    final hasRezkaFrameMetrics = rezkaFrameInputs != null &&
        rezkaFrameInputs.isNotEmpty &&
        rezkaFrameInputs.length == _rezkaFrameCount;
    final allRezkaFramesIssue = hasRezkaFrameMetrics &&
        rezkaFrameInputs.every((frame) => frame.isIssue);
    final hasPrintLeftover = printLeftoverRolls != null &&
        printLeftoverRolls.isFinite &&
        printLeftoverRolls > 0;
    final hasFilmLeftover = filmLeftoverRolls != null &&
        filmLeftoverRolls.isFinite &&
        filmLeftoverRolls > 0;
    final hasRezkaBosmaWaste = rezkaBosmaWaste != null &&
        rezkaBosmaWaste.isFinite &&
        rezkaBosmaWaste > 0;
    final hasRezkaLaminationWaste = rezkaLaminationWaste != null &&
        rezkaLaminationWaste.isFinite &&
        rezkaLaminationWaste > 0;
    final hasRezkaEdgeWaste =
        rezkaEdgeWaste != null && rezkaEdgeWaste.isFinite && rezkaEdgeWaste > 0;
    final hasWaste = totalWaste != null &&
        totalWaste.isFinite &&
        (totalWaste > 0 ||
            ((_requiresRezkaTotalWasteOnlyReport || _isFlexoLak) && totalWaste == 0));
    if (_isAstatkaReport) {
      if (!formValid) {
        _revealDescriptionField();
        return;
      }
      if (_integratedLaminationAstatka) {
        final emptyOutput = meterQty == 0 && kgQty == 0;
        if (_astatkaOutputRequired &&
            (!emptyOutput &&
                (!hasMeter ||
                    !hasKg ||
                    bobinaKg == null ||
                    bobinaKg < 0 ||
                    kgQty! <= bobinaKg))) {
          _setCompletionError(context.l10n
              .productionText('worker.lamination_astatka.output_required'));
          return;
        }
        Navigator.of(context).pop(_ProgressQtyInput(
          finishedGoodsMeter: _astatkaOutputRequired ? meterQty : null,
          finishedGoodsKg: _astatkaOutputRequired ? kgQty : null,
          bobinaKg:
              _astatkaOutputRequired && !emptyOutput && (bobinaKg ?? 0) > 0
                  ? bobinaKg
                  : null,
          laminationPrintLeftoverRolls: printLeftoverRolls,
          laminationFilmLeftoverRolls: filmLeftoverRolls,
          totalWaste: totalWaste,
          description: _descriptionController.text.trim(),
        ));
        return;
      }
      if (widget.isRezka) {
        Navigator.of(context).pop(
          _ProgressQtyInput(
            totalWaste: totalWaste,
            rezkaBosmaWaste: rezkaBosmaWaste,
            rezkaLaminationWaste: rezkaLaminationWaste,
            rezkaEdgeWaste: rezkaEdgeWaste,
            description: _descriptionController.text.trim(),
          ),
        );
        return;
      }
      Navigator.of(context).pop(
        _ProgressQtyInput(
          returnedPaintItems: widget.isBosma ? returnedPaintItems : const [],
          returnedPaintImageId: widget.isBosma ? returnedPaintImageId : '',
          laminationPrintLeftoverRolls: printLeftoverRolls,
          laminationFilmLeftoverRolls: filmLeftoverRolls,
          totalWaste: totalWaste,
          description: _descriptionController.text.trim(),
        ),
      );
      return;
    }
    if (_isWorkerHandoff) {
      if (!formValid) return;
      Navigator.of(context).pop(
        _ProgressQtyInput(
          bobinaKg: bobinaKg,
          laminationPrintLeftoverRolls: printLeftoverRolls,
          laminationFilmLeftoverRolls: filmLeftoverRolls,
          totalWaste: totalWaste,
          description: _descriptionController.text.trim(),
        ),
      );
      return;
    }
    if (_isRollRemoval) {
      if (!formValid || !hasMeter || !hasKg || !hasBobina) return;
      Navigator.of(context).pop(
        _ProgressQtyInput(
          finishedGoodsMeter: meterQty,
          finishedGoodsKg: kgQty,
          bobinaKg: bobinaKg,
          description: description,
        ),
      );
      return;
    }
    final bosmaMetricsReady = _requiresFullCompletionReport
        ? hasWaste && hasMeter && hasKg && hasBobina && returnedPaintValid
        : hasMeter && hasKg && hasBobina;
    final laminatsiyaMetricsReady = _requiresFullCompletionReport
        ? ((_integratedLaminationAstatka || _isFlexoLak)
                ? printLeftoverRolls != null &&
                    printLeftoverRolls.isFinite &&
                    printLeftoverRolls >= 0 &&
                    filmLeftoverRolls != null &&
                    filmLeftoverRolls.isFinite &&
                    filmLeftoverRolls >= 0
                : hasPrintLeftover || hasFilmLeftover) &&
            (_integratedLaminationAstatka
                ? totalWaste != null && totalWaste.isFinite && totalWaste >= 0
                : hasWaste) &&
            hasMeter &&
            hasKg &&
            hasBobina
        : hasMeter && hasKg && hasBobina;
    final hasRezkaWaste = hasWaste ||
        hasRezkaBosmaWaste ||
        hasRezkaLaminationWaste ||
        hasRezkaEdgeWaste;
    final rezkaMetricsReady = (_showRezkaFrameInputs
            ? hasRezkaFrameMetrics
            : hasMeter && hasKg && hasBobina && hasDiameter) &&
        (!_requiresFullCompletionReport ||
            hasRezkaWaste ||
            allRezkaFramesIssue) &&
        (!_requiresRezkaTotalWasteOnlyReport ||
            hasWaste ||
            allRezkaFramesIssue);
    if (!widget.isBosma &&
        !widget.isLaminatsiya &&
        !widget.isRezka &&
        hasMeter &&
        hasKg &&
        hasBobina) {
      Navigator.of(context).pop(_ProgressQtyInput(
        meterQty: meterQty,
        kgQty: kgQty,
        bobinaKg: bobinaKg,
        returnedPaintItems: returnedPaintItems,
        returnedPaintImageId: returnedPaintImageId,
        description: description,
      ));
      return;
    }
    if (widget.isBosma && bosmaMetricsReady) {
      Navigator.of(context).pop(
        _ProgressQtyInput(
          finishedGoodsMeter: meterQty,
          finishedGoodsKg: kgQty,
          bobinaKg: bobinaKg,
          returnInkKg: _isComplete ? returnInkKg : null,
          totalWaste: _isComplete ? totalWaste : null,
          returnedPaintItems: returnedPaintItems,
          returnedPaintImageId: returnedPaintImageId,
          fullCompletionReportRequired: _requiresFullCompletionReport,
          description: description,
        ),
      );
      return;
    }
    if (widget.isRezka && rezkaMetricsReady) {
      final confirmed = await _confirmRezkaOutputDeviations({
        for (var index = 0; index < (rezkaFrameInputs?.length ?? 0); index++)
          if (_rezkaReport?.frameAt(index) == null)
            index: rezkaFrameInputs![index],
      });
      if (!mounted || !confirmed) {
        return;
      }
      final input = _ProgressQtyInput(
        meterQty: effectiveMeterQty,
        kgQty: effectiveKgQty,
        bobinaKg: effectiveBobinaKg,
        diameter: effectiveDiameter,
        totalWaste: totalWaste,
        rezkaBosmaWaste: rezkaBosmaWaste,
        rezkaLaminationWaste: rezkaLaminationWaste,
        rezkaEdgeWaste: rezkaEdgeWaste,
        returnedPaintItems: returnedPaintItems,
        returnedPaintImageId: returnedPaintImageId,
        fullCompletionReportRequired: _requiresFullCompletionReport,
        rezkaFrames: rezkaFrameInputs ?? const [],
        rezkaOutputCycle: _rezkaReport?.cycleId ?? '',
        rezkaRecordedFrameCount:
            _rezkaReport?.frames.where((frame) => !frame.isIssue).length ?? 0,
        description: description,
      );
      final submit = widget.submitRezkaProgress;
      if (submit != null && _showRezkaFrameInputs) {
        _updateRezkaPrint(() => _rezkaConfirmationBusy = true);
        try {
          await submit(input);
        } catch (error) {
          if (!_applyRezkaBobinaModeError(error) && mounted) {
            _setCompletionError(
              context.l10n.productionText('worker.error.sync'),
            );
          }
          return;
        } finally {
          _updateRezkaPrint(() => _rezkaConfirmationBusy = false);
        }
      }
      if (mounted) Navigator.of(context).pop(input);
      return;
    }
    if (widget.isLaminatsiya && laminatsiyaMetricsReady) {
      if (_integratedLaminationAstatka && kgQty! <= bobinaKg!) {
        _setCompletionError(context.l10n
            .productionText('worker.lamination_astatka.output_required'));
        return;
      }
      Navigator.of(context).pop(
        _ProgressQtyInput(
          finishedGoodsMeter: meterQty,
          finishedGoodsKg: kgQty,
          bobinaKg: bobinaKg,
          laminationPrintLeftoverRolls: _isComplete ? printLeftoverRolls : null,
          laminationFilmLeftoverRolls: _isComplete ? filmLeftoverRolls : null,
          totalWaste: _isComplete ? totalWaste : null,
          returnedPaintItems: returnedPaintItems,
          returnedPaintImageId: returnedPaintImageId,
          fullCompletionReportRequired: _requiresFullCompletionReport,
          description: description,
        ),
      );
      return;
    }
    if (_isFreezeRequestSafeStop) {
      _setCompletionError(
        context.l10n.productionText(
          'worker.freeze.safe_stop.output_incomplete',
        ),
      );
      return;
    }
    if (_isComplete && !_requiresFullCompletionReport) {
      return;
    }
    if (_isComplete) {
      if (!formValid) return;
      _setCompletionError(
        context.l10n.productionText(
          'worker.progress.qty.completion_reason',
        ),
      );
      return;
    }
  }

  Widget _rezkaFrameSection(
    BuildContext context,
    int index,
    _RezkaFrameControllers frame,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final requiredError = (String label) => context.l10n.productionText(
          'worker.daily.required_field',
          values: {'label': label},
        );
    final record = _rezkaReport?.frameAt(index);
    final saved = record != null;
    final savedIssue = record?.isIssue == true;
    final savedPeremotka = record?.isPeremotka == true;
    final fieldsEnabled = !saved &&
        !_rezkaQueuedFrameIndexes.contains(index) &&
        !_rezkaSyncRequired &&
        !_rezkaConfirmationBusy;
    final issueAllowed = !saved && _rezkaFrameIssueAllowed(index, frame);
    final frameStatus = _rezkaFramePrintStatus(index);
    final isQueueRetry = _rezkaPrintQueuePaused &&
        _rezkaPrintQueue.isNotEmpty &&
        _rezkaPrintQueue.first.index == index;
    final canQueuePrint = !_rezkaIssueBusy &&
        !_rezkaConfirmationBusy &&
        !_rezkaSyncRequired &&
        !_rezkaPrintQueuePaused &&
        (!_rezkaPrintBusy || _rezkaPrintQueueProcessing) &&
        !_rezkaQueuedFrameIndexes.contains(index);
    final canRetryPrint = isQueueRetry &&
        !_rezkaIssueBusy &&
        !_rezkaConfirmationBusy &&
        !_rezkaSyncRequired &&
        !_rezkaPrintBusy;
    final identity = _rezkaFrameIdentity(index);
    final rollNumber = index + 1;
    final rollLabel = context.l10n.productionText(
      'worker.progress.qty.rezka_roll_number',
      values: {'index': rollNumber},
    );
    final details = [
      for (final orderNumber in identity.orderNumbers) '№$orderNumber',
      if (identity.widthMm case final width?)
        '${formatRawQuantity(width.toDouble())} '
            '${context.l10n.productionText('worker.progress.qty.unit.mm')}',
      context.l10n.productionText(
        'worker.progress.qty.rezka_roll_frames',
        values: {'frames': widget.rezkaOutputKadrCounts[index]},
      ),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: saved
            ? scheme.surfaceContainerHighest
            : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    identity.name.isEmpty ? rollLabel : identity.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (identity.name.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          rollLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    Text(
                      details,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (frameStatus != null || saved) ...[
            const SizedBox(height: 6),
            Text(
                frameStatus ?? _rezkaText(savedIssue ? 'issue_saved' : 'saved'),
                style: theme.textTheme.bodySmall),
          ],
          if (savedPeremotka) ...[
            const SizedBox(height: 6),
            Text(
              '${_rezkaText('peremotka')} · ${record!.peremotkaReason}',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
          if (savedIssue) ...[
            const SizedBox(height: 6),
            Text(record!.issueNote,
                style:
                    theme.textTheme.bodySmall?.copyWith(color: scheme.error)),
          ],
          const SizedBox(height: 10),
          _qtyField(
            key: ValueKey<String>('rezka-frame-$index-meter'),
            enabled: fieldsEnabled,
            controller: frame.meter,
            focusNode: frame.meterFocusNode,
            label: context.l10n.productionText(
              'worker.daily.field.length',
            ),
            error: requiredError(
              context.l10n.productionText('worker.daily.field.length'),
            ),
            suffix: context.l10n.productionText(
              'worker.progress.qty.unit.meter',
            ),
            requiredField: !issueAllowed && !savedIssue,
            positive: true,
          ),
          const SizedBox(height: 10),
          _qtyField(
            key: ValueKey<String>('rezka-frame-$index-kg'),
            enabled: fieldsEnabled,
            controller: frame.kg,
            focusNode: frame.kgFocusNode,
            onChanged: (value) => _updateRezkaMeterFromWeight(index, value),
            label: context.l10n.productionText(_rezkaNetIncludesBobina
                ? 'worker.daily.field.total_roll_weight'
                : 'worker.daily.field.weight'),
            error: requiredError(
              context.l10n.productionText(_rezkaNetIncludesBobina
                  ? 'worker.daily.field.total_roll_weight'
                  : 'worker.daily.field.weight'),
            ),
            suffix: context.l10n.productionText('worker.progress.qty.unit.kg'),
            requiredField: !issueAllowed && !savedIssue,
            positive: true,
          ),
          if (record == null
              ? !_rezkaNetIncludesBobina
              : record.input['bobina_kg'] != null) ...[
            const SizedBox(height: 10),
            _qtyField(
              key: ValueKey<String>('rezka-frame-$index-bobina'),
              enabled: fieldsEnabled,
              controller: frame.bobina,
              focusNode: frame.bobinaFocusNode,
              additionalValidator: (value) => _rezkaBobinaGrossError(
                value,
                frame.kg.text,
              ),
              label: context.l10n.productionText('worker.daily.field.roll'),
              error: context.l10n.productionText(
                'worker.progress.qty.roll_required',
              ),
              suffix: context.l10n.productionText('worker.progress.qty.unit.kg'),
              requiredField: !issueAllowed && !savedIssue,
              positive: true,
            ),
          ],
          const SizedBox(height: 10),
          _qtyField(
            key: ValueKey<String>('rezka-frame-$index-diameter'),
            enabled: fieldsEnabled,
            controller: frame.diameter,
            focusNode: frame.diameterFocusNode,
            label: context.l10n.productionText(
              'worker.daily.field.diameter',
            ),
            error: requiredError(
              context.l10n.productionText('worker.daily.field.diameter'),
            ),
            suffix: context.l10n.productionText('worker.progress.qty.unit.mm'),
            requiredField: !issueAllowed && !savedIssue,
            positive: true,
          ),
          if (issueAllowed) ...[
            const SizedBox(height: 10),
            TextFormField(
              enabled: fieldsEnabled,
              controller: frame.issueNote,
              minLines: 2,
              maxLines: 4,
              decoration: appSurfaceInputDecoration(
                context,
                labelText: context.l10n.productionText(
                  'worker.freeze.safe_stop.issue_note',
                ),
                alignLabelWithHint: true,
              ),
              validator: (value) {
                if (value?.trim().isNotEmpty == true ||
                    (_descriptionController.text.trim().isNotEmpty &&
                        _rezkaFrameControllers.every(
                          (candidate) => !_rezkaFrameHasAnyMetric(candidate),
                        ))) {
                  return null;
                }
                return context.l10n.productionText(
                  'worker.freeze.safe_stop.output_or_issue_required',
                );
              },
            ),
          ],
          if (_canPrintRezkaFrames) ...[
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                IconButton(
                  key: ValueKey<String>('rezka-frame-$index-issue'),
                  tooltip: _rezkaText('issue'),
                  onPressed: fieldsEnabled && !_rezkaPrintBusy
                      ? () => _showRezkaFrameIssueActions(index)
                      : null,
                  icon: Icon(
                    Icons.report_problem_outlined,
                    color: fieldsEnabled && !_rezkaPrintBusy
                        ? scheme.error
                        : null,
                  ),
                ),
                FilledButton.tonalIcon(
                  key: ValueKey<String>('rezka-frame-$index-print'),
                  onPressed: savedIssue || (!canQueuePrint && !canRetryPrint)
                      ? null
                      : () => _printRezkaFrame(index),
                  onLongPress: fieldsEnabled && canQueuePrint
                      ? () => _confirmRezkaPeremotka(index)
                      : null,
                  icon: const Icon(Icons.print_outlined),
                  label: Text(
                    _rezkaText(
                      isQueueRetry
                          ? 'retry'
                          : saved
                              ? 'reprint'
                              : 'print',
                      values: {'index': rollNumber},
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  ReturnedPaintDraft get _returnedPaintDraft => widget.returnedPaintDraft;
  List<ReturnedPaintItemInput> get _returnedPaintItems => _requiresPaintReport
      ? returnedPaintItemsFromDraft(_returnedPaintDraft)
      : const [];
  bool get _isComplete => widget.action == 'complete';
  bool get _isBosmaClosingReport =>
      _isComplete && widget.isBosma && widget.closingOutputBatchId.isNotEmpty;
  bool get _requiresRezkaTotalWasteOnlyReport =>
      (_isComplete || _isAstatkaReport) &&
      widget.isRezka &&
      widget.rezkaTotalWasteOnlyReport;
  bool get _requiresFullCompletionReport =>
      _isComplete &&
      (widget.fullCompletionReportRequired || _isBosmaClosingReport) &&
      !_requiresRezkaTotalWasteOnlyReport;
  bool get _isWorkerHandoff => widget.workerHandoff;
  bool get _isAstatkaReport => widget.astatkaReport;
  bool get _isFlexoLak => productionMapUsesFlexoLak(widget.order.map, widget.apparatus);

  bool get _integratedLaminationAstatka => widget.laminationAstatka != null;
  bool get _astatkaOutputRequired =>
      _isAstatkaReport && widget.laminationAstatka?.outputRequired == true;

  bool get _requiresPaintReport =>
      _requiresFullCompletionReport || (_isAstatkaReport && widget.isBosma);
  bool get _isRollRemoval => widget.removeRollFromApparatus;
  bool get _isFreezeRequestSafeStop => widget.freezeRequestSafeStop;
  bool get _descriptionFieldRelevant =>
      _isComplete ||
      (widget.action == 'roll_complete' && widget.isRezka) ||
      _isAstatkaReport ||
      _isFreezeRequestSafeStop;
  int get _rezkaFrameCount => widget.rezkaOutputKadrCounts.length;
  bool get _isRezkaProgressLabelAction => const {
        'pause',
        'detach_roll',
        'roll_complete',
        'complete',
      }.contains(widget.action.trim().toLowerCase());
  bool get _showRezkaFrameInputs =>
      widget.isRezka &&
      !_isAstatkaReport &&
      !_isWorkerHandoff &&
      !_isRollRemoval &&
      _isRezkaProgressLabelAction &&
      _rezkaFrameCount > 0;
  bool get _rezkaNetIncludesBobina =>
      _showRezkaFrameInputs &&
      (_rezkaBobinaMode ??
          productionMapIncludesBobinaInOutputNet(
            map: widget.order.map,
            isRezka: widget.isRezka,
            stageNodeId: widget.stageNodeId,
          ));

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isBosma = widget.isBosma;
    final isLaminatsiya = widget.isLaminatsiya;
    final isRezka = widget.isRezka;
    final hasDetailedMetrics = isBosma || isLaminatsiya;
    final showTotalWaste = hasDetailedMetrics &&
        (_requiresFullCompletionReport ||
            _isWorkerHandoff ||
            _isAstatkaReport) &&
        !isBosma;
    final title = _isFreezeRequestSafeStop
        ? context.l10n.productionText('worker.freeze.safe_stop.title')
        : _isAstatkaReport
            ? context.l10n.productionText(
                isBosma
                    ? 'worker.bosma.astatka.title'
                    : isRezka
                        ? 'worker.rezka.astatka.title'
                        : 'worker.laminatsiya.astatka.title',
              )
            : _isWorkerHandoff
                ? context.l10n.productionText('worker.finish.title')
                : _isRollRemoval
                    ? context.l10n.productionText(
                        'worker.progress.qty.title.remove_roll',
                      )
                    : switch (widget.action) {
                        'pause' => context.l10n.productionText(
                            'worker.progress.qty.title.pause',
                          ),
                        'detach_roll' => context.l10n.productionText(
                            'worker.progress.qty.title.detach_roll',
                          ),
                        'roll_complete' => context.l10n.productionText(
                            'worker.progress.qty.title.roll_complete',
                          ),
                        _ => context.l10n.productionText(
                            'worker.progress.qty.title.complete',
                          ),
                      };
    final subtitle = _isComplete && _integratedLaminationAstatka
        ? null
        : _integratedLaminationAstatka
            ? context.l10n.productionText(_astatkaOutputRequired
                ? 'worker.lamination_astatka.active_instruction'
                : widget.laminationAstatka?.sessionStatus == 'completed'
                    ? 'worker.lamination_astatka.completed_instruction'
                    : 'worker.lamination_astatka.paused_instruction')
            : _isFreezeRequestSafeStop
                ? context.l10n
                    .productionText('worker.freeze.safe_stop.form_instruction')
                : _isAstatkaReport
                    ? context.l10n.productionText(
                        'worker.progress.qty.subtitle.astatka',
                      )
                    : _isWorkerHandoff
                        ? context.l10n.productionText(
                            'worker.progress.qty.subtitle.handoff',
                          )
                        : _isRollRemoval
                            ? context.l10n.productionText(
                                'worker.progress.qty.subtitle.remove_roll',
                              )
                            : _requiresFullCompletionReport
                                ? context.l10n.productionText(
                                    'worker.progress.qty.subtitle.full_report',
                                  )
                                : context.l10n.productionText(
                                    'worker.progress.qty.subtitle.current',
                                  );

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        _isComplete || widget.action == 'roll_complete'
                            ? Icons.check_circle_outline_rounded
                            : Icons.pause_circle_outline_rounded,
                        color: scheme.onPrimaryContainer,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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
                        if (!_showRezkaFrameInputs &&
                            !_isBosmaClosingReport &&
                            (!_isAstatkaReport || _astatkaOutputRequired)) ...[
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              'worker.progress.qty.standard',
                            ),
                          ),
                          _qtyField(
                            controller: _bobinaController,
                            focusNode: _bobinaFocusNode,
                            onChanged: (_) => _scheduleBobinaFormValidation(),
                            additionalValidator: (value) =>
                                _rezkaBobinaGrossError(
                              value,
                              _kgController.text,
                            ),
                            label: context.l10n.productionText(
                              'worker.daily.field.roll',
                            ),
                            error: context.l10n.productionText(
                              'worker.progress.qty.roll_required',
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.kg',
                            ),
                            requiredField: true,
                            positive: !_astatkaOutputRequired,
                            allowZero: _astatkaOutputRequired,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if ((_requiresFullCompletionReport ||
                                _isWorkerHandoff ||
                                _isAstatkaReport) &&
                            isLaminatsiya &&
                            !_isRollRemoval) ...[
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              'worker.progress.qty.excess_rolls',
                            ),
                          ),
                          _qtyField(
                            controller: _printLeftoverController,
                            suffix: 'kg',
                            label: context.l10n.productionText(
                              'worker.daily.field.print_leftover',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.print_leftover',
                                ),
                              },
                            ),
                            requiredField: (_isWorkerHandoff ||
                                    _isAstatkaReport ||
                                    _integratedLaminationAstatka || _isFlexoLak)
                                ? true
                                : null,
                            allowZero: _isWorkerHandoff ||
                                _isAstatkaReport ||
                                _integratedLaminationAstatka || _isFlexoLak,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if ((_requiresFullCompletionReport ||
                                _isWorkerHandoff ||
                                _isAstatkaReport) &&
                            isLaminatsiya &&
                            !_isRollRemoval &&
                            !_isFlexoLak) ...[
                          _qtyField(
                            controller: _filmLeftoverController,
                            suffix: 'kg',
                            label: context.l10n.productionText(
                              'worker.daily.field.film_leftover',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.film_leftover',
                                ),
                              },
                            ),
                            requiredField: (_isWorkerHandoff ||
                                    _isAstatkaReport ||
                                    _integratedLaminationAstatka)
                                ? true
                                : null,
                            allowZero: _isWorkerHandoff ||
                                _isAstatkaReport ||
                                _integratedLaminationAstatka,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (isRezka &&
                            (_requiresFullCompletionReport ||
                                _requiresRezkaTotalWasteOnlyReport ||
                                _isAstatkaReport)) ...[
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              _requiresRezkaTotalWasteOnlyReport
                                  ? 'worker.daily.field.waste'
                                  : 'worker.progress.qty.waste',
                            ),
                          ),
                          _qtyField(
                            controller: _wasteController,
                            label: context.l10n.productionText(
                              _requiresRezkaTotalWasteOnlyReport
                                  ? 'worker.daily.field.waste'
                                  : 'worker.daily.field.total_waste',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  _requiresRezkaTotalWasteOnlyReport
                                      ? 'worker.daily.field.waste'
                                      : 'worker.daily.field.total_waste',
                                ),
                              },
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.kg',
                            ),
                            requiredField:
                                (_requiresRezkaTotalWasteOnlyReport ||
                                        _isAstatkaReport)
                                    ? true
                                    : false,
                            positive: !_isAstatkaReport &&
                                !_requiresRezkaTotalWasteOnlyReport,
                            allowZero: _isAstatkaReport ||
                                _requiresRezkaTotalWasteOnlyReport,
                          ),
                          const SizedBox(height: 10),
                          if (_requiresFullCompletionReport ||
                              (_isAstatkaReport &&
                                  !_requiresRezkaTotalWasteOnlyReport)) ...[
                            _qtyField(
                              controller: _rezkaBosmaWasteController,
                              label: context.l10n.productionText(
                                'worker.daily.field.print_waste',
                              ),
                              error: context.l10n.productionText(
                                'worker.daily.required_field',
                                values: {
                                  'label': context.l10n.productionText(
                                    'worker.daily.field.print_waste',
                                  ),
                                },
                              ),
                              suffix: context.l10n.productionText(
                                'worker.progress.qty.unit.kg',
                              ),
                              requiredField: _isAstatkaReport ? true : false,
                              positive: !_isAstatkaReport,
                              allowZero: _isAstatkaReport,
                            ),
                            const SizedBox(height: 10),
                            _qtyField(
                              controller: _rezkaLaminationWasteController,
                              label: context.l10n.productionText(
                                'worker.daily.field.lamination_waste',
                              ),
                              error: context.l10n.productionText(
                                'worker.daily.required_field',
                                values: {
                                  'label': context.l10n.productionText(
                                    'worker.daily.field.lamination_waste',
                                  ),
                                },
                              ),
                              suffix: context.l10n.productionText(
                                'worker.progress.qty.unit.kg',
                              ),
                              requiredField: _isAstatkaReport ? true : false,
                              positive: !_isAstatkaReport,
                              allowZero: _isAstatkaReport,
                            ),
                            const SizedBox(height: 10),
                            _qtyField(
                              controller: _rezkaEdgeWasteController,
                              label: context.l10n.productionText(
                                'worker.daily.field.edge_waste',
                              ),
                              error: context.l10n.productionText(
                                'worker.daily.required_field',
                                values: {
                                  'label': context.l10n.productionText(
                                    'worker.daily.field.edge_waste',
                                  ),
                                },
                              ),
                              suffix: context.l10n.productionText(
                                'worker.progress.qty.unit.kg',
                              ),
                              requiredField: _isAstatkaReport ? true : false,
                              positive: !_isAstatkaReport,
                              allowZero: _isAstatkaReport,
                            ),
                            const SizedBox(height: 10),
                            if (!_isAstatkaReport)
                              FormField<void>(
                                validator: (_) {
                                  final hasWaste = [
                                    _wasteController,
                                    _rezkaBosmaWasteController,
                                    _rezkaLaminationWasteController,
                                    _rezkaEdgeWasteController,
                                  ].any(_hasPositiveQty);
                                  return hasWaste
                                      ? null
                                      : context.l10n.productionText(
                                          'worker.progress.qty.waste_required',
                                        );
                                },
                                builder: (field) {
                                  if (!field.hasError) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      field.errorText!,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.error,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ],
                        if (showTotalWaste) ...[
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              'worker.progress.qty.waste',
                            ),
                          ),
                          _qtyField(
                            controller: _wasteController,
                            label: context.l10n.productionText(
                              'worker.daily.field.total_waste',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.total_waste',
                                ),
                              },
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.kg',
                            ),
                            requiredField: (_isWorkerHandoff ||
                                    _isAstatkaReport ||
                                    _integratedLaminationAstatka || _isFlexoLak)
                                ? true
                                : null,
                            allowZero: _isWorkerHandoff ||
                                _isAstatkaReport ||
                                _integratedLaminationAstatka || _isFlexoLak,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (_showRezkaFrameInputs) ...[
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              'worker.progress.qty.rezka_outputs',
                              values: {'count': _rezkaFrameCount},
                            ),
                          ),
                          if (_duplicateRezkaLabelsForStage)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                _rezkaText('duplicate_labels'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          if (_canPrintRezkaFrames)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                  _rezkaText(
                                      _rezkaReport!.frames
                                              .any((frame) => frame.isIssue)
                                          ? 'progress_with_issues'
                                          : 'progress',
                                      values: {
                                        'issues': _rezkaReport!.frames
                                            .where((frame) => frame.isIssue)
                                            .length,
                                        'healthy': _rezkaReport!.frames
                                            .where((frame) => !frame.isIssue)
                                            .length,
                                        'saved': _rezkaReport!.frames.length,
                                        'total': _rezkaFrameCount,
                                        'pending': _rezkaFrameCount -
                                            _rezkaReport!.frames.length,
                                      }),
                                  textAlign: TextAlign.center),
                            ),
                          for (var index = 0;
                              index < _rezkaFrameControllers.length;
                              index += 1)
                            _rezkaFrameSection(
                              context,
                              index,
                              _rezkaFrameControllers[index],
                            ),
                        ],
                        if (!_isWorkerHandoff &&
                            !_showRezkaFrameInputs &&
                            !_isBosmaClosingReport &&
                            (!_isAstatkaReport || _astatkaOutputRequired)) ...[
                          _progressQtySectionLabel(
                            context,
                            hasDetailedMetrics
                                ? context.l10n.productionText(
                                    'worker.progress.qty.finished_goods',
                                  )
                                : context.l10n.productionText(
                                    'worker.daily.field.quantity',
                                  ),
                          ),
                          _qtyField(
                            controller: _meterController,
                            label: context.l10n.productionText(
                              'worker.daily.field.length',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.length',
                                ),
                              },
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.meter',
                            ),
                            requiredField:
                                isRezka || _isRollRemoval || _isAstatkaReport
                                    ? true
                                    : null,
                            positive: !_astatkaOutputRequired &&
                                (isRezka || _isRollRemoval || _isAstatkaReport),
                            allowZero: _astatkaOutputRequired,
                          ),
                          const SizedBox(height: 10),
                          _qtyField(
                            controller: _kgController,
                            onChanged: (_) => _scheduleBobinaFormValidation(),
                            label: context.l10n.productionText(
                              'worker.daily.field.weight',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.weight',
                                ),
                              },
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.kg',
                            ),
                            requiredField:
                                isRezka || _isRollRemoval || _isAstatkaReport
                                    ? true
                                    : null,
                            positive: !_astatkaOutputRequired &&
                                (isRezka || _isRollRemoval || _isAstatkaReport),
                            allowZero: _astatkaOutputRequired,
                          ),
                          if (isRezka) ...[
                            const SizedBox(height: 10),
                            _qtyField(
                              controller: _diameterController,
                              label: context.l10n.productionText(
                                'worker.daily.field.diameter',
                              ),
                              error: context.l10n.productionText(
                                'worker.daily.required_field',
                                values: {
                                  'label': context.l10n.productionText(
                                    'worker.daily.field.diameter',
                                  ),
                                },
                              ),
                              suffix: context.l10n.productionText(
                                'worker.progress.qty.unit.mm',
                              ),
                              requiredField: true,
                              positive: true,
                            ),
                          ],
                        ],
                        if (_requiresPaintReport && isBosma) ...[
                          const SizedBox(height: 10),
                          _progressQtySectionLabel(
                            context,
                            context.l10n.productionText(
                              'worker.progress.qty.returned_paint_and_waste',
                            ),
                          ),
                          _qtyField(
                            controller: _wasteController,
                            requiredField:
                                (_isBosmaClosingReport || _isAstatkaReport)
                                    ? true
                                    : null,
                            allowZero:
                                _isBosmaClosingReport || _isAstatkaReport,
                            label: context.l10n.productionText(
                              'worker.daily.field.total_waste',
                            ),
                            error: context.l10n.productionText(
                              'worker.daily.required_field',
                              values: {
                                'label': context.l10n.productionText(
                                  'worker.daily.field.total_waste',
                                ),
                              },
                            ),
                            suffix: context.l10n.productionText(
                              'worker.progress.qty.unit.kg',
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: _openReturnedPaintSheet,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                              side: BorderSide(
                                color: scheme.primary,
                                width: 1.2,
                              ),
                              minimumSize: const Size.fromHeight(52),
                              alignment: AlignmentDirectional.centerStart,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    context.l10n.productionText(
                                      'worker.daily.field.returned_ink',
                                    ),
                                  ),
                                ),
                                Icon(Icons.arrow_forward_rounded),
                              ],
                            ),
                          ),
                        ],
                        if (_descriptionFieldRelevant ||
                            _completionError.isNotEmpty)
                          AnimatedSize(
                            duration: AppMotion.fast,
                            curve: AppMotion.easeOut,
                            alignment: Alignment.topCenter,
                            child: _descriptionFieldRevealed
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const SizedBox(height: 6),
                                      _progressQtySectionLabel(
                                        context,
                                        context.l10n.productionText(
                                          'worker.progress.qty.note',
                                        ),
                                      ),
                                      TextFormField(
                                        controller: _descriptionController,
                                        minLines: 3,
                                        maxLines: 4,
                                        decoration: appSurfaceInputDecoration(
                                          context,
                                          labelText: (_isAstatkaReport ||
                                                  _isBosmaClosingReport)
                                              ? context.l10n.productionText(
                                                  'worker.progress.qty.optional_note',
                                                )
                                              : (_isFreezeRequestSafeStop ||
                                                      (widget.action ==
                                                              'roll_complete' &&
                                                          isRezka))
                                                  ? context.l10n.productionText(
                                                      'worker.freeze.safe_stop.issue_note',
                                                    )
                                                  : context.l10n.productionText(
                                                      'worker.progress.qty.reason',
                                                    ),
                                          alignLabelWithHint: true,
                                        ),
                                        onChanged: (_) {
                                          if (_completionError.isNotEmpty) {
                                            setState(
                                              () => _completionError = '',
                                            );
                                          }
                                        },
                                      ),
                                      if (_completionError.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: scheme.errorContainer
                                                .withValues(alpha: 0.55),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.error_outline_rounded,
                                                  size: 18,
                                                  color: scheme.error,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _completionError,
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      color: scheme
                                                          .onErrorContainer,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  )
                                : const SizedBox.shrink(),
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
                      onPressed:
                          _progressQtyBusy ? null : _cancelProgressQtyDialog,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        context.l10n.productionText('worker.action.cancel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _progressQtyBusy ? null : _confirmProgressQty,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        context.l10n.productionText('worker.action.confirm'),
                      ),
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
