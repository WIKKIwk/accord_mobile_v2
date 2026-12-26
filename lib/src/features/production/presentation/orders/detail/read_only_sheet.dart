part of '../production_orders_screen.dart';

const _queueActionUiTimeout = Duration(seconds: 20);

const _queueActionControlRefreshTimeout = Duration(seconds: 5);

class _ReadOnlyOrderDetailSheetState extends State<_ReadOnlyOrderDetailSheet>
    with WidgetsBindingObserver {
  void _applyStateChange(void Function() update) => setState(update);

  bool _detailRecoveryNeeded = false;
  bool _scannedWipSheetOpen = false;
  // Button controls can recover before their independently loaded materials.
  bool _materialSectionNeedsRecovery = false;
  bool get _needsDetailRecovery =>
      _detailRecoveryNeeded || _materialSectionNeedsRecovery;
  Timer? _detailRecoveryTimer;
  int _detailRecoveryAttempts = 0;
  bool _useInitialControlOnce = false;
  bool _initialDetailActionScheduled = false;
  Object? _detailRecoveryCursor;
  Object? _detailRecoveryEventCursor;
  bool _detailForeground = true;
  int? _detailRefreshGeneration;
  bool _detailSectionsNeedReload = false;
  int? _pendingDetailRevision;
  String _pendingDetailEpoch = '';
  AdminPrintPreflightControlState? _acceptedDetailControl;
  final Set<String> _retiredDetailEpochs = {};
  final GlobalKey _noticeAnchorKey = GlobalKey();
  late Map<String, String> _queueStates;
  late Map<String, String> _stageStates;

  AdminApparatusQueueOrderActionControl? _queueActionControl;
  bool _widgetControlRetired = false;
  _WorkerDetailPresentation? _lastWorkerPresentation;
  bool _workerPresentationDenied = false;
  AdminRezkaOutputReport? _lastRezkaOutputReport;
  late AdminOrderControlState _orderControlState;
  AdminOrderControlState get _effectiveOrderControlState =>
      _orderControlState != AdminOrderControlState.active
          ? _orderControlState
          : AdminOrderControlState.fromRaw(
              _queueActionControl?.stageControlState);
  bool get _stageFreezeSupported =>
      (widget.currentQueueSnapshot?.call()?.stageFreezeSupported ??
          widget.stageFreezeSupported);
  late Map<String, AdminOrderControlState> _orderControls;
  List<AdminRawMaterialAssignment> _materialAssignments = const [];
  List<AdminRawMaterialAssignment> _startAssignments = const [];
  List<AdminRawMaterialAssignment> _intakeCandidateAssignments = const [];

  AdminRawMaterialStartRequirements? _materialStartRequirements;
  List<AdminProgressBatch> _availableInputProgressBatches = const [];
  List<AdminOpeningWipBatch> _availableOpeningWipBatches = const [];
  final Set<String> _scannedMaterialBarcodes = {};
  final Map<String, String> _scannedQolipCodes = {};
  final Map<String, AdminProductionMapRequiredQolip> _requiredQolips = {};
  AdminProductionMapQolipValidation? _automaticQolipValidation;
  String? _automaticQolipSetId;
  int? _automaticQolipReadRevision;
  int? _automaticQolipRequestedRevision;
  int _qolipRequirementsGeneration = 0;
  bool _qolipRequirementsLoaded = false;
  bool _qolipRequirementsLoading = false;
  String _qolipRequirementsError = '';
  String _quickScanStatus = '';
  ProductionQuickScanFeedback? _quickScanFeedback;
  ProductionQuickScanHighlight _quickScanHighlight =
      ProductionQuickScanHighlight.none;
  Timer? _quickScanFeedbackColorTimer;
  String _quickScanLocaleCode = '';
  final Set<String> _seenQuickScanValues = <String>{};
  int _quickScanActiveCount = 0;
  bool _initialQrScanPending = false;
  _WorkerFabPreparedScan? _pendingFabPreparedScan;
  bool _initialFabBootstrapAccepted = false;
  int _materialIntakeActiveCount = 0;
  int _materialLoadGeneration = 0;

  AdminProgressBatch? _startInputProgressBatch;

  AdminOpeningWipBatch? _startInputOpeningWipBatch;
  bool _actionInFlight = false;
  int _queueActionOperation = 0;
  bool _sharedQueueActionInFlight = false;
  bool _ownsPrintPreflight = false;
  int _actionControlGeneration = 0;
  int _actionControlLoads = 0;
  int _scanBootstrapGeneration = 0;
  bool _scanBootstrapUnsupported = false;
  bool _rezkaOutputReportUnsupported = false;
  late final String _detailReadScope;
  late String _observedDetailReadScope;
  int? _scanBootstrapRevision;
  String _scanBootstrapEpoch = '';
  bool _lastQueueActionPrintFailed = false;
  bool _materialIntakeMode = false;
  bool _materialDeliveryPending = false;
  bool _mergeScanMode = false;
  bool _wipGuidanceOpen = false;
  bool _wipScanHandled = false;
  bool _ignoreClosedQuickScanCallbacks = false;
  bool _mergeConfirmationPending = false;
  bool _materialsLoading = true;
  bool _materialsHaveLoaded = false;
  bool _openingMaterialReceipt = false;
  String _materialsError = '';
  bool _inputProgressLoading = false;
  String _inputProgressError = '';
  bool _startMaterialsExpanded = false;
  bool _intakeCandidatesExpanded = false;
  bool _materialsExpanded = false;
  bool _qolipsExpanded = false;
  bool _attachedQolipsExpanded = false;
  List<QolipProduct> _attachedQolips = const [];
  bool _attachedQolipsLoading = true;
  String _attachedQolipsError = '';
  int _attachedQolipsLoadGeneration = 0;
  ({String epoch, int? revision})? _adminDetailSectionsCursor;
  bool _mapExpanded = false;
  bool _summaryExpanded = false;
  int _workerOutputRevision = 0;

  ReturnedPaintDraft? _returnedPaintDraft;
  String _returnedPaintDraftScope = '';
  String _unlinkingMaterialBarcode = '';
  Uint8List? _orderImageBytes;
  bool _orderImageLoading = false;
  bool get _quickScanInFlight => _quickScanActiveCount > 0;
  bool get _detailRefreshInFlight => _detailRefreshGeneration != null;
  bool get _materialIntakeInFlight => _materialIntakeActiveCount > 0;
  bool get _queueActionBusy => _actionInFlight || _sharedQueueActionInFlight;
  bool get _sharedQueueActionPending =>
      widget.queueActionsInFlight?.value.contains(
        '${widget.apparatus?.id.trim() ?? ''}|${widget.order.map.id.trim()}',
      ) == true;
  bool get _isTrainingOrder =>
      widget.order.map.id.trim().startsWith('training-');
  bool get _queueActionContractSynchronized =>
      !widget.detailPending &&
      !_workerPresentationDenied &&
      _detailReadScope == currentSessionReadScope() &&
      _queueActionControl?.isConsistentWith(
        _orderControlState,
        queueState: _queueStates[widget.order.map.id.trim()],
      ) ==
      true;
  bool get _allowMaterialUnlink =>
      AppSession.instance.operationalProfile?.role == UserRole.materialTaminotchi;

  @override
  void initState() {
    super.initState();
    _detailReadScope = currentSessionReadScope();
    _useInitialControlOnce = widget.initialControlConfirmed;
    _observedDetailReadScope = _detailReadScope;
    AppSession.instance.revision.addListener(_onDetailSessionChanged);
    WidgetsBinding.instance.addObserver(this);
    if (!widget.detailPending) {
      widget.queueSnapshotListenable?.addListener(_onCanonicalDetailSnapshot);
    }
    _sharedQueueActionInFlight = _sharedQueueActionPending;
    widget.queueActionsInFlight?.addListener(_onSharedQueueActionChanged);
    if (AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri) {
      // Tayyorlov masteri ko'rsatkichlarni darhol ko'radi (bosmasdan).
      _summaryExpanded = true;
    }
    _queueStates = Map<String, String>.from(widget.initialQueueStates);
    _stageStates = Map<String, String>.from(
      widget.stageStatesByOrderId[widget.order.map.id.trim()] ?? const {},
    );
    _queueActionControl = widget.queueActionControl;
    _orderControls =
        Map<String, AdminOrderControlState>.from(widget.initialOrderControls);
    _orderControlState = adminProductionMapOrderControlFor(
      _orderControls,
      widget.order.map.id.trim(),
    );
    final canonicalControl = _canonicalDetailControl();
    if (canonicalControl != null && _sameDetailControl(canonicalControl)) {
      _applyDetailControl(canonicalControl);
    }
    _initialQrScanPending = widget.initialScanQrPayload.trim().isNotEmpty;
    _pendingFabPreparedScan = widget.initialFabPreparedScan;
    _orderImageBytes = MobileApi.instance.peekCachedOrderImageBytes(
      MobileApi.instance.adminProductionMapOrderImageUrl(widget.order.map.id,
          imageId: widget.order.map.imageId),
      thumbnail: true,
    );
    if (!widget.detailPending) {
      final initial = widget.currentQueueSnapshot?.call();
      if (!widget.workerMode && initial != null) {
        _adminDetailSectionsCursor =
            (epoch: initial.epoch, revision: initial.revision);
      }
      unawaited(_loadInitialInteractionAndScan());
    }
    if (_orderImageBytes == null) {
      unawaited(_loadOrderImage());
    }
    _scheduleInitialDetailAction();
  }

  void _scheduleInitialDetailAction() {
    if (widget.detailPending || _initialDetailActionScheduled) {
      return;
    }
    if (widget.startAstatkaOnOpen && widget.expectedReportSessionId.isNotEmpty) {
      final work = _queueActionControl?.stageWork;
      if (work?.needsReportPrompt != true ||
          work?.reportSessionId != widget.expectedReportSessionId) {
        return;
      }
    }
    final Future<void> Function()? action = widget.startPauseOnOpen
        ? _runInitialPauseFlow : widget.startBosmaFinishOnOpen
        ? _runInitialBosmaFinishFlow : widget.startAstatkaOnOpen
        ? _runInitialAstatkaFlow : widget.startWorkerHandoffOnOpen
        ? _runInitialWorkerHandoffFlow : widget.startRollRemovalOnOpen
        ? _runInitialRollRemovalFlow : widget.startResumeOnOpen
        ? _runInitialResumeFlow : null;
    if (action == null) {
      return;
    }
    _initialDetailActionScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.detailPending) {
        unawaited(action());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = context.l10n.locale.languageCode;
    if (_quickScanLocaleCode.isNotEmpty && _quickScanLocaleCode != localeCode) {
      _quickScanStatus = _defaultQuickScanStatus();
      _qolipRequirementsError = '';
      _materialsError = '';
      _inputProgressError = '';
    }
    _quickScanLocaleCode = localeCode;
    if (_quickScanStatus.isEmpty) {
      _quickScanStatus = _defaultQuickScanStatus();
    }
  }

  @override
  void dispose() {
    _cancelScheduledDetailRecovery();
    WidgetsBinding.instance.removeObserver(this);
    widget.queueSnapshotListenable?.removeListener(_onCanonicalDetailSnapshot);
    widget.queueActionsInFlight?.removeListener(_onSharedQueueActionChanged);
    AppSession.instance.revision.removeListener(_onDetailSessionChanged);
    _quickScanFeedbackColorTimer?.cancel();
    dismissTopNotice();
    super.dispose();
  }

  void _setScanBootstrapState(VoidCallback update) => setState(update);

  void _setActionInFlight(bool value) => setState(() => _actionInFlight = value);

  void _onSharedQueueActionChanged() {
    if (!mounted || widget.detailPending) return;
    final wasPending = _sharedQueueActionInFlight;
    setState(() => _sharedQueueActionInFlight = _sharedQueueActionPending);
    if (wasPending && !_sharedQueueActionInFlight && !_actionInFlight &&
        !_ownsPrintPreflight && _detailReadScope == currentSessionReadScope()) {
      // This sheet was reopened during another sheet's write. Invalidate its
      // pre-write reads and load the committed controls as soon as it finishes.
      setState(() {
        _actionControlGeneration++;
        _queueActionControl = null;
        _widgetControlRetired = true;
      });
      unawaited(_refreshQueueActionControlAfterWrite());
    }
    _scheduleDetailRecovery();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _detailForeground = state == AppLifecycleState.resumed;
    if (!_detailForeground) _cancelScheduledDetailRecovery();
    if (widget.detailPending) return;
    if (_detailForeground &&
        (!_queueActionContractSynchronized || _needsDetailRecovery) &&
        !_queueActionBusy && _detailReadScope == currentSessionReadScope()) {
      if (_pendingDetailRevision != null) {
        unawaited(_refreshQueueActionControlAfterWrite());
      } else {
        unawaited(_loadInteractionContractAndSections());
      }
    }
  }

  void _onDetailSessionChanged() {
    final scope = currentSessionReadScope();
    if (scope == _observedDetailReadScope) return;
    _cancelScheduledDetailRecovery(resetBackoff: true);
    _detailRecoveryNeeded = false;
    _materialSectionNeedsRecovery = false;
    _observedDetailReadScope = scope;
    _detailRecoveryEventCursor = null;
    _detailRecoveryCursor = null;
    _scanBootstrapGeneration++;
    _actionControlGeneration++;
    _materialLoadGeneration++;
    if (!mounted) return;
    setState(() {
      _lastWorkerPresentation = null;
      _workerPresentationDenied = false;
      _materialsHaveLoaded = false;
      _queueActionControl = null;
      _acceptedDetailControl = null;
      _pendingDetailRevision = null;
      _retiredDetailEpochs.clear();
      _materialStartRequirements = null;
      _materialAssignments = const [];
      _startAssignments = const [];
      _intakeCandidateAssignments = const [];
      _materialsLoading = false;
      _inputProgressLoading = false;
      _qolipRequirementsGeneration++;
      _clearAutomaticQolips();
      _requiredQolips.clear();
      _qolipRequirementsLoaded = false;
      _qolipRequirementsLoading = false;
      _scannedMaterialBarcodes.clear();
      _scannedQolipCodes.clear();
    });
  }

  @override
  void didUpdateWidget(covariant _ReadOnlyOrderDetailSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.queueSnapshotListenable != widget.queueSnapshotListenable ||
        oldWidget.detailPending != widget.detailPending) {
      oldWidget.queueSnapshotListenable?.removeListener(_onCanonicalDetailSnapshot);
      if (!widget.detailPending) {
        widget.queueSnapshotListenable?.addListener(_onCanonicalDetailSnapshot);
      }
    }
    if (oldWidget.queueActionsInFlight != widget.queueActionsInFlight) {
      oldWidget.queueActionsInFlight?.removeListener(_onSharedQueueActionChanged);
      widget.queueActionsInFlight?.addListener(_onSharedQueueActionChanged);
      _sharedQueueActionInFlight = _sharedQueueActionPending;
    }
    final oldStation = oldWidget.apparatus?.id.trim() ?? '';
    final station = widget.apparatus?.id.trim() ?? '';
    final contextChanged =
        oldWidget.order.map.id.trim() != widget.order.map.id.trim() ||
        oldStation != station;
    // The widget carries initial authority. After a write, only scoped reads
    // and canonical controls may replace it for this order, including legacy
    // ACKs without inline controls.
    final deferWidgetControl = !contextChanged &&
        (_widgetControlRetired ||
            _detailRefreshInFlight ||
            _needsDetailRecovery ||
            _actionControlLoads > 0);
    if (!widget.workerMode && !widget.detailPending &&
        widget.initialControlConfirmed) {
      if (station.isEmpty) {
        // All-order details have global controls but no apparatus contract.
        // Keep those controls current when the same sheet receives a live read.
        _orderControls = Map<String, AdminOrderControlState>.from(
            widget.initialOrderControls);
        _orderControlState = adminProductionMapOrderControlFor(
            _orderControls, widget.order.map.id.trim());
      }
      final snapshot = widget.currentQueueSnapshot?.call();
      if (snapshot != null) {
        final cursor = (epoch: snapshot.epoch, revision: snapshot.revision);
        if (_adminDetailSectionsCursor != cursor) {
          _adminDetailSectionsCursor = cursor;
          if (!oldWidget.detailPending && !contextChanged) {
            if (station.isEmpty) {
              unawaited(_loadMaterialAssignments(showLoading: false));
            }
            unawaited(_loadAttachedQolips());
          }
        }
      }
    }
    if (!_actionInFlight && !deferWidgetControl &&
        (_acceptedDetailControl == null || contextChanged)) {
      _queueActionControl = widget.queueActionControl;
    }
    if (!deferWidgetControl &&
        (_acceptedDetailControl == null || contextChanged)) {
      _stageStates = Map<String, String>.from(
        widget.stageStatesByOrderId[widget.order.map.id.trim()] ?? const {},
      );
    }
    if (contextChanged) {
      _widgetControlRetired = false;
      _lastWorkerPresentation = null;
      _workerPresentationDenied = false;
      _materialsHaveLoaded = false;
      _acceptedDetailControl = null;
      _pendingDetailRevision = null;
      _retiredDetailEpochs.clear();
      _actionControlGeneration++;
      _scanBootstrapUnsupported = false;
      _scannedMaterialBarcodes.clear();
      _scannedQolipCodes.clear();
      _qolipRequirementsGeneration++;
      _clearAutomaticQolips();
      _requiredQolips.clear();
      _qolipRequirementsLoaded = false;
      _qolipRequirementsLoading = false;
      _qolipRequirementsError = '';
      _materialsExpanded = false;
      _startMaterialsExpanded = false;
      _intakeCandidatesExpanded = false;
      _qolipsExpanded = false;
      _attachedQolipsExpanded = false;
      _attachedQolips = const [];
      _attachedQolipsLoading = true;
      _attachedQolipsError = '';
      _attachedQolipsLoadGeneration++;
      _materialIntakeMode = false;
      _mergeScanMode = false;
      _seenQuickScanValues.clear();
      _quickScanFeedbackColorTimer?.cancel();
      _quickScanFeedback = null;
      _quickScanHighlight = ProductionQuickScanHighlight.none;
      _startInputProgressBatch = null;
      _startInputOpeningWipBatch = null;
      _availableInputProgressBatches = const [];
      _availableOpeningWipBatches = const [];
      _quickScanStatus = _defaultQuickScanStatus();
      _inputProgressError = '';
      _inputProgressLoading = false;
      _returnedPaintDraft = null;
      _returnedPaintDraftScope = '';
      _unlinkingMaterialBarcode = '';
      _materialStartRequirements = null;
      _intakeCandidateAssignments = const [];
      _materialsError = '';
      _materialSectionNeedsRecovery = false;
      _materialsLoading = true;
      _orderImageBytes = null;
      _orderImageLoading = false;
      unawaited(_loadInteractionContractAndSections());
      unawaited(_loadOrderImage());
    }
    if (oldWidget.detailPending && !widget.detailPending && !contextChanged) {
      // The same sheet now receives a complete, scoped map. Its summary was
      // display data only; initialize authority before starting section reads.
      _useInitialControlOnce = widget.initialControlConfirmed;
      _sharedQueueActionInFlight = _sharedQueueActionPending;
      _queueStates = Map<String, String>.from(widget.initialQueueStates);
      _orderControls =
          Map<String, AdminOrderControlState>.from(widget.initialOrderControls);
      _orderControlState = adminProductionMapOrderControlFor(
          _orderControls, widget.order.map.id.trim());
      final control = _canonicalDetailControl();
      if (control != null && _sameDetailControl(control)) {
        _applyDetailControl(control);
      }
      unawaited(_loadInitialInteractionAndScan());
      _scheduleInitialDetailAction();
    }
    if (!contextChanged &&
        oldWidget.order.map.imageId != widget.order.map.imageId) {
      _orderImageBytes = MobileApi.instance.peekCachedOrderImageBytes(
        MobileApi.instance.adminProductionMapOrderImageUrl(widget.order.map.id,
            imageId: widget.order.map.imageId),
        thumbnail: true,
      );
      if (_orderImageBytes == null) unawaited(_loadOrderImage());
    }
    if (_actionInFlight || _acceptedDetailControl != null || deferWidgetControl) {
      return;
    }
    if (station.isEmpty) {
      return;
    }
    final nextStates = _queueStatesForStation(
      station,
      widget.queueStatesByApparatus,
    );
    if (!mapEquals(_queueStates, nextStates)) {
      setState(() => _queueStates = Map<String, String>.from(nextStates));
    }
  }

  Map<String, List<String>> get _requiredQolipSets {
    final sets = <String, List<String>>{};
    for (final qolip in _requiredQolips.values) {
      if (!qolip.isExtension) {
        sets.putIfAbsent(qolip.setId, () => []).add(qolip.qolipCode);
      }
    }
    final extensions = _requiredQolips.values
        .where((qolip) => qolip.isExtension)
        .map((qolip) => qolip.qolipCode)
        .toList();
    if (sets.isEmpty && extensions.isNotEmpty) sets['extensions'] = [];
    for (final members in sets.values) {
      members.addAll(extensions);
    }
    return sets;
  }

  String? get _selectedQolipSetId {
    for (final code in _scannedQolipCodes.keys) {
      final qolip = _requiredQolips[code];
      if (qolip != null && !qolip.isExtension) return qolip.setId;
    }
    return null;
  }

  List<AdminProductionMapRequiredQolip> get _visibleRequiredQolips {
    final selected = _selectedQolipSetId;
    final result = _requiredQolips.values
        .where((qolip) => qolip.isExtension || selected == null || qolip.setId == selected)
        .toList();
    result.sort((a, b) {
      if (a.isExtension != b.isExtension) return a.isExtension ? 1 : -1;
      final group = a.setId.compareTo(b.setId);
      return group == 0 ? a.qolipCode.compareTo(b.qolipCode) : group;
    });
    return result;
  }

  bool get _allRequiredQolipsScanned => productionMapAllRequiredQolipSetsScanned(
        requiredQolipSets: _requiredQolipSets,
        scannedQolipCodes: _scannedQolipCodes.values,
      );
  String get _qolipRequirementsStatusText {
    if (_qolipRequirementsLoading) {
      return context.l10n.productionText('worker.mold.requirements.loading');
    }
    if (_qolipRequirementsError.isNotEmpty) {
      return _qolipRequirementsError;
    }
    if (_requiredQolips.isEmpty) {
      return context.l10n.productionText('worker.mold.requirements.empty');
    }
    return '';
  }

  _ReadOnlyOrderDetailUiState get _detailUiState => _readOnlyOrderDetailUiState(
        order: widget.order,
        apparatus: widget.apparatus,
        queueActionControl:
            _queueActionContractSynchronized ? _queueActionControl : null,
        orderControlState: _effectiveOrderControlState,
        queueState: _queueStates[widget.order.map.id.trim()],
        materialAssignments: _materialAssignments,
        startMaterialAssignments: _startAssignments,
        intakeCandidateAssignments: _intakeCandidateAssignments,
        materialRequirements: _materialStartRequirements,
        scannedMaterialBarcodes: _scannedMaterialBarcodes,
        canManageQueue: widget.canManageQueue,
        startInputProgressBatch: _startInputProgressBatch,
        startInputOpeningWipBatch: _startInputOpeningWipBatch,
      );

  ({bool visible, bool materialIntake, bool merge}) _quickScanTasks(
    _ReadOnlyOrderDetailUiState uiState,
  ) {
    if (!_queueActionContractSynchronized ||
        _actionControlLoads > 0 ||
        _materialDeliveryPending) {
      return (visible: false, materialIntake: false, merge: false);
    }
    if (uiState.showPrintPreflightHold) {
      return (visible: false, materialIntake: false, merge: false);
    }
    final startMaterialScanPending =
        (uiState.showStart || uiState.showResume) &&
            uiState.showStartMaterials &&
            !_materialsLoading &&
            _materialsError.isEmpty &&
            _materialStartUnavailableReason(
                  orderWidthMm: widget.order.map.widthMm,
                  materialRequirements: _materialStartRequirements,
                  materialsLoading: _materialsLoading,
                  materialsError: _materialsError,
                  materialScanRequired: uiState.showStartMaterials,
                  l10n: context.l10n,
                ) ==
                null &&
            uiState.materialRequiredCount > uiState.materialScannedCount;
    final qolipScanPending = (uiState.showStart || uiState.showResume) &&
        uiState.qolipScanRequired &&
        !_automaticQolipMode &&
        !_qolipRequirementsLoading &&
        _qolipRequirementsError.isEmpty &&
        _requiredQolips.isNotEmpty &&
        !_allRequiredQolipsScanned;
    final inputWipScanPending = (uiState.showStart || uiState.showResume) &&
        uiState.previousProgressRequired &&
        !uiState.previousProgressReady &&
        !_inputProgressLoading &&
        _inputProgressError.isEmpty &&
        (_queueActionControl?.interaction?.previousWipMode ==
                AdminQueuePreviousWipMode.scanRequired ||
            _availableOpeningWipBatches.isNotEmpty);
    final materialIntake = _materialIntakeMode &&
        uiState.materialIntakeAllowed &&
        !_materialsLoading &&
        _materialsError.isEmpty &&
        _intakeCandidateAssignments.isNotEmpty;
    final merge = _mergeScanMode && uiState.showMerge;
    // Start preparation cannot proceed without the required mold set. Keep
    // independent material intake and merge scans available for active work.
    final startScanRequirementsReady = !uiState.qolipScanRequired ||
        (_automaticQolipMode ? _automaticQolipsReady :
        (_qolipRequirementsLoaded &&
            !_qolipRequirementsLoading &&
            _qolipRequirementsError.isEmpty &&
            _requiredQolips.isNotEmpty));
    return (
      visible: !_wipGuidanceOpen && !_mergeConfirmationPending &&
          ((startScanRequirementsReady &&
                  (startMaterialScanPending ||
                      _materialDeliveryScanPending ||
                      qolipScanPending ||
                      inputWipScanPending)) ||
              materialIntake ||
              merge),
      materialIntake: materialIntake,
      merge: merge,
    );
  }

  Future<void> _receiveMaterial() async {
    if (_openingMaterialReceipt) return;
    setState(() => _openingMaterialReceipt = true);
    try {
      await _openMaterialOrderReceipt(context, widget.order);
      if (mounted) await _loadMaterialAssignments();
    } finally {
      if (mounted) setState(() => _openingMaterialReceipt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.order.map;
    final steps = _linearProductionMapNodes(map);
    final uiState = _detailUiState;
    final displayedPause = _queueActionControl?.pauseId;
    final pauseLabel = widget.workerMode
        ? context.l10n.productionText(
            _queueActionControl?.interaction?.mode ==
                    AdminQueueInteractionMode.freezeRequested
                ? 'worker.freeze.safe_stop.action'
                : 'worker.action.detach_roll')
        : context.l10n.productionText('worker.action.pause');
    final presentation = _workerPresentationFor(uiState, pauseLabel);
    final outputUiState = presentation?.uiState ?? uiState;
    final retainingPresentation = presentation != null &&
        !uiState.contractSynchronized;
    final requiresQolipScan = uiState.qolipScanRequired;
    final qolipScanAllowsStart =
        !requiresQolipScan || _qolipsConfirmedForStart;
    final materialStartUnavailableReason = _materialStartUnavailableReason(
      orderWidthMm: map.widthMm,
      materialRequirements: _materialStartRequirements,
      materialsLoading: _materialsLoading,
      materialsError: _materialsError,
      materialScanRequired: uiState.showStartMaterials,
      l10n: context.l10n,
    );
    final materialStartBlockingText = (uiState.showStart || uiState.showResume) &&
            !_materialsLoading &&
            materialStartUnavailableReason != null
        ? materialStartUnavailableReason
        : '';
    final materialStartReady = !uiState.showStartMaterials ||
        (!_materialsLoading &&
            materialStartUnavailableReason == null &&
            _materialStartRequirements?.scanSatisfied == true);
    final scanTasks = _quickScanTasks(uiState);
    return PopScope(
      canPop: false,
      child: _ReadOnlyOrderDetailContent(
        detailPending: widget.detailPending,
        detailError: widget.detailError,
        onRetryDetail: widget.onRetryDetail,
        noticeAnchorKey: _noticeAnchorKey,
        wasteAction: widget.workerMode && !widget.detailPending &&
                widget.apparatus != null && !_isTrainingOrder
            ? WasteOperatorAction(
                apparatusId: widget.apparatus!.id,
                apparatusName: widget.apparatus!.name,
                orderId: widget.order.map.id,
              )
            : null,
        onMaterialsLinked: () =>
            unawaited(_loadInteractionContractAndSections()),
        onWorkerMaterialUsed: (barcode) {
          if (!mounted) return;
          setState(() =>
              _scannedMaterialBarcodes.add(_materialBarcodeKey(barcode)));
          unawaited(_loadInteractionContractAndSections());
        },
        onReceiveMaterial: !widget.workerMode &&
                AppSession.instance.operationalProfile?.role ==
                    UserRole.materialTaminotchi &&
                !_openingMaterialReceipt
            ? () => unawaited(_receiveMaterial())
            : null,
        onClose: () {
          dismissTopNotice();
          Navigator.of(context).pop();
        },
        onScannedWips: _canReadScannedWips && !_queueActionBusy
            ? () => unawaited(_showScannedWips()) : null,
        map: map,
        orderImageBytes: _orderImageBytes,
        orderImageLoading: _orderImageLoading,
        onViewOrderImage: _handleOrderImageTap,
        workerMode: widget.workerMode,
        // Faqat tayyorlov masteri: sheet'da faqat
        // "Kutilayotgan buyurtma ko'rsatkichlari" ko'rinadi.
        summaryOnlyMode: !widget.workerMode &&
            AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri,
        preparationMetric: widget.preparationMetric,
        preparationMaterialLayers: widget.preparationMaterialLayers,
        apparatusCatalog: widget.apparatusCatalog,
        baseMetraj: widget.baseMetraj,
        orderKg: widget.orderKg,
        outputProgress: widget.workerMode &&
                !widget.detailPending &&
                !_workerPresentationDenied &&
                _detailReadScope == currentSessionReadScope()
            ? _workerOrderOutputProgress(
                map: map,
                apparatus: widget.apparatus,
                uiState: outputUiState,
                baseMetraj: widget.baseMetraj,
                outputRevision: _workerOutputRevision,
              )
            : null,
        customerName: widget.customerName,
        steps: steps,
        uiState: uiState,
        presentationUiState: presentation?.uiState,
        actionsEnabled: !widget.workerMode ||
            (uiState.contractSynchronized && widget.canManageQueue &&
                !_queueActionBusy && !_initialQrScanPending),
        showContractSyncProgress: widget.workerMode &&
            widget.canManageQueue &&
            !uiState.contractSynchronized,
        pauseLabel: retainingPresentation ? presentation.pauseLabel : pauseLabel,
        queueStates: _queueStates,
        order: widget.order,
        queueStatesByApparatus: widget.queueStatesByApparatus,
        queueActionControlsByApparatus: {
          ...widget.queueActionControlsByApparatus,
          if (uiState.station.isNotEmpty)
            uiState.station: {
              ...?widget.queueActionControlsByApparatus[uiState.station],
              // Do not reuse a stale result after the current control clears.
              uiState.orderId: _queueActionControl ??
                  const AdminApparatusQueueOrderActionControl(),
            },
        },
        stageStates: _stageStates,
        materialsLoading: _materialsLoading &&
            (!widget.workerMode || !_materialsHaveLoaded),
        materialsError: _materialsError,
        materialStartReady: materialStartReady,
        materialStartBlockingText: materialStartBlockingText,
        materialLinkRequestAllowed: !_materialsLoading &&
            _materialsError.trim().isEmpty &&
            _materialStartRequirements?.assignmentsSatisfied == false,
        blockingBusyDetailText: _apparatusBusyDetailText(),
        actionInFlight: _queueActionBusy || _initialQrScanPending,
        materialIntakeInFlight: _materialIntakeInFlight,
        materialIntakeMode: _materialIntakeMode,
        intakeCandidatesExpanded: _intakeCandidatesExpanded,
        onToggleIntakeCandidatesExpanded: () {
          setState(() {
            _intakeCandidatesExpanded = !_intakeCandidatesExpanded;
          });
        },
        previousProgressBatch: _startInputProgressBatch,
        openingWipBatch: _startInputOpeningWipBatch,
        openingWipBatches: _availableOpeningWipBatches,
        inputProgressBatches: _availableInputProgressBatches,
        inputProgressLoading: _inputProgressLoading || _initialQrScanPending,
        inputProgressError: _inputProgressError,
        quickScanStatus: _quickScanStatus,
        quickScanFeedback: _quickScanFeedback,
        quickScanHighlight: _quickScanHighlight,
        quickScanInFlight: _quickScanInFlight,
        showQuickScanner: !_initialQrScanPending && scanTasks.visible,
        allowConcurrentQuickScanner: widget.workerMode && !scanTasks.merge,
        onQuickScan: _handleQuickScan,
        automaticQolipContent: _automaticQolipMode
            ? _automaticQolipContent() : null,
        requiresQolipScan: retainingPresentation
            ? presentation.uiState.qolipScanRequired : requiresQolipScan,
        qolipScanned: retainingPresentation
            ? presentation.qolipScanned : qolipScanAllowsStart,
        qolipCodes: retainingPresentation ? presentation.qolipCodes
            : _scannedQolipCodes.values.toList(growable: false),
        requiredQolips: retainingPresentation
            ? presentation.requiredQolips : _visibleRequiredQolips,
        onResetQolips: () {
          if (_queueActionBusy || _quickScanInFlight ||
              (widget.workerMode && !_queueActionContractSynchronized)) {
            return;
          }
          setState(() {
            for (final qolip in _requiredQolips.values) {
              _seenQuickScanValues.remove(qolip.qolipCode.trim().toUpperCase());
            }
            _scannedQolipCodes.clear();
            _quickScanStatus = '';
          });
        },
        qolipRequirementsLoaded: retainingPresentation
            ? presentation.qolipRequirementsLoaded
            : _qolipRequirementsLoaded && !_qolipRequirementsLoading &&
                _qolipRequirementsError.isEmpty,
        qolipRequirementsStatusText: retainingPresentation
            ? presentation.qolipRequirementsStatusText
            : _qolipRequirementsStatusText,
        startMaterialsExpanded: _startMaterialsExpanded,
        onToggleStartMaterialsExpanded: () {
          setState(() => _startMaterialsExpanded = !_startMaterialsExpanded);
        },
        materialsExpanded: _materialsExpanded,
        onToggleMaterialsExpanded: () {
          setState(() => _materialsExpanded = !_materialsExpanded);
          if (_materialsExpanded && !_queueActionBusy) {
            unawaited(_loadMaterialAssignments(showLoading: false));
          }
        },
        qolipsExpanded: _qolipsExpanded,
        onToggleQolipsExpanded: () {
          setState(() => _qolipsExpanded = !_qolipsExpanded);
        },
        attachedQolips: _attachedQolips,
        attachedQolipsLoading: _attachedQolipsLoading,
        attachedQolipsError: _attachedQolipsError,
        attachedQolipsExpanded: _attachedQolipsExpanded,
        onToggleAttachedQolipsExpanded: () {
          setState(
            () => _attachedQolipsExpanded = !_attachedQolipsExpanded,
          );
        },
        mapExpanded: _mapExpanded,
        onToggleMapExpanded: () {
          setState(() {
            final nextExpanded = !_mapExpanded;
            _mapExpanded = nextExpanded;
            if (widget.workerMode) {
              _summaryExpanded = nextExpanded;
            }
          });
        },
        onTapMapApparatus: _showMapApparatusWipHistory,
        summaryExpanded: _summaryExpanded,
        onToggleSummaryExpanded: () {
          setState(() {
            final nextExpanded = !_summaryExpanded;
            _summaryExpanded = nextExpanded;
            if (widget.workerMode) {
              _mapExpanded = nextExpanded;
            }
          });
        },
        onMaterialIntake: _toggleMaterialIntakeMode,
        onStart: _handleStartAction,
        onPrintPreflightPassed: () => unawaited(_runPrintPreflight('passed')),
        onPrintPreflightFailed: () => unawaited(_runPrintPreflight('failed')),
        onPrintPreflightFreeze: () => unawaited(_runPrintPreflightFreeze()),
        onPause: () => unawaited(_runProgressAction('pause')),
        onMerge: _toggleMergeScanMode,
        onRollComplete: () => unawaited(_runProgressAction('roll_complete')),
        onComplete: () => unawaited(_handleCompleteAction()),
        onResume: () => unawaited(_handleResumeAction(displayedPause)),
        orderControlState: _effectiveOrderControlState,
        allowMaterialUnlink: _allowMaterialUnlink,
        onUnlinkMaterial: _unlinkMaterialAssignment,
        unlinkingMaterialBarcode: _unlinkingMaterialBarcode,
      ),
    );
  }

  String _defaultQuickScanStatus() {
    final openingWipRequired =
        _queueActionControl?.interaction?.openingWipMode ==
            AdminQueuePreviousWipMode.scanRequired;
    final waitingCount = _availableOpeningWipBatches.length;
    if (openingWipRequired &&
        waitingCount > 0 &&
        _queueActionControl?.interaction?.previousWipMode !=
            AdminQueuePreviousWipMode.scanRequired) {
      return context.l10n.productionText(
        'worker.opening_wip.scanner_prompt',
        values: {'count': waitingCount},
      );
    }
    return context.l10n.productionText('worker.scanner.prompt');
  }

  /// Loads the calculate-page photo for the sheet thumbnail. Missing photos
  /// are normal (old orders): the API returns null on 404 and the thumbnail
  /// falls back to the receipt icon. The server resolves the photo through the
  /// map first and the template archive as fallback.
  Future<void> _loadOrderImage() async {
    final map = widget.order.map;
    if (map.id.trim().isEmpty) return;
    setState(() => _orderImageLoading = true);
    try {
      final bytes = await MobileApi.instance.adminProductionMapOrderImage(
          map.id,
          imageId: map.imageId,
          thumbnail: true);
      if (!mounted) return;
      setState(() {
        // Keep one buffer for this loaded photo: MemoryImage uses its identity
        // as the cache key, so sheet actions must not create fresh copies.
        _orderImageBytes = bytes == null
            ? null
            : bytes is Uint8List
                ? bytes
                : Uint8List.fromList(bytes);
        _orderImageLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      debugPrint('Order image load failed: $error');
      setState(() => _orderImageLoading = false);
    }
  }

  void _handleOrderImageTap() {
    unawaited(_openOrderImage());
  }

  Future<void> _openOrderImage() async {
    final map = widget.order.map;
    _showProductionMapOrderImageDialog(
        context,
        OrderImageProvider(
          MobileApi.instance
              .adminProductionMapOrderImageUrl(map.id, imageId: map.imageId),
        ));
  }

  Future<void> _loadInitialInteractionAndScan() async {
    final orderId = widget.order.map.id.trim();
    final apparatus = widget.apparatus?.id.trim() ?? '';
    final scope = currentSessionReadScope();
    final actionGeneration = _actionControlGeneration;
    final loadGeneration = _scanBootstrapGeneration + 1;
    try {
      await _loadInteractionContractAndSections();
      if (!mounted || !_materialContextIsCurrent(orderId, apparatus) ||
          scope != currentSessionReadScope()) {
        return;
      }
      if (loadGeneration != _scanBootstrapGeneration ||
          !_liveAllowsScanControl(_scanBootstrapRevision, _scanBootstrapEpoch) ||
          actionGeneration != _actionControlGeneration ||
          !_queueActionContractSynchronized) {
        if (widget.initialScanQrPayload.trim().isNotEmpty ||
            widget.initialOrderSwitchBatch != null) {
          await _showWipScanGuidance(context.l10n.productionText('worker.qr.scan_state_changed'));
        }
        return;
      }
      final qrPayload = widget.initialScanQrPayload.trim();
      if (qrPayload.isNotEmpty) {
        final prepared = widget.initialFabPreparedScan;
        if (_initialFabBootstrapAccepted && prepared != null &&
            prepared.bootstrap.validatedProgress != null) {
          final accepted = await _acceptInitialFabScan(prepared);
          if (!mounted || scope != currentSessionReadScope()) return;
          if (!accepted) {
            await _showWipScanGuidance(
                context.l10n.productionText('worker.qr.scan_state_changed'));
          }
          return;
        }
        // Validate the FAB's QR without mounting a second camera. Scan tasks
        // stay authoritative so rejected or incomplete scans can resume below.
        await _handleQuickScan(qrPayload);
      } else if (widget.initialOrderSwitchBatch != null) {
        await _runInitialOrderSwitchFlow();
      }
    } finally {
      if (mounted && _initialQrScanPending) {
        setState(() => _initialQrScanPending = false);
      }
    }
  }

  Future<void> _loadInteractionContractAndSections() async {
    if (widget.detailPending) return;
    _cancelScheduledDetailRecovery();
    _detailRecoveryNeeded = false;
    _detailRecoveryEventCursor = null;
    _detailRecoveryCursor = _currentDetailRecoveryCursor();
    try {
      await _readInteractionContractAndSections();
    } finally {
      _drainDetailRecoveryFromStream();
      _scheduleDetailRecovery();
    }
  }

  Future<void> _readInteractionContractAndSections() async {
    // Preparation displays only the order summary and formulas. Hidden worker
    // controls, WIP, materials and molds are not part of that sheet.
    if (!widget.workerMode &&
        AppSession.instance.operationalProfile?.role == UserRole.tayyorlovMasteri) {
      return;
    }
    _detailSectionsNeedReload = false;
    final generation = ++_scanBootstrapGeneration;
    _scanBootstrapRevision = null;
    _scanBootstrapEpoch = '';
    if (await _loadScanBootstrap(generation)) return;
    if (!mounted || generation != _scanBootstrapGeneration) return;
    if (widget.apparatus != null) {
      final controlGeneration = _actionControlGeneration;
      try {
        final prepared =
            (_useInitialControlOnce || widget.scopedWorkerDetail)
                ? _canonicalDetailControl() : null;
        _useInitialControlOnce = false;
        final refreshed =
            prepared?.control ?? await _loadCurrentQueueActionControl();
        if (prepared != null) _applyDetailControl(prepared);
        // A canonical update can retire this awaited read. Its null or failed
        // result must not withdraw the replacement control.
        if (!mounted || generation != _scanBootstrapGeneration ||
            controlGeneration != _actionControlGeneration ||
            _detailReadScope != currentSessionReadScope()) {
          return;
        }
        if (refreshed?.isConsistentWith(
              _orderControlState,
              queueState: _queueStates[widget.order.map.id.trim()],
            ) ==
            true) {
          setState(() => _queueActionControl = refreshed);
        } else {
          debugPrint(
            'Invalid production interaction contract for '
            '${widget.order.map.id.trim()} at '
            '${widget.apparatus?.name.trim() ?? ''}',
          );
          setState(() => _queueActionControl = null);
          if (!widget.workerMode) {
            _showSheetNotice(
              context.l10n.productionText('worker.error.sync'),
            );
          }
          _markDetailRecoveryNeeded();
        }
      } catch (error) {
        if (!mounted || generation != _scanBootstrapGeneration ||
            controlGeneration != _actionControlGeneration ||
            _detailReadScope != currentSessionReadScope()) {
          return;
        }
        debugPrint('Production interaction contract refresh failed: $error');
        setState(() => _queueActionControl = null);
        if (!widget.workerMode) {
          _showSheetNotice(
            context.l10n.productionText('worker.error.sync'),
          );
        }
        _markDetailRecoveryNeeded(error: error);
      }
    }
    if (!mounted) return;
    await Future.wait([
      _loadMaterialAssignments(),
      _loadInputProgressBatches(),
      _loadQolipRequirements(),
      _loadAttachedQolips(),
    ]);
  }

  Future<void> _loadAttachedQolips() async {
    // Workers use the order's start requirements, not the Qolip warehouse API.
    if (widget.workerMode) return;
    final generation = ++_attachedQolipsLoadGeneration;
    final itemCode = widget.order.map.productCode.trim();
    if (itemCode.isEmpty) {
      if (!mounted || generation != _attachedQolipsLoadGeneration) return;
      setState(() {
        _attachedQolips = const [];
        _attachedQolipsLoading = false;
        _attachedQolipsError = '';
      });
      return;
    }
    if (mounted && generation == _attachedQolipsLoadGeneration) {
      setState(() {
        _attachedQolipsLoading = true;
        _attachedQolipsError = '';
      });
    }
    try {
      final products = AppSession.instance.operationalProfile?.role ==
              UserRole.materialTaminotchi
          ? (await MobileApi.instance.qolipOrderProducts([widget.order.map.id]))
              .values
              .whereType<QolipProduct>()
              .toList()
          : await MobileApi.instance.qolipProductMolds(itemCode);
      if (!mounted || generation != _attachedQolipsLoadGeneration) return;
      final seen = <String>{};
      final qolips = [
        for (final product in products)
          if (product.qolipCode.trim().isNotEmpty &&
              seen.add(product.qolipCode.trim().toLowerCase()))
            product,
      ]..sort(
          (left, right) => left.qolipCode
              .toLowerCase()
              .compareTo(right.qolipCode.toLowerCase()),
        );
      setState(() {
        _attachedQolips = qolips;
        _attachedQolipsLoading = false;
        _attachedQolipsError = '';
      });
    } catch (error) {
      if (!mounted || generation != _attachedQolipsLoadGeneration) return;
      setState(() {
        _attachedQolips = const [];
        _attachedQolipsLoading = false;
        _attachedQolipsError = error is MobileApiException
            ? error.message
            : context.l10n.adminText('production.qolip_load_failed');
      });
    }
  }

  Future<_MaterialAssignmentsSnapshot> _fetchMaterialAssignments({
    required String orderId,
    required String apparatus,
    required List<String> materialBarcodes,
    List<AdminRawMaterialAssignment>? preparedAssignments,
  }) async {
    final isMaterialTaminotchi =
        AppSession.instance.operationalProfile?.role == UserRole.materialTaminotchi;
    late final List<AdminRawMaterialAssignment> assignments;
    var startAssignments = const <AdminRawMaterialAssignment>[];
    var intakeCandidates = const <AdminRawMaterialAssignment>[];
    AdminRawMaterialStartRequirements? requirements;
    if (apparatus.isEmpty || isMaterialTaminotchi) {
      assignments = await MobileApi.instance.adminRawMaterialAssignments(
        orderId: orderId,
        apparatus: isMaterialTaminotchi ? '' : apparatus,
      );
    } else {
      final interaction = _queueActionControl?.interaction;
      if (_queueActionContractSynchronized &&
          interaction?.startMaterialsMode ==
              AdminQueueStartMaterialsMode.scanRequired) {
        requirements =
            await MobileApi.instance.adminRawMaterialStartRequirements(
          orderId: orderId,
          apparatus: apparatus,
          materialBarcodes: materialBarcodes,
        );
        assignments = requirements.assignments
            .where(
              (assignment) => assignment.apparatus.trim() == apparatus,
            )
            .toList(growable: false);
        startAssignments = requirements.startAssignments
            .where(
              (assignment) => assignment.apparatus.trim() == apparatus,
            )
            .toList(growable: false);
      } else {
        assignments = preparedAssignments ?? await MobileApi.instance.adminRawMaterialAssignments(
          orderId: orderId,
          apparatus: apparatus,
        );
        if (_detailUiState.materialIntakeAllowed) {
          intakeCandidates =
              await MobileApi.instance.adminRawMaterialIntakeCandidates(
            orderId: orderId,
            apparatus: apparatus,
          );
        }
      }
    }
    return _MaterialAssignmentsSnapshot(
      assignments: assignments,
      startAssignments: startAssignments,
      intakeCandidateAssignments: intakeCandidates,
      requirements: requirements,
    );
  }

  void _applyMaterialAssignmentsSnapshot(
    _MaterialAssignmentsSnapshot snapshot,
  ) {
    final eligibleBarcodes = snapshot.requirements == null
        ? null
        : snapshot.startAssignments
            .map((assignment) => _materialBarcodeKey(assignment.barcode))
            .toSet();
    setState(() {
      _materialAssignments = snapshot.assignments;
      _startAssignments = snapshot.startAssignments;
      _intakeCandidateAssignments = snapshot.intakeCandidateAssignments;
      _materialStartRequirements = snapshot.requirements;
      if (_intakeCandidateAssignments.isEmpty) {
        _closeMaterialIntakeScanner();
      }
      if (eligibleBarcodes != null) {
        _scannedMaterialBarcodes.removeWhere(
          (barcode) => !eligibleBarcodes.contains(barcode),
        );
      }
      _materialsLoading = false;
      _materialsHaveLoaded = true;
      _materialsError = '';
      _materialSectionNeedsRecovery = false;
    });
    _scheduleDetailRecovery();
  }

  bool _materialContextIsCurrent(String orderId, String apparatus) {
    return mounted &&
        _detailReadScope == currentSessionReadScope() &&
        widget.order.map.id.trim() == orderId &&
        (widget.apparatus?.id.trim() ?? '') == apparatus;
  }

  Future<bool> _loadMaterialAssignments({
    bool showLoading = true,
    bool Function()? readIsCurrent,
    List<AdminRawMaterialAssignment>? preparedAssignments,
  }) async {
    final loadGeneration = ++_materialLoadGeneration;
    final orderId = widget.order.map.id.trim();
    final apparatus = widget.apparatus?.id.trim() ?? '';
    if (mounted) {
      setState(() {
        if (showLoading) {
          _materialsLoading = true;
        }
        _materialsError = '';
      });
    }
    try {
      final snapshot = await _fetchMaterialAssignments(
        orderId: orderId,
        apparatus: apparatus,
        materialBarcodes: _scannedMaterialBarcodes.toList(growable: false),
        preparedAssignments: preparedAssignments,
      ).timeout(_queueActionControlRefreshTimeout);
      if (!_materialContextIsCurrent(orderId, apparatus) ||
          readIsCurrent?.call() == false ||
          loadGeneration != _materialLoadGeneration) {
        return false;
      }
      _applyMaterialAssignmentsSnapshot(snapshot);
      return true;
    } catch (error, stackTrace) {
      if (!_materialContextIsCurrent(orderId, apparatus) ||
          readIsCurrent?.call() == false ||
          loadGeneration != _materialLoadGeneration) {
        return false;
      }
      setState(() {
        _materialAssignments = const [];
        _startAssignments = const [];
        _intakeCandidateAssignments = const [];
        _closeMaterialIntakeScanner();
        _materialStartRequirements = null;
        _materialsLoading = false;
        _materialsError = error is MobileApiException ||
                error is TimeoutException ||
                error is http.ClientException
            ? _readOnlyQueueActionErrorText(error, context.l10n)
            : context.l10n.productionText('worker.materials.load_failed');
        _materialSectionNeedsRecovery =
            _retryableMaterialSectionReadError(error);
      });
      debugPrint('Production material read failed: order=$orderId '
          'apparatus=$apparatus type=${error.runtimeType}'
          '${error is MobileApiException ? ' code=${error.code} status=${error.statusCode}' : ''}');
      debugPrintStack(stackTrace: stackTrace);
      _scheduleDetailRecovery();
      return false;
    }
  }

  List<AdminRawMaterialAssignment> _startMaterialAssignments() {
    if (_materialStartRequirements == null) {
      // Training materials are attached to the training order even when the
      // backend intentionally hides the normal start-material gate.
      return _isTrainingOrder ? _materialAssignments : const [];
    }
    return _startAssignments;
  }

  Future<void> _unlinkMaterialAssignment(
    AdminRawMaterialAssignment assignment,
  ) async {
    if (!_allowMaterialUnlink ||
        !_rawMaterialAssignmentCanBeUnlinked(assignment) ||
        _unlinkingMaterialBarcode.isNotEmpty) {
      return;
    }
    final confirmed = await showM3ConfirmDialog(
          context: context,
          title: context.l10n.productionText('worker.material.unlink.title'),
          message: context.l10n.productionText(
            'worker.material.unlink.message',
          ),
          cancelLabel: context.l10n.productionText('worker.action.cancel'),
          confirmLabel: context.l10n.productionText(
            'worker.material.unlink.confirm',
          ),
          destructive: true,
          verticalActions: true,
          confirmButtonKey:
              const ValueKey('production-material-confirm-unlink'),
        ) ??
        false;
    if (!confirmed || !mounted) {
      return;
    }
    final barcode = _materialBarcodeKey(assignment.barcode);
    setState(() => _unlinkingMaterialBarcode = barcode);
    try {
      await MobileApi.instance.adminUnlinkRawMaterialAssignment(
        orderId: assignment.orderId,
        barcode: assignment.barcode,
      );
      await _loadMaterialAssignments(showLoading: false);
      if (mounted) {
        _showSheetNotice(
          context.l10n.productionText('worker.material.unlink.success'),
          tone: TopNoticeTone.success,
        );
      }
    } on MobileApiException catch (error) {
      if (mounted) {
        _showSheetNotice(error.message);
      }
    } catch (_) {
      if (mounted) {
        _showSheetNotice(
          context.l10n.productionText('worker.material.unlink.failed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _unlinkingMaterialBarcode = '');
      }
    }
  }

  Future<void> _loadQolipRequirements({bool Function()? readIsCurrent}) async {
    // Admin information sheets show attached-mold counts separately. Start/
    // resume scan requirements are not rendered when this viewer cannot act.
    if (!widget.workerMode && !widget.canManageQueue) return;
    final apparatus = widget.apparatus?.id.trim() ?? '';
    final orderId = widget.order.map.id.trim();
    final generation = ++_qolipRequirementsGeneration;
    final automaticMode = _automaticQolipMode;
    final readRevision = _acceptedDetailControl?.revision;
    if (automaticMode) _automaticQolipRequestedRevision = readRevision;
    final policyRevision = _queueActionControl?.interaction?.qolipPolicyRevision;
    bool current() => generation == _qolipRequirementsGeneration &&
        (!automaticMode || readRevision == _acceptedDetailControl?.revision) &&
        automaticMode == _automaticQolipMode &&
        policyRevision == _queueActionControl?.interaction?.qolipPolicyRevision;
    if (!_queueActionContractSynchronized ||
        _queueActionControl?.interaction?.qolipMode !=
            AdminQueueQolipMode.scanRequired) {
      return;
    }
    if (mounted) {
      setState(() {
        _qolipRequirementsLoading = true;
        _qolipRequirementsLoaded = false;
        _qolipRequirementsError = '';
      });
    }
    try {
      final validation =
          await MobileApi.instance.adminProductionMapQolipRequirements(
        apparatus: apparatus,
        orderId: orderId,
        automaticConfirmation: automaticMode,
      );
      if (!mounted || !current() ||
          readIsCurrent?.call() == false ||
          widget.apparatus?.id.trim() != apparatus ||
          widget.order.map.id.trim() != orderId) {
        return;
      }
      setState(() {
        _acceptQolipRequirements(validation);
        _qolipRequirementsLoaded = true;
        _qolipRequirementsLoading = false;
        _qolipRequirementsError = '';
      });
    } catch (error) {
      if (!mounted || !current() ||
          readIsCurrent?.call() == false ||
          widget.apparatus?.id.trim() != apparatus ||
          widget.order.map.id.trim() != orderId) {
        return;
      }
      setState(() {
        _clearAutomaticQolips();
        _requiredQolips.clear();
        _qolipRequirementsLoading = false;
        _qolipRequirementsError = _readOnlyQueueActionErrorText(
          error,
          context.l10n,
        );
      });
    }
  }

  void _replaceRequiredQolips(
    Iterable<AdminProductionMapRequiredQolip> qolips,
  ) {
    _requiredQolips
      ..clear()
      ..addEntries(
        qolips.where((qolip) => qolip.qolipCode.trim().isNotEmpty).map(
              (qolip) => MapEntry(
                qolip.qolipCode.trim().toLowerCase(),
                qolip,
              ),
            ),
      );
  }

  bool _completionNeedsFullReport(String action) {
    return action == 'complete' &&
        (_queueActionControl?.completeRequiresFullReport ?? true);
  }

  Future<AdminApparatusQueueOrderActionControl?>
      _loadCurrentQueueActionControl() async {
    if (!mounted) return null;
    // Missing controls are expected while refreshing. Only a settled invalid
    // contract or failed refresh should produce the synchronization warning.
    setState(() => _actionControlLoads++);
    try {
      return await _fetchCurrentQueueActionControl();
    } finally {
      if (mounted) setState(() => _actionControlLoads--);
    }
  }

  Future<AdminApparatusQueueOrderActionControl?>
      _fetchCurrentQueueActionControl() async {
    final generation = _actionControlGeneration;
    final apparatus = widget.apparatus?.id.trim() ?? '';
    final orderId = widget.order.map.id.trim();
    if (apparatus.isEmpty || orderId.isEmpty) {
      return null;
    }
    if (widget.workerMode && !_isTrainingOrder && !_scanBootstrapUnsupported &&
        widget.currentQueueSnapshot != null &&
        !await TestModeController.instance.isEnabled()) {
      final bootstrap = await MobileApi.instance.adminOrderScanBootstrap(
            automaticQolipConfirmation: true,
        apparatus: apparatus, orderId: orderId, includeSections: false,
      ).timeout(_queueActionControlRefreshTimeout);
      if (!mounted || generation != _actionControlGeneration ||
          _detailReadScope != currentSessionReadScope()) {
        return null;
      }
      if (bootstrap != null) {
        if (!_liveAllowsDetailControl(bootstrap.controlState)) {
          throw const MobileApiException(
            code: 'order_scan_bootstrap_stale', message: 'Order control changed',
          );
        }
        setState(() => _applyDetailControl(bootstrap.controlState));
        return bootstrap.controlState.control;
      }
      _scanBootstrapUnsupported = true;
    }
    final snapshot = await MobileApi.instance
        .adminProductionMapQueueSnapshot(apparatus: apparatus, orderId: orderId)
        .timeout(_queueActionControlRefreshTimeout);
    final control = snapshot.queueActionControls[apparatus]?[orderId];
    final nextQueueStates = snapshot.queueStates[apparatus];
    final nextStageStates = snapshot.stageStates[orderId];
    final nextOrderControl = snapshot.orderControlFor(orderId);
    if (!mounted || generation != _actionControlGeneration) return null;
    if (_detailReadScope != currentSessionReadScope()) return null;
    final detailControl = control != null && snapshot.revision != null &&
            snapshot.epoch.isNotEmpty
        ? AdminPrintPreflightControlState(
          apparatus: apparatus, orderId: orderId, revision: snapshot.revision!,
          epoch: snapshot.epoch, control: control,
          queueState: nextQueueStates?[orderId] ?? '',
          stageStates: nextStageStates ?? const {}, orderControl: nextOrderControl,
        )
        : null;
    if ((detailControl != null && !_liveAllowsDetailControl(detailControl)) ||
        (detailControl == null && _pendingDetailRevision != null)) {
      throw const MobileApiException(
        code: 'order_scan_bootstrap_stale', message: 'Order control changed',
      );
    }
    if (mounted) {
      setState(() {
        _queueStates = Map<String, String>.from(nextQueueStates ?? const {});
        _stageStates = Map<String, String>.from(nextStageStates ?? const {});
        _orderControls = Map<String, AdminOrderControlState>.from(
          snapshot.orderControls,
        );
        _orderControlState = nextOrderControl;
        if (detailControl != null) _applyDetailControl(detailControl);
      });
    }
    if (control?.isConsistentWith(
          nextOrderControl,
          queueState: snapshot.queueStates[apparatus]?[orderId],
        ) !=
        true) {
      return null;
    }
    return control;
  }

  Future<AdminProductionOrderFreezeDetails?>
      _loadAuthoritativeFreezeRequest() async {
    try {
      final control = await _loadCurrentQueueActionControl();
      if (!mounted) return null;
      final request = control?.freezeRequest;
      final apparatus = widget.apparatus?.id.trim() ?? '';
      final initialRequestId = widget.initialPauseRequestId.trim();
      final isPrintPreflight = control?.state.trim() == 'print_preflight' &&
          control?.printPreflight?.isInProgress == true;
      final valid = control != null &&
          (control.state.trim() == 'in_progress' || isPrintPreflight) &&
          request != null &&
          request.status.trim() == 'pending' &&
          request.requestId.trim().isNotEmpty &&
          (request.targetApparatus.trim() == apparatus ||
              (request.isGlobalWildcard &&
                  _orderControlState ==
                      AdminOrderControlState.freezeRequested)) &&
          (request.isGlobalWildcard ||
              (isPrintPreflight
                  ? request.targetSessionId.trim().isEmpty
                  : request.targetSessionId.trim().isNotEmpty)) &&
          (initialRequestId.isEmpty ||
              request.requestId.trim() == initialRequestId);
      if (!valid) {
        _showSheetNotice(
          context.l10n.productionText(
            'worker.freeze.safe_stop.metadata_missing',
          ),
        );
        return null;
      }
      setState(() => _queueActionControl = control);
      return request;
    } catch (_) {
      if (mounted) {
        _showSheetNotice(
          context.l10n.productionText(
            'worker.freeze.safe_stop.metadata_missing',
          ),
        );
      }
      return null;
    }
  }

  void _handleStartAction() {
    final uiState = _detailUiState;
    final preflight = uiState.printPreflight;
    if (uiState.showPrintPreflightHold) {
      unawaited(_runPrintPreflight('hold'));
    } else if (preflight?.isPassed == true) {
      unawaited(_runQueueAction('start', preflightHoldId: preflight!.holdId));
    } else {
      unawaited(_runQueueAction('start'));
    }
  }

  Future<bool> _runPrintPreflightFreeze() async {
    if (widget.workerMode && !_queueActionContractSynchronized) {
      return false;
    }
    final request = await _loadAuthoritativeFreezeRequest();
    if (!mounted || request == null) return false;
    final control = _queueActionControl;
    final isPrintPreflight = control?.state.trim() == 'print_preflight' &&
        control?.printPreflight?.isInProgress == true;
    if (!isPrintPreflight) return false;
    final completed = await _runQueueAction(
      'freeze',
      freezeRequestId: request.requestId,
    );
    if (mounted && completed) {
      _showSheetNotice(
        context.l10n.productionText('worker.freeze.print_preflight.success'),
        tone: TopNoticeTone.success,
      );
    }
    return completed;
  }

  Future<AdminPrintPreflightHold?> _runPrintPreflight(
    String action,
  ) async {
    final apparatus = widget.apparatus?.id.trim() ?? '';
    final orderId = widget.order.map.id.trim();
    final currentHold = _queueActionControl?.printPreflight;
    if (apparatus.isEmpty ||
        orderId.isEmpty ||
        _queueActionBusy ||
        !_queueActionContractSynchronized) {
      return null;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final requestHoldId = action == 'hold'
        ? 'print-preflight:$orderId:$apparatus:$stamp'
        : currentHold?.holdId ?? '';
    final idempotencyKey = action == 'hold' ? requestHoldId : '';
    if (widget.beginPrintPreflight?.call() == false) return null;
    _ownsPrintPreflight = true;
    setState(() {
      _widgetControlRetired = true;
      _actionControlGeneration++;
      _actionInFlight = true;
      _lastQueueActionPrintFailed = false;
    });
    try {
      final response = await MobileApi.instance
          .adminPrintPreflight(
            apparatus: apparatus,
            orderId: orderId,
            action: action,
            holdId: requestHoldId,
            idempotencyKey: idempotencyKey,
            expectedRevision: action == 'hold' ? null : currentHold?.revision,
          )
          .timeout(_queueActionUiTimeout);
      if (!_materialContextIsCurrent(orderId, apparatus) ||
          _detailReadScope != currentSessionReadScope()) {
        return null;
      }
      final controlState = response.controlState;
      setState(() {
        _actionControlGeneration++;
        _actionInFlight = false;
      });
      if (_installDetailControl(controlState)) {
        _refreshDetailSections(refreshDisplayOnlyMaterials: false);
      } else {
        setState(() {
          _queueActionControl = null;
          _lastWorkerPresentation = null;
        });
        unawaited(_refreshQueueActionControlAfterWrite());
      }
      return response.hold;
    } catch (error) {
      if (!mounted || !_materialContextIsCurrent(orderId, apparatus) ||
          _detailReadScope != currentSessionReadScope()) {
        return null;
      }
      setState(() {
        _actionControlGeneration++;
        _actionInFlight = false;
        _queueActionControl = null;
        _lastWorkerPresentation = null;
      });
      unawaited(_refreshQueueActionControlAfterWrite());
      _showSheetNotice(error is TimeoutException
          ? context.l10n.productionText('worker.notice.action_sent')
          : _sheetActionErrorText(error), tone: error is TimeoutException ? TopNoticeTone.success : TopNoticeTone.error);
      return null;
    } finally {
      widget.endPrintPreflight?.call();
      _ownsPrintPreflight = false;
      if (mounted && _actionInFlight) setState(() => _actionInFlight = false);
      _scheduleDetailRecovery();
    }
  }

  Future<bool> _runQueueAction(
    String action, {
    _ProgressQtyInput? progressInput,
    String uom = '',
    String qrPayload = '',
    String progressBatchId = '',
    String driverUrl = '',
    PrintTransport printTransport = PrintTransport.wifi,
    String printer = '',
    String printMode = '',
    UsbPrinterProfile? offlinePrinter,
    BluetoothPrinterProfile? bluetoothPrinter,
    String completionRequestNote = '',
    bool workerHandoff = false,
    bool removeRollFromApparatus = false,
    bool freezeWithIssue = false,
    String issueNote = '',
    String rollCycleId = '',
    String freezeRequestId = '',
    String preflightHoldId = '',
    bool surfaceRezkaBobinaConflict = false,
  }) async {
    final l10n = context.l10n;
    if (freezeWithIssue && !_stageFreezeSupported) {
      _showSheetNotice(
          'Server bosqich bo‘yicha muzlatishni qo‘llamaydi. Serverni yangilang.');
      return false;
    }
    final actionOrderId = widget.order.map.id.trim();
    final actionApparatus = widget.apparatus?.id.trim() ?? '';
    if (_queueActionBusy ||
        _initialQrScanPending ||
        !_queueActionContractSynchronized ||
        _queueActionControl?.allows(action) != true) {
      return false;
    }
    // The displayed server contract is a UX hint, not write authority. The
    // POST validates current queue/material/WIP/tooling state under its lock
    // and transaction. A full snapshot GET here cannot prevent a race and
    // used to add an entire network round trip to every click.
    final latestControl = _queueActionControl;
    if (action == 'complete' &&
        widget.apparatus?.operation.trim() == 'print' &&
        (progressInput?.closingOutputBatchId ?? '') !=
            latestControl?.closingOutputBatchId) {
      _showSheetNotice(l10n.productionText('worker.error.sync'));
      return false;
    }
    final prepared = _prepareReadOnlyQueueAction(
      action: action,
      orderWidthMm: widget.order.map.widthMm,
      apparatus: widget.apparatus,
      onQueueAction: widget.onQueueAction,
      actionInFlight: _queueActionBusy,
      materialAssignments: _startMaterialAssignments(),
      materialRequirements: _materialStartRequirements,
      materialsLoading: _materialsLoading,
      materialsError: _materialsError,
      queueActionControl: _queueActionControl,
      scannedMaterialBarcodes: _scannedMaterialBarcodes,
      startInputProgressBatch: _startInputProgressBatch,
      startInputOpeningWipBatch: _startInputOpeningWipBatch,
      qolipScanned: _qolipsConfirmedForStart,
      l10n: l10n,
    );
    if (prepared == null) {
      return false;
    }
    if (prepared.blockReason != null) {
      _showSheetNotice(prepared.blockReason!);
      return false;
    }
    final qolipCodes = _qolipCodesForQueueAction(action, prepared);
    if (!mounted || qolipCodes == null) {
      return false;
    }
    final operation = ++_queueActionOperation;
    setState(() {
      _actionControlGeneration++;
      _widgetControlRetired = true;
      _actionInFlight = true;
      _lastQueueActionPrintFailed = false;
    });
    try {
      final states = await prepared
          .onQueueAction(
            _readOnlyQueueActionRequest(
              prepared: prepared,
              order: widget.order,
              action: action,
              progressInput: progressInput,
              pauseId: action == 'resume' ? latestControl?.pauseId ?? '' : '',
              rollCycleId: rollCycleId,
              uom: uom,
              qrPayload: qrPayload,
              progressBatchId: progressBatchId,
              customerName: widget.customerName?.trim().isNotEmpty == true
                  ? widget.customerName!.trim()
                  : widget.order.map.customerName.trim(),
              driverUrl: driverUrl,
              printTransport: printTransport,
              printer: printer,
              printMode: printMode,
              completionRequestNote: completionRequestNote,
              qolipCodes: qolipCodes,
              qolipConfirmation: const {'start', 'resume'}.contains(action)
                  ? _automaticQolipConfirmation : null,
              workerHandoff: workerHandoff,
              removeRollFromApparatus: removeRollFromApparatus,
              freezeWithIssue: freezeWithIssue,
              issueNote: issueNote,
              freezeRequestId: freezeRequestId,
              printPreflightHoldId: preflightHoldId,
            ),
          )
          .timeout(_queueActionUiTimeout);
      if (!mounted || !_materialContextIsCurrent(actionOrderId, actionApparatus) ||
          _detailReadScope != currentSessionReadScope()) {
        return false;
      }
      setState(() {
        _actionInFlight = false;
        if (states != null && progressInput != null) {
          _workerOutputRevision++;
        }
        if (states != null &&
            !(widget.workerMode && states.hasSnapshotCursor && !_isTrainingOrder)) {
          _queueStates = states.states;
          if (states.orderControl != null) {
            _orderControlState = states.orderControl!;
            _orderControls[widget.order.map.id.trim()] = states.orderControl!;
          }
          // Do not invent permissions from the new state. The next controls
          // arrive separately, without holding the completed action open.
          _queueActionControl = null;
          _lastWorkerPresentation = null;
        }
        if (_queueActionShouldClearStartInputProgress(
          action: action,
          result: states,
        )) {
          _startInputProgressBatch = null;
          _startInputOpeningWipBatch = null;
        }
        if (const {'start', 'resume'}.contains(action) && states != null) {
          _clearAutomaticQolips();
          _scannedQolipCodes.clear();
          _requiredQolips.clear();
          _qolipsExpanded = false;
        }
      });
      if (states != null) {
        if (widget.workerMode && states.hasSnapshotCursor && !_isTrainingOrder) {
          if (_retiredDetailEpochs.contains(states.epoch)) {
            _pendingDetailRevision = null;
          } else {
            _pendingDetailRevision = states.revision;
            _pendingDetailEpoch = states.epoch;
          }
        }
        final responseControl = states.controlState;
        final responseCoversWrite = !states.hasSnapshotCursor ||
            (responseControl?.epoch == states.epoch &&
                (responseControl?.revision ?? -1) >= states.revision!);
        final installed =
            (responseCoversWrite && _installDetailControl(responseControl)) ||
            (widget.workerMode && states.hasSnapshotCursor && !_isTrainingOrder &&
                (_installCanonicalDetailSnapshot() ||
                    _installDetailControl(_acceptedDetailControl)));
        if (installed) {
          _refreshDetailSections();
        } else {
          // The write is acknowledged. Read its controls immediately when
          // neither the response nor live state covers it; no timer is needed.
          setState(() {
            _queueActionControl = null;
            _lastWorkerPresentation = null;
          });
          unawaited(_refreshQueueActionControlAfterWrite());
        }
      }
      if (states != null && action == 'start' && widget.workerMode &&
          AppSession.instance.operationalProfile?.role == UserRole.aparatchi &&
          !_isTrainingOrder && prepared.scannedMaterialBarcodes.length > 1) {
        unawaited(showMixedRollJournalAfterStart(context,
          order: actionOrderId, apparatus: actionApparatus,
          stage: latestControl?.stageNodeId ?? '',
          scanned: Set.of(prepared.scannedMaterialBarcodes),
          isCurrent: () => _materialContextIsCurrent(actionOrderId, actionApparatus) &&
              operation == _queueActionOperation,
        ));
      }
      if (action == 'resume' && states?.states[actionOrderId] == 'paused') {
        // The server acknowledged an earlier resume and kept a later pause.
        _showSheetNotice(
            l10n.productionText('worker.error.resume_pause_changed'));
        return false;
      }
      if (states?.completionRequest != null) {
        return false;
      }
      final printJobs = states == null
          ? const <UsbRpsPrintRequest>[]
          : states.printJobs.isNotEmpty
              ? states.printJobs
              : states.printJob == null
                  ? const <UsbRpsPrintRequest>[]
                  : [states.printJob!];
      if (states != null && printTransport.isLocal && printJobs.isNotEmpty) {
        try {
          for (final printJob in printJobs) {
            await PrintService.printRps(
              printJob,
              printerProfile: offlinePrinter,
              bluetoothPrinter: bluetoothPrinter,
              transport: printTransport,
            );
          }
        } catch (_) {
          if (mounted) {
            _lastQueueActionPrintFailed = true;
            _showSheetNotice(
              context.l10n.productionText(
                'worker.notice.action_print_failed',
              ),
            );
          }
        }
      }
      return states != null;
    } catch (error) {
      if (!_materialContextIsCurrent(actionOrderId, actionApparatus) ||
          _detailReadScope != currentSessionReadScope()) {
        return false;
      }
      if (surfaceRezkaBobinaConflict &&
          error is MobileApiException &&
          error.code == 'rezka_bobina_mode_changed') {
        rethrow;
      }
      if (error is TimeoutException && action == 'merge') {
        AdminApparatusQueueOrderActionControl? reconciledControl;
        try {
          reconciledControl = await _loadCurrentQueueActionControl();
        } catch (_) {
          reconciledControl = null;
        }
        if (!mounted) {
          return false;
        }
        final mergeConfirmed = _rezkaMergeControlAdvanced(
          latestControl,
          reconciledControl,
        );
        setState(() {
          _actionInFlight = false;
          if (mergeConfirmed) {
            _queueActionControl = reconciledControl;
          } else {
            // A timed-out write can still finish on the server. Close Merge
            // scanning until a fresh authoritative contract is loaded so a
            // third WIP cannot be spliced accidentally.
            _queueActionControl = null;
            _mergeScanMode = false;
            _seenQuickScanValues.clear();
            _quickScanStatus = l10n.productionText(
              'worker.notice.action_sent',
            );
          }
        });
        if (mergeConfirmed) {
          unawaited(_loadInputProgressBatches());
          return true;
        }
        _showSheetNotice(l10n.productionText('worker.notice.action_sent'), tone: TopNoticeTone.success);
        return false;
      }
      if (!mounted) {
        return false;
      }
      final requirementsChanged =
          error is MobileApiException && error.code == 'qolip_scan_incomplete';
      setState(() {
        _actionInFlight = false;
        if (const {'start', 'resume'}.contains(action)) {
          _clearAutomaticQolips();
        }
        if (const {'start', 'resume'}.contains(action) && _queueActionShouldClearQolipScan(error)) {
          _scannedQolipCodes.clear();
          if (requirementsChanged) {
            _requiredQolips.clear();
          }
          _qolipsExpanded = false;
        }
      });
      if (requirementsChanged) {
        unawaited(_loadQolipRequirements());
      }
      // Never keep a stale, permissive contract after a rejected/uncertain
      // write. Refresh is read-only; no automatic replay of a mutation.
      setState(() => _queueActionControl = null);
      if (action == 'merge') {
        var message = _sheetActionErrorText(error);
        try {
          final changedState = await _currentWipScanGuidance();
          if (error is MobileApiException && const {
            'queue_action_not_allowed', 'apparatus_busy', 'order_frozen',
            'order_freeze_requested', 'order_scan_bootstrap_stale',
          }.contains(error.code)) {
            message = changedState;
          }
        } catch (_) {
          // Preserve the exact server rejection if its follow-up read fails.
        }
        if (!mounted) return false;
        setState(() => _mergeScanMode = false);
        await _showWipScanGuidance(message);
        return false;
      }
      unawaited(_refreshQueueActionControlAfterWrite());
      _showSheetNotice(
        error is TimeoutException
            ? context.l10n.productionText('worker.notice.action_sent')
            : _sheetActionErrorText(error),
        tone: error is TimeoutException ? TopNoticeTone.success : TopNoticeTone.error,
      );
      return false;
    } finally {
      if (mounted && operation == _queueActionOperation && _actionInFlight) {
        setState(() => _actionInFlight = false);
      }
    }
  }

  Future<void> _refreshQueueActionControlAfterWrite() async {
    if (_detailRefreshGeneration == _actionControlGeneration) return;
    _cancelScheduledDetailRecovery();
    _detailRecoveryNeeded = false;
    _detailRecoveryEventCursor = null;
    _detailRecoveryCursor = _currentDetailRecoveryCursor();
    final generation = ++_actionControlGeneration;
    final scanGeneration = _scanBootstrapGeneration;
    _detailRefreshGeneration = generation;
    try {
      final control = await _loadCurrentQueueActionControl();
      if (!mounted || generation != _actionControlGeneration ||
          scanGeneration != _scanBootstrapGeneration ||
          _detailReadScope != currentSessionReadScope()) {
        return;
      }
      setState(() => _queueActionControl = control);
      if (!_queueActionContractSynchronized) {
        _markDetailRecoveryNeeded();
        return;
      }
      _pendingDetailRevision = null;
      _detailRecoveryNeeded = false;
      // Requirements depend on the new interaction, not the preceding action.
      _refreshDetailSections();
    } catch (error) {
      if (!mounted || generation != _actionControlGeneration ||
          scanGeneration != _scanBootstrapGeneration ||
          _detailReadScope != currentSessionReadScope()) {
        return;
      }
      if (!_queueActionContractSynchronized) {
        _markDetailRecoveryNeeded(error: error);
      }
      // The write already has its own result. A refresh failure must not be
      // reported as a failed write or hold the action's spinner open.
    } finally {
      if (_detailRefreshGeneration == generation) _detailRefreshGeneration = null;
      _drainDetailRecoveryFromStream();
      _scheduleDetailRecovery();
    }
  }

  List<String>? _qolipCodesForQueueAction(
    String action,
    _PreparedReadOnlyQueueAction prepared,
  ) {
    if ((action != 'start' && action != 'resume') ||
        _queueActionControl?.interaction?.qolipMode !=
            AdminQueueQolipMode.scanRequired) {
      return const [];
    }
    if (_automaticQolipMode) {
      if (_automaticQolipsReady) return const [];
      _showSheetNotice(_automaticQolipBlockingText);
      return null;
    }
    if (_scannedQolipCodes.isNotEmpty) {
      if (_allRequiredQolipsScanned) {
        return _scannedQolipCodes.values.toList(growable: false);
      }
      _showSheetNotice(
        context.l10n.productionText(
          'worker.error.scan_molds_count',
          values: {
            'scanned': _scannedQolipCodes.length,
            'required': _visibleRequiredQolips.length,
          },
        ),
      );
      return null;
    }
    _showSheetNotice(
      context.l10n.productionText('worker.error.scan_embedded_mold'),
    );
    return null;
  }

  void _showQuickScanFeedback(
    ProductionQuickScanFeedback feedback, {
    ProductionQuickScanHighlight highlight = ProductionQuickScanHighlight.none,
  }) {
    if (!mounted || feedback == ProductionQuickScanFeedback.none) return;
    _quickScanFeedbackColorTimer?.cancel();
    setState(() {
      _quickScanFeedback = feedback;
      _quickScanHighlight = highlight;
    });
    _quickScanFeedbackColorTimer = Timer(const Duration(seconds: 2), () {
      _quickScanFeedbackColorTimer = null;
      if (mounted) {
        setState(() {
          _quickScanFeedback = null;
          _quickScanHighlight = ProductionQuickScanHighlight.none;
        });
      }
    });
  }

  void _updateWipScanState(VoidCallback update) {
    if (mounted) setState(update);
  }

  Future<void> _handleQuickScan(String rawValue) async {
    final scanReadScope = currentSessionReadScope();
    if (!mounted || _detailReadScope != scanReadScope ||
        (widget.workerMode && !_queueActionContractSynchronized)) {
      return;
    }
    // A camera callback can arrive after the scan task has ended.
    final scanTasks = _quickScanTasks(_detailUiState);
    if (_wipGuidanceOpen || _mergeConfirmationPending ||
        (!scanTasks.visible && _ignoreClosedQuickScanCallbacks)) {
      return;
    }
    if (_quickScanInFlight || _queueActionBusy || _materialDeliveryPending) return;
    final normalized = rawMaterialBarcodeFromQr(rawValue).trim();
    final scanKey = normalized.toUpperCase();
    if (normalized.isEmpty || !_seenQuickScanValues.add(scanKey)) {
      return;
    }
    _wipScanHandled = false;
    setState(() {
      _quickScanActiveCount += 1;
      _quickScanStatus = context.l10n.productionText(
        'worker.scanner.checking',
      );
    });

    try {
      // A contextual or merge scan may be a raw-material QR. Resolve its
      // actual assignment before entering the WIP-only lookup/dialog flow.
      if ((!scanTasks.visible || scanTasks.merge) &&
          await _handleRawMaterialContextScan(
            normalized,
            mergeMode: scanTasks.merge,
          )) {
        return;
      }
      if (!scanTasks.visible) {
        await _checkWorkerWipScan(rawValue.trim(), _WorkerWipScanPurpose.context);
        return;
      }
      if (scanTasks.materialIntake) {
        final knownMaterial = _materialAssignmentForScannedBarcode(
          assignments: _intakeCandidateAssignments, barcode: normalized);
        if (knownMaterial != null) {
          await _showNotesForMaterialScan(knownMaterial.barcode);
          if (!mounted || scanReadScope != currentSessionReadScope()) return;
        } else {
          if (await _handleRawMaterialContextScan(normalized, mergeMode: false)) {
            return;
          }
          final wip = await _identifyWorkerWip(rawValue.trim());
          if (wip != null) {
            await _checkWorkerWipScan(rawValue.trim(),
                _WorkerWipScanPurpose.materialIntake, identified: wip);
            return;
          }
        }
        final received = await _receiveAdditionalMaterialFromQuickScan(
          normalized,
        );
        _showQuickScanFeedback(
          received
              ? ProductionQuickScanFeedback.accepted
              : ProductionQuickScanFeedback.rejected,
          highlight: received
              ? ProductionQuickScanHighlight.materials
              : ProductionQuickScanHighlight.none,
        );
        return;
      }
      if (scanTasks.merge) {
        final wip = await _checkWorkerWipScan(
            rawValue.trim(), _WorkerWipScanPurpose.merge);
        if (wip == null || !mounted) return;
        final control = _queueActionControl!;
        final orderId = widget.order.map.id.trim();
        final station = widget.apparatus?.id.trim() ?? '';
        final lineage = List<AdminRezkaInputLink>.of(control.rezkaInputLineage,
            growable: false);
        final current = lineage.where((link) => link.inUse).firstOrNull;
        final nextSequence = lineage.fold<int>(
              0,
              (value, link) =>
                  value > link.sequenceNo ? value : link.sequenceNo,
            ) +
            1;
        final labels = {
          'current': current == null
              ? context.l10n.productionText('worker.merge.current_roll')
              : _formatMergeInputBatchLabel(current, l10n: context.l10n),
          'next': context.l10n.productionText('worker.merge.roll',
              values: {'index': nextSequence}),
        };
        setState(() => _mergeConfirmationPending = true);
        final confirmed = await _confirmRollMerge(
          labels: labels,
          qrLabel: normalized,
        );
        if (!mounted) return;
        if (!confirmed) {
          setState(() {
            // Cancellation ends this scan task; camera callbacks must not
            // immediately reopen the confirmation for the same physical QR.
            _mergeScanMode = false;
            _ignoreClosedQuickScanCallbacks = true;
            _seenQuickScanValues.clear();
            _quickScanStatus = _defaultQuickScanStatus();
          });
          return;
        }
        final revalidated = await _checkWorkerWipScan(
            rawValue.trim(), _WorkerWipScanPurpose.merge);
        if (revalidated == null || !mounted) {
          if (mounted) setState(() => _mergeScanMode = false);
          return;
        }
        if (!_materialContextIsCurrent(orderId, station) ||
            !_mergeScanMode ||
            !_queueActionContractSynchronized ||
            _queueActionControl?.allows('merge') != true ||
            control.stageNodeId != _queueActionControl?.stageNodeId ||
            !_sameMergeInputLineage(
                lineage, _queueActionControl?.rezkaInputLineage ?? const [])) {
          setState(() => _mergeScanMode = false);
          await _showWipScanGuidance(
              context.l10n.productionText('worker.qr.merge_changed'));
          return;
        }
        final merged = await _runQueueAction(
          'merge',
          qrPayload: rawValue.trim(),
        );
        if (!mounted) {
          return;
        }
        setState(() {
          if (merged) {
            _mergeScanMode = false;
            _seenQuickScanValues.clear();
            _quickScanStatus = context.l10n.productionText(
              'worker.notice.merge_complete',
              values: labels,
            );
          } else if (_mergeScanMode && _queueActionControl != null) {
            _seenQuickScanValues.remove(scanKey);
            _quickScanStatus = context.l10n.productionText(
              'worker.scanner.merge_prompt',
            );
          }
        });
        if (merged) {
          _showSheetNotice(
            context.l10n
                .productionText('worker.notice.merge_complete', values: labels),
            tone: TopNoticeTone.success,
          );
        }
        _showQuickScanFeedback(
          merged
              ? ProductionQuickScanFeedback.accepted
              : ProductionQuickScanFeedback.rejected,
        );
        return;
      }
      final orderId = widget.order.map.id.trim();
      final station = widget.apparatus?.id.trim() ?? '';
      final assignments = _materialStartRequirements == null
          ? (_isTrainingOrder
              ? _materialAssignments
              : const <AdminRawMaterialAssignment>[])
          : (_detailUiState.showStartMaterials
              ? _materialAssignments
                  .where((material) => material.apparatus.trim() == station)
                  .toList(growable: false)
              : _startAssignments);
      final material = _materialAssignmentForScannedBarcode(
        assignments: assignments,
        barcode: normalized,
      );
      if (material != null) {
        await _showNotesForMaterialScan(material.barcode);
        if (!mounted ||
            scanReadScope != currentSessionReadScope() ||
            !_materialContextIsCurrent(orderId, station)) {
          return;
        }
        final key = _materialBarcodeKey(material.barcode);
        if (_materialStartRequirements != null &&
            !_materialStartRequirements!.normalizedStagedBarcodes
                .contains(key)) {
          setState(() => _materialDeliveryPending = true);
          bool received;
          try {
            received = await _receiveScannedMaterialForStart(material);
          } finally {
            if (mounted) setState(() => _materialDeliveryPending = false);
          }
          if (!mounted) return;
          if (!received) {
            setState(() => _quickScanStatus = _defaultQuickScanStatus());
            return;
          }
        }
        final alreadyScanned = _scannedMaterialBarcodes.contains(key);
        if (mounted) {
          setState(() {
            if (!alreadyScanned) {
              _scannedMaterialBarcodes.add(key);
            }
            _materialStartRequirements = _materialStartRequirements
                ?.withLocalScannedBarcodes(_scannedMaterialBarcodes);
            final complete = _materialStartRequirements?.scanSatisfied == true;
            _quickScanStatus = complete
                ? context.l10n.productionText(
                    'worker.notice.materials_confirmed',
                  )
                : context.l10n.productionText(
                    'worker.notice.material_confirmed_item',
                    values: {
                      'item': material.itemName.trim().isEmpty
                          ? material.itemCode
                          : material.itemName,
                    },
                  );
          });
        }
        _showQuickScanFeedback(
          ProductionQuickScanFeedback.accepted,
          highlight: ProductionQuickScanHighlight.materials,
        );
        return;
      }

      if (!mounted) return;
      Object? scanError;
      if (!_automaticQolipMode && _queueActionControl?.interaction?.qolipMode ==
          AdminQueueQolipMode.scanRequired) {
        final requiredQolip = _requiredQolips[normalized.toLowerCase()];
        if (requiredQolip != null) {
          final selectedSet = _selectedQolipSetId;
          if (!requiredQolip.isExtension && selectedSet != null && selectedSet != requiredQolip.setId) {
            _seenQuickScanValues.remove(scanKey);
            _showSheetNotice(context.l10n.productionText('worker.error.mixed_mold_sets'));
            _showQuickScanFeedback(
              ProductionQuickScanFeedback.rejected,
              highlight: ProductionQuickScanHighlight.qolips,
            );
            return;
          }
          final validatedCode = requiredQolip.qolipCode.trim();
          if (mounted) {
            final key = validatedCode.trim().toLowerCase();
            final alreadyScanned = _scannedQolipCodes.containsKey(key);
            setState(() {
              _scannedQolipCodes[key] = validatedCode.trim();
              _quickScanStatus = alreadyScanned
                  ? context.l10n.productionText(
                      'worker.mold.already_scanned',
                      values: {
                        'scanned': _scannedQolipCodes.length,
                        'required': _visibleRequiredQolips.length,
                      },
                    )
                  : context.l10n.productionText(
                      'worker.mold.added',
                      values: {
                        'scanned': _scannedQolipCodes.length,
                        'required': _visibleRequiredQolips.length,
                      },
                    );
            });
          }
          _showQuickScanFeedback(
            ProductionQuickScanFeedback.accepted,
            highlight: ProductionQuickScanHighlight.qolips,
          );
          return;
        }
        scanError = MobileApiException(
          code: 'qolip_code_mismatch',
          message: context.l10n.productionText('worker.error.machine_flow'),
        );
        // The same QR may be a progress QR on a later production stage.
      }

      final wip = await _checkWorkerWipScan(rawValue.trim(), _WorkerWipScanPurpose.start);
      if (wip == null && _wipScanHandled) return;
      if (wip != null) {
        if (!mounted || !_materialContextIsCurrent(orderId, station)) return;
        final opening = wip.opening;
        if (opening != null) {
          setState(() => _availableOpeningWipBatches = [opening,
            ..._availableOpeningWipBatches.where((batch) => batch.batchId != opening.batchId)]);
          final accepted = _acceptOpeningWipQr(orderId: orderId,
              apparatus: station, qrPayload: rawValue.trim());
          _showQuickScanFeedback(accepted ? ProductionQuickScanFeedback.accepted
              : ProductionQuickScanFeedback.rejected);
          return;
        }
        final batch = wip.progress!;
        // The server validated the exact QR against the current map. It may
        // have been produced after this sheet opened or outside its list page.
        setState(() {
          _availableInputProgressBatches = [
            batch,
            ..._availableInputProgressBatches
                .where((b) => b.batchId != batch.batchId),
          ];
        });
        if (_acceptProgressBatch(batch)) {
          _showQuickScanFeedback(ProductionQuickScanFeedback.accepted);
          return;
        }
        scanError ??= MobileApiException(
          code: 'progress_qr_not_found',
          message: context.l10n.productionText(
            'worker.error.previous_stage_qr',
          ),
        );
      }

      if (mounted) {
        setState(() {
          _quickScanStatus = scanError == null
              ? context.l10n.productionText('worker.error.machine_flow')
              : _readOnlyQueueActionErrorText(scanError, context.l10n,
                  orderTitle: widget.order.map.title);
        });
      }
      _showQuickScanFeedback(ProductionQuickScanFeedback.rejected);
    } catch (error) {
      if (!mounted || scanReadScope != currentSessionReadScope() ||
          _detailReadScope != scanReadScope) {
        return;
      }
      // A rejected roll can become available after a peer releases it, and a
      // map can be corrected while the sheet is open. Allow another scan.
      _seenQuickScanValues.remove(scanKey);
      if (mounted) {
        await _showWipScanGuidance(_workerWipScanErrorText(
            error, context.l10n, orderTitle: widget.order.map.title));
      }
      _showQuickScanFeedback(ProductionQuickScanFeedback.rejected);
    } finally {
      if (_wipScanHandled) _seenQuickScanValues.remove(scanKey);
      if (mounted) {
        setState(() {
          if (scanTasks.merge) _mergeConfirmationPending = false;
          _quickScanActiveCount =
              _quickScanActiveCount > 0 ? _quickScanActiveCount - 1 : 0;
        });
      }
    }
  }

  Future<bool> _confirmRollMerge({
    required Map<String, String> labels,
    required String qrLabel,
  }) async {
    final l10n = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            key: const ValueKey('production-merge-confirm-dialog'),
            scrollable: true,
            title: Text(l10n.productionText('worker.merge.confirm.title')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.productionText('worker.merge.confirm.message',
                    values: labels)),
                const SizedBox(height: 12),
                Text(l10n.productionText('worker.merge.confirm.order',
                    values: {'order': widget.order.map.orderNumber})),
                UrduAwareText('QR: $qrLabel'),
                const SizedBox(height: 12),
                Text(l10n.productionText('worker.merge.confirm.warning')),
              ],
            ),
            actions: [
              OutlinedButton(
                key: const ValueKey('production-merge-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.productionText('worker.action.no')),
              ),
              FilledButton(
                key: const ValueKey('production-merge-confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.productionText('worker.merge.confirm.yes')),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _toggleMergeScanMode() {
    if (_queueActionBusy ||
        _quickScanInFlight ||
        _mergeConfirmationPending ||
        !_queueActionContractSynchronized ||
        _queueActionControl?.allows('merge') != true) {
      return;
    }
    setState(() {
      _mergeScanMode = !_mergeScanMode;
      _ignoreClosedQuickScanCallbacks = !_mergeScanMode;
      _materialIntakeMode = false;
      _seenQuickScanValues.clear();
      _quickScanStatus = _mergeScanMode
          ? context.l10n.productionText('worker.scanner.merge_prompt')
          : _defaultQuickScanStatus();
    });
  }

  bool _acceptOpeningWipQr({
    required String orderId,
    required String apparatus,
    required String qrPayload,
  }) {
    final match = _matchingOpeningWipBatch(
      batches: _availableOpeningWipBatches,
      qrPayload: qrPayload,
    );
    if (!_materialContextIsCurrent(orderId, apparatus)) {
      return false;
    }
    if (match == null) {
      setState(() {
        _startInputOpeningWipBatch = null;
        _inputProgressLoading = false;
        _inputProgressError = '';
        _quickScanStatus = context.l10n.productionText(
          'worker.opening_wip.qr_mismatch',
        );
      });
      return false;
    }
    setState(() {
      _startInputOpeningWipBatch = match;
      _startInputProgressBatch = null;
      _inputProgressLoading = false;
      _inputProgressError = '';
      _quickScanStatus = context.l10n.productionText(
        'worker.opening_wip.confirmed',
      );
    });
    return true;
  }

  bool _acceptProgressBatch(
    AdminProgressBatch batch,
  ) {
    if (!mounted) {
      return false;
    }
    final match = _matchingInputProgressBatch(
      batches: _availableInputProgressBatches,
      batch: batch,
    );
    if (match == null || match.wipStatus.trim().toLowerCase() != 'waiting') {
      setState(() {
        _startInputProgressBatch = null;
        _inputProgressLoading = false;
        _inputProgressError = '';
        _quickScanStatus = context.l10n.productionText(
          'worker.error.previous_stage_qr',
        );
      });
      return false;
    }
    setState(() {
      _startInputProgressBatch = match;
      _startInputOpeningWipBatch = null;
      _inputProgressLoading = false;
      _inputProgressError = '';
      _quickScanStatus = context.l10n.productionText(
        'worker.progress.previous.confirmed',
      );
    });
    return true;
  }

  Future<bool> _confirmAndSwitchToScannedOrder({
    required _ScannedWorkerWip batch,
    required String station,
  }) async {
    final targetOrderId = batch.orderId.trim();
    if (targetOrderId.isEmpty) {
      return false;
    }
    final scope = currentSessionReadScope();
    final snapshot = await _loadWorkerQrSnapshot(
      apparatus: station,
      orderId: targetOrderId,
      isCurrent: () => mounted && scope == currentSessionReadScope(),
      currentSnapshot: widget.currentQueueSnapshot,
    );
    if (!mounted || scope != currentSessionReadScope() || snapshot == null) return false;
    AdminApparatusQueueOrderActionControl? targetControl;
    String? targetQueueState;
    targetControl = snapshot.queueActionControls[station]?[targetOrderId];
    targetQueueState = snapshot.queueStates[station]?[targetOrderId];
    final targetOrderControl = snapshot.orderControlFor(targetOrderId);
    final temporaryPause = widget.onTemporaryPause == null
        ? null
        : _eligibleWorkerTemporaryPause(
          workerMode: widget.workerMode,
          synchronized: _queueActionContractSynchronized && !_queueActionBusy,
          apparatus: widget.apparatus,
          order: widget.order,
          control: _queueActionControl,
          orderControl: _effectiveOrderControlState,
          queueState: _queueStates[widget.order.map.id.trim()],
        );
    final canPrepareSwitch =
        targetControl?.interaction?.mode ==
            AdminQueueInteractionMode.freshStartBlocked &&
            targetControl?.interaction?.blockingReasonCode == 'apparatus_busy' &&
            _queueActionContractSynchronized &&
            (_queueActionControl?.allows('complete') == true ||
                temporaryPause != null);
    if (targetControl?.isConsistentWith(
              targetOrderControl,
              queueState: targetQueueState,
            ) !=
            true ||
        (targetControl?.allows('start') != true && !canPrepareSwitch)) {
      _showSheetNotice(_workerQrExistingOrderText(
        l10n: context.l10n,
        control: targetControl,
        orderControlState: targetOrderControl,
        queueState: targetQueueState,
        apparatusLabel:
            canonicalApparatusDisplayLabel(station, widget.apparatusCatalog),
        orderLabel: widget.busyOrderTitleLookup?.call(targetOrderId)?.trim() ??
            targetOrderId,
        usesRollJoining: (widget.apparatus?.usesLaminationWorkflow ?? false) ||
            widget.apparatus?.operation == 'cut',
        busyOrderLabel: _busyOrderDisplayLabel(widget.order, context.l10n),
      ));
      return false;
    }
    final currentInteraction = _queueActionControl?.interaction;
    final operation = widget.apparatus?.operation.trim() ?? '';
    final usesTimelineAstatka =
        (widget.apparatus?.usesLaminationWorkflow ?? false) ||
            operation == 'cut';
    final apparatusLabel =
        canonicalApparatusDisplayLabel(station, widget.apparatusCatalog);
    final currentOrderCode = openedOrderDisplayCode(widget.order.map).trim();
    final currentOrderTitle = _busyOrderDisplayLabel(widget.order, context.l10n);
    final currentOrderLabel =
        currentOrderCode.isEmpty || currentOrderCode == currentOrderTitle
            ? currentOrderTitle
            : '$currentOrderCode • $currentOrderTitle';
    if (temporaryPause != null) {
      final choice = await showModalBottomSheet<_WorkerOrderSwitchChoice>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _WorkerTemporaryPauseSwitchSheet(
          canComplete: _queueActionControl?.allows('complete') == true,
          apparatusLabel: apparatusLabel,
          orderLabel: currentOrderLabel,
        ),
      );
      if (!mounted || scope != currentSessionReadScope() || choice == null) {
        return false;
      }
      if (choice == _WorkerOrderSwitchChoice.temporaryPause) {
        final completed = await widget.onTemporaryPause!(temporaryPause);
        return completed && mounted && scope == currentSessionReadScope();
      }
      // The explicit completion choice retains the existing measured output flow.
    }
    final confirmed = temporaryPause != null || (await showM3ConfirmDialog(
          context: context,
          title: context.l10n.productionText('worker.order.switch.title'),
          message: '${context.l10n.productionText(
            'worker.order.switch.current_order',
            values: {'apparatus': apparatusLabel, 'order': currentOrderLabel},
          )}\n\n${currentInteraction?.mode == AdminQueueInteractionMode.inProgress
                  ? context.l10n.productionText(
                      'worker.order.switch.complete_current',
                    )
                  : usesTimelineAstatka
                      ? context.l10n.productionText(
                          'worker.order.switch.report_current',
                        )
                      : context.l10n.productionText(
                          'worker.order.switch.stop_current',
                        )}',
          cancelLabel: context.l10n.productionText('worker.action.no'),
          confirmLabel: context.l10n.productionText(
            'worker.order.switch.confirm',
          ),
          confirmButtonKey: const ValueKey('production-switch-order-confirm'),
        ) ??
        false);
    if (!confirmed || !mounted || scope != currentSessionReadScope()) {
      return false;
    }
    if (_queueActionControl?.allows('complete') == true) {
      final outcome = await _runProgressAction(
        'complete',
        fullCompletionReportRequired: true,
      );
      if (outcome != _ProgressActionOutcome.completed || !mounted) {
        return false;
      }
    } else if (usesTimelineAstatka &&
        _queueActionControl?.stageWork?.astatkaRequired == true &&
        (currentInteraction?.mode == AdminQueueInteractionMode.paused ||
            currentInteraction?.mode == AdminQueueInteractionMode.completed)) {
      final outcome = await _runAstatkaReport();
      if (outcome != _ProgressActionOutcome.completed || !mounted) {
        return false;
      }
    }
    // The parent opens the target sheet and replays this QR after a fresh
    // contract load. Start remains explicit and retains all material/Qolip gates.
    return true;
  }

  Future<void> _runInitialPauseFlow() async {
    if (_effectiveOrderControlState == AdminOrderControlState.freezeRequested) {
      final request = await _loadAuthoritativeFreezeRequest();
      if (!mounted) return;
      final control = _queueActionControl;
      final isPrintPreflight = request != null &&
          control?.state.trim() == 'print_preflight' &&
          control?.printPreflight?.isInProgress == true;
      if (isPrintPreflight) {
        final completed = await _runQueueAction(
          'freeze',
          freezeRequestId: request.requestId,
        );
        if (mounted) Navigator.of(context).pop(completed);
        return;
      }
    }
    final outcome = await _runProgressAction(
      _effectiveOrderControlState == AdminOrderControlState.freezeRequested
          ? 'detach_roll'
          : 'pause',
    );
    if (!mounted) return;
    if (outcome == _ProgressActionOutcome.completed) {
      Navigator.of(context).pop(true);
    } else if (outcome == _ProgressActionOutcome.cancelled) {
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _runInitialAstatkaFlow() async {
    final scope = currentSessionReadScope();
    final outcome = await _runAstatkaReport();
    if (!mounted || scope != currentSessionReadScope()) return;
    if (outcome == _ProgressActionOutcome.completed ||
        outcome == _ProgressActionOutcome.cancelled) {
      dismissTopNotice();
      Navigator.of(context).pop(outcome == _ProgressActionOutcome.completed);
    }
  }

  Future<void> _runInitialBosmaFinishFlow() async {
    final outcome = await _runProgressAction('complete');
    if (mounted) {
      Navigator.of(context).pop(outcome == _ProgressActionOutcome.completed);
    }
  }

  Future<_ProgressActionOutcome> _runAstatkaReport() async {
    if (widget.apparatus?.operation.trim() == 'laminate') {
      final outcome = await _runIntegratedLaminationAstatka();
      if (outcome != null) return outcome;
    }
    final station = widget.apparatus?.id.trim() ?? '';
    final orderId = widget.order.map.id.trim();
    final scope = currentSessionReadScope();
    final actorRef = AppSession.instance.operationalProfile?.ref ?? '';
    bool current() =>
        scope == currentSessionReadScope() &&
        _materialContextIsCurrent(orderId, station);
    if (!mounted || !current() || _queueActionBusy) {
      return _ProgressActionOutcome.cancelled;
    }
    if (widget.beginPrintPreflight?.call() == false) {
      return _ProgressActionOutcome.failed;
    }
    _ownsPrintPreflight = true;
    setState(() => _actionInFlight = true);
    var writeAttempted = false;
    var completed = false;
    try {
      if (widget.apparatus?.operation.trim() == 'cut') {
        final outcome = await _runRezkaAstatkaReport(
          current: current,
          onWriteAttempt: () => writeAttempted = true,
        );
        if (outcome != _ProgressActionOutcome.completed) return outcome;
      } else {
        final input = await _showProgressQtyDialogForApparatus(
          context,
          action: 'astatka',
          apparatus: widget.apparatus,
          order: widget.order,
          astatkaReport: true,
        );
        if (!mounted || !current() || input == null) {
          return _ProgressActionOutcome.cancelled;
        }
        writeAttempted = true;
        if (widget.apparatus?.operation.trim() == 'print') {
          await MobileApi.instance.adminBosmaAstatkaReport(
            apparatus: station,
            orderId: orderId,
            totalWaste: input.totalWaste,
            returnedPaintItems: input.returnedPaintItems,
            returnedPaintImageId: input.returnedPaintImageId,
            description: input.description,
          );
          // Clear the draft belonging to the submitting actor even when a
          // different account signs in while the request is in flight.
          await ReturnedPaintDraftStore.instance.clear(
            '${returnedPaintWorkerDraftScope(actorRef: actorRef, orderId: orderId, apparatus: station)}:astatka',
          );
        } else {
          await MobileApi.instance.adminLaminatsiyaAstatkaReport(
            apparatus: station,
            orderId: orderId,
            laminationPrintLeftoverRolls: input.laminationPrintLeftoverRolls,
            laminationFilmLeftoverRolls: input.laminationFilmLeftoverRolls,
            totalWaste: input.totalWaste,
            description: input.description,
          );
        }
      }
      if (mounted && current()) {
        _showSheetNotice(
          context.l10n.productionText('worker.notice.astatka_recorded'),
          tone: TopNoticeTone.success,
        );
      }
      completed = true;
      return _ProgressActionOutcome.completed;
    } catch (error) {
      if (mounted && current()) {
        final key = widget.apparatus?.operation.trim() == 'cut'
            ? switch (error) {
                MobileApiException(code: 'queue_action_not_allowed') =>
                  'worker.rezka_astatka.changed',
                MobileApiException(code: 'progress_input_invalid') =>
                  'worker.rezka_astatka.conflict',
                MobileApiException(
                  code: 'rezka_astatka_invalid_response' ||
                      'rezka_astatka_report_failed',
                ) =>
                  'worker.rezka_astatka.unconfirmed',
                _ => '',
              }
            : '';
        _showSheetNotice(
          key.isEmpty
              ? _sheetActionErrorText(error)
              : context.l10n.productionText(key),
        );
      }
      return _ProgressActionOutcome.failed;
    } finally {
      if (_ownsPrintPreflight) widget.endPrintPreflight?.call();
      _ownsPrintPreflight = false;
      if (mounted) setState(() => _actionInFlight = false);
      // The opening flow returns success to its parent, which refreshes the
      // canonical queue. Avoid racing a closing sheet with another local read.
      if (writeAttempted &&
          current() &&
          !(completed && widget.startAstatkaOnOpen)) {
        unawaited(_refreshQueueActionControlAfterWrite());
      }
    }
  }

  Future<_ProgressActionOutcome> _runRezkaAstatkaReport({
    required bool Function() current,
    required VoidCallback onWriteAttempt,
  }) async {
    final station = widget.apparatus!.id.trim();
    final orderId = widget.order.map.id.trim();
    final profile = AppSession.instance.operationalProfile;
    final pendingKey =
        'rezka_astatka_pending:${MobileApi.baseUrl}:'
        '${profile?.role.name}:${profile?.ref}:$station:$orderId';
    final preferences = await SharedPreferences.getInstance();
    if (!mounted || !current()) return _ProgressActionOutcome.cancelled;
    final saved = preferences.getString(pendingKey);
    Map<String, dynamic>? request = saved == null
        ? null
        : (jsonDecode(saved) as Map).cast<String, dynamic>();
    final snapshot = await MobileApi.instance.adminRezkaAstatkaSnapshot(
      apparatus: station,
      orderId: orderId,
      requestId: request?['request_id']?.toString() ?? '',
    );
    if (!mounted || !current()) return _ProgressActionOutcome.cancelled;
    if (snapshot.requestResult != null) {
      await preferences.remove(pendingKey);
      onWriteAttempt();
      return _ProgressActionOutcome.completed;
    }
    if (request != null) {
      final retry = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            context.l10n.productionText('worker.rezka.astatka.title'),
          ),
          content: Text(
            context.l10n.productionText('worker.rezka_astatka.pending'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(context.l10n.productionText('worker.action.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                context.l10n.productionText('worker.layer_remainder.retry'),
              ),
            ),
          ],
        ),
      );
      if (!mounted || !current() || retry != true) {
        return _ProgressActionOutcome.cancelled;
      }
    } else {
      final control = await _loadCurrentQueueActionControl();
      if (!mounted || !current()) return _ProgressActionOutcome.cancelled;
      if (control == null ||
          snapshot.stageNodeId.isEmpty ||
          (control.stageNodeId.isNotEmpty &&
              snapshot.stageNodeId != control.stageNodeId)) {
        throw const MobileApiException(
          code: 'order_scan_bootstrap_stale',
          message: '',
        );
      }
      final input = await _showProgressQtyDialogForApparatus(
        context,
        action: 'astatka',
        apparatus: widget.apparatus,
        order: widget.order,
        astatkaReport: true,
        rezkaTotalWasteOnlyReport: control.rezkaTotalWasteOnly,
      );
      if (!mounted || !current() || input == null) {
        return _ProgressActionOutcome.cancelled;
      }
      request = {
        'apparatus': station,
        'order_id': orderId,
        'session_id': snapshot.sessionId,
        'stage_node_id': snapshot.stageNodeId,
        'request_id':
            'rezka-astatka-${DateTime.now().microsecondsSinceEpoch}-'
            '${Random.secure().nextInt(1 << 32).toRadixString(16)}',
        'total_waste_only': control.rezkaTotalWasteOnly,
        'total_waste': input.totalWaste,
        'rezka_bosma_waste': input.rezkaBosmaWaste,
        'rezka_lamination_waste': input.rezkaLaminationWaste,
        'rezka_edge_waste': input.rezkaEdgeWaste,
        'finished_goods_meter': input.meterQty,
        'finished_goods_kg': input.kgQty,
        'bobina_kg': input.bobinaKg,
        'description': input.description,
      };
      if (!await preferences.setString(pendingKey, jsonEncode(request))) {
        throw StateError('astatka_pending_not_saved');
      }
    }
    if (!mounted || !current()) return _ProgressActionOutcome.cancelled;
    try {
      onWriteAttempt();
      double? number(String key) => (request![key] as num?)?.toDouble();
      await MobileApi.instance.adminRezkaAstatkaReport(
        apparatus: request['apparatus'] as String,
        orderId: request['order_id'] as String,
        requestId: request['request_id'] as String,
        sessionId: request['session_id'] as String,
        stageNodeId: request['stage_node_id'] as String,
        totalWasteOnly: request['total_waste_only'] == true,
        totalWaste: number('total_waste'),
        rezkaBosmaWaste: number('rezka_bosma_waste'),
        rezkaLaminationWaste: number('rezka_lamination_waste'),
        rezkaEdgeWaste: number('rezka_edge_waste'),
        finishedGoodsMeter: number('finished_goods_meter'),
        finishedGoodsKg: number('finished_goods_kg'),
        bobinaKg: number('bobina_kg'),
        description: request['description'] as String,
      );
      await preferences.remove(pendingKey);
      return _ProgressActionOutcome.completed;
    } on MobileApiException catch (error) {
      // An uncertain response retains the immutable payload for reconciliation.
      // Authorization, missing resources and payload conflicts can happen
      // after an earlier commit. Only a stale-session rejection issued after
      // server receipt lookup proves that this exact request was not recorded.
      if (error.statusCode == 409 &&
          error.code == 'queue_action_not_allowed') {
        await preferences.remove(pendingKey);
      }
      rethrow;
    }
  }

  Future<void> _runInitialWorkerHandoffFlow() async {
    final outcome = await _runProgressAction(
      'pause',
      workerHandoff: true,
    );
    if (!mounted) return;
    if (outcome == _ProgressActionOutcome.completed ||
        outcome == _ProgressActionOutcome.cancelled) {
      Navigator.of(context).pop(outcome == _ProgressActionOutcome.completed);
    }
  }

  Future<void> _runInitialRollRemovalFlow() async {
    final outcome = await _runProgressAction(
      'detach_roll',
      removeRollFromApparatus: true,
    );
    if (!mounted) return;
    if (outcome == _ProgressActionOutcome.completed ||
        outcome == _ProgressActionOutcome.cancelled) {
      Navigator.of(context).pop(outcome == _ProgressActionOutcome.completed);
    }
  }

  Future<bool> _handleResumeAction(String? displayedPause) async {
    if (displayedPause != _queueActionControl?.pauseId) {
      _showSheetNotice(
          context.l10n.productionText('worker.error.resume_pause_changed'));
      return false;
    }
    final requiresInput =
        _queueActionControl?.interaction?.resumeInputRequired == true;
    final batch = _startInputProgressBatch;
    final opening = _startInputOpeningWipBatch;
    if (requiresInput && batch == null && opening == null) {
      _showSheetNotice(
          context.l10n.productionText('worker.lamination_astatka.resume_scan'));
      return false;
    }
    return _runQueueAction(
      'resume',
      qrPayload:
          requiresInput ? (batch?.qrPayload ?? opening?.qrPayload ?? '') : '',
      progressBatchId:
          requiresInput ? (batch?.batchId ?? opening?.batchId ?? '') : '',
    );
  }

  Future<void> _runInitialResumeFlow() async {
    try {
      final control = await _loadCurrentQueueActionControl();
      if (!mounted) return;
      setState(() => _queueActionControl = control);
      if (control?.interaction?.qolipMode == AdminQueueQolipMode.scanRequired) {
        await _loadQolipRequirements();
        return;
      }
      if (control?.interaction?.resumeInputRequired == true ||
          control?.interaction?.materialScanRequired == true) {
        await _loadInteractionContractAndSections();
        if (mounted) {
          _showSheetNotice(
              context.l10n
                  .productionText('worker.lamination_astatka.resume_scan'),
              tone: TopNoticeTone.success);
        }
        return;
      }
      final completed = await _handleResumeAction(widget.expectedPauseId);
      if (mounted) Navigator.of(context).pop(completed);
    } catch (error) {
      if (!mounted) return;
      _showSheetNotice(_sheetActionErrorText(error));
      _markDetailRecoveryNeeded(error: error);
    }
  }

  Future<void> _runInitialOrderSwitchFlow() async {
    final batch = widget.initialOrderSwitchBatch;
    final station = widget.apparatus?.id.trim() ?? '';
    if (batch == null || station.isEmpty) {
      return;
    }
    final switched = await _confirmAndSwitchToScannedOrder(
      batch: batch,
      station: station,
    );
    if (switched && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  AdminReactivationRecloseControl? get _finishRecloseControl =>
      _unstartedWorkerRecloseControl(
        order: widget.order,
        apparatusId: widget.apparatus?.id.trim() ?? '',
        canManageQueue: widget.workerMode && widget.canManageQueue &&
            _queueActionContractSynchronized,
        control: _queueActionControl,
        orderControlState: _effectiveOrderControlState,
        queueState: _queueStates[widget.order.map.id.trim()],
      );

  Future<void> _handleCompleteAction() async {
    final scope = currentSessionReadScope();
    final reclose = _finishRecloseControl != null;
    final outcome = await _runProgressAction('complete');
    if (reclose && mounted && scope == currentSessionReadScope() &&
        outcome == _ProgressActionOutcome.completed) {
      Navigator.of(context).pop(true);
    }
  }

  Future<_ProgressActionOutcome> _runProgressAction(
    String action, {
    bool? fullCompletionReportRequired,
    bool workerHandoff = false,
    bool removeRollFromApparatus = false,
  }) async {
    if (_queueActionBusy ||
        (widget.workerMode && !_queueActionContractSynchronized)) {
      return _ProgressActionOutcome.failed;
    }
    if (action == 'complete' &&
        const {'print', 'laminate'}.contains(widget.apparatus?.operation.trim()) &&
        !_queueActionContractSynchronized) {
      try {
        final latest = await _loadCurrentQueueActionControl();
        if (!mounted) return _ProgressActionOutcome.cancelled;
        setState(() => _queueActionControl = latest);
        if (latest?.isConsistentWith(_orderControlState,
                    queueState: _queueStates[widget.order.map.id.trim()]) !=
                true ||
            latest?.allows('complete') != true) {
          _showSheetNotice(_queueActionUnavailableText(
            l10n: context.l10n,
            control: latest,
            orderControlState: _effectiveOrderControlState,
            queueState: _queueStates[widget.order.map.id.trim()],
            busyApparatusLabel: _unavailableBusyLabels().apparatus,
            busyOrderLabel: _unavailableBusyLabels().order,
          ));
          return _ProgressActionOutcome.failed;
        }
      } catch (_) {
        if (mounted) {
          _showSheetNotice(context.l10n.productionText('worker.error.sync'));
        }
        return _ProgressActionOutcome.failed;
      }
    }
    if (_effectiveOrderControlState == AdminOrderControlState.frozen) {
      return _ProgressActionOutcome.failed;
    }
    final reclose = action == 'complete' && !workerHandoff &&
            !removeRollFromApparatus
        ? _finishRecloseControl
        : null;
    if (reclose != null) {
      final close = widget.onReclose;
      if (close == null) return _ProgressActionOutcome.failed;
      final scope = currentSessionReadScope();
      final succeeded = await close(reclose);
      if (!mounted || scope != currentSessionReadScope()) {
        return _ProgressActionOutcome.cancelled;
      }
      // A rejected or unconfirmed close must never open production forms.
      return succeeded
          ? _ProgressActionOutcome.completed
          : _ProgressActionOutcome.failed;
    }
    final freezeRequestSafeStop =
        _effectiveOrderControlState == AdminOrderControlState.freezeRequested;
    if (action == 'complete' &&
        widget.apparatus?.operation.trim() == 'laminate' &&
        (fullCompletionReportRequired ?? _completionNeedsFullReport(action)) &&
        !freezeRequestSafeStop &&
        !workerHandoff &&
        !removeRollFromApparatus &&
        !_isTrainingOrder &&
        !await TestModeController.instance.isEnabled()) {
      if (!mounted) return _ProgressActionOutcome.cancelled;
      final outcome = await _runIntegratedLaminationAstatka(
        completeStage: true,
        fullCompletionReportRequired:
            fullCompletionReportRequired ?? _completionNeedsFullReport(action),
      );
      if (outcome != null) return outcome;
    }
    final freezeRequest =
        freezeRequestSafeStop ? await _loadAuthoritativeFreezeRequest() : null;
    if (freezeRequestSafeStop && freezeRequest == null) {
      return _ProgressActionOutcome.failed;
    }
    final scope = returnedPaintWorkerDraftScope(
      actorRef: AppSession.instance.operationalProfile?.ref ?? '',
      orderId: widget.order.map.id,
      apparatus: widget.apparatus?.id ?? '',
    );
    if (_returnedPaintDraft == null || _returnedPaintDraftScope != scope) {
      _returnedPaintDraft = await ReturnedPaintDraftStore.instance.load(
        scope: scope,
      );
      _returnedPaintDraftScope = scope;
    }
    if (!mounted) return _ProgressActionOutcome.cancelled;
    if (widget.apparatus?.operation.trim() == 'cut' &&
        !_queueActionContractSynchronized) {
      try {
        final latest = await _loadCurrentQueueActionControl();
        if (!mounted) return _ProgressActionOutcome.cancelled;
        _queueActionControl = latest;
      } catch (_) {
        _showSheetNotice(context.l10n.productionText('worker.error.sync'));
        return _ProgressActionOutcome.failed;
      }
    }
    // Capture the cycle before opening the form. A live refresh during the
    // printer picker must not retarget previously entered measurements.
    final rollCycleId = const {'pause', 'detach_roll', 'roll_complete'}
                .contains(action) &&
            !workerHandoff &&
            !removeRollFromApparatus &&
            !freezeRequestSafeStop
        ? _queueActionControl?.rollCycleId ?? ''
        : '';
    final rezkaOutputKadrCounts =
        _queueActionControl?.rezkaOutputKadrCounts ?? const <int>[];
    final currentRezkaOutputReport = _queueActionControl?.rezkaOutputReport;
    final cachedRezkaOutputReport = _lastRezkaOutputReport;
    final requiresRezkaOutputs = widget.apparatus?.operation.trim() == 'cut' &&
        !workerHandoff &&
        !removeRollFromApparatus &&
        const {'pause', 'detach_roll', 'roll_complete', 'complete'}
            .contains(action.trim().toLowerCase());
    if (requiresRezkaOutputs && rezkaOutputKadrCounts.isEmpty) {
      _showSheetNotice(context.l10n.productionText('worker.error.sync'));
      return _ProgressActionOutcome.failed;
    }
    Future<_ProgressActionOutcome> submit(_ProgressQtyInput input) async {
      if (input.closingOutputBatchId.isNotEmpty) {
        final completed = await _runQueueAction('complete', progressInput: input);
        if (completed) {
          await ReturnedPaintDraftStore.instance.clear(scope);
          _returnedPaintDraft = null;
          _returnedPaintDraftScope = '';
        }
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      final isTrainingOrder = widget.order.map.id.trim().startsWith('training-');
      if (input.isIssue && freezeRequestSafeStop && !isTrainingOrder) {
        final completed = await _runQueueAction(
          action,
          progressInput: input,
          freezeRequestId: freezeRequest!.requestId,
        );
        if (completed && mounted) {
          _showSheetNotice(
            context.l10n.productionText(
              'worker.freeze.safe_stop.issue_success',
            ),
            tone: TopNoticeTone.success,
          );
        }
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      if (input.isIssue && !isTrainingOrder) {
        final completed = await _runQueueAction(
          'freeze',
          freezeWithIssue: true,
          issueNote: input.description,
        );
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      if ((workerHandoff || removeRollFromApparatus) && !isTrainingOrder) {
        final completed = await _runQueueAction(
          action,
          progressInput: input,
          uom: 'm',
          workerHandoff: workerHandoff,
          removeRollFromApparatus: removeRollFromApparatus,
          freezeRequestId: freezeRequest?.requestId ?? '',
        );
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      final hasHealthyRezkaFrame = input.rezkaFrames.isEmpty ||
          input.rezkaFrames.any((frame) => !frame.isIssue);
      final allHealthyRollsRecorded = input.rezkaRecordedFrameCount > 0 &&
          input.rezkaRecordedFrameCount ==
              input.rezkaFrames.where((frame) => !frame.isIssue).length;
      if (allHealthyRollsRecorded && !isTrainingOrder) {
        final completed = await _runQueueAction(action,
            progressInput: input,
            rollCycleId: rollCycleId,
            uom: 'm',
            freezeRequestId: freezeRequest?.requestId ?? '');
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      if ((action == 'roll_complete' ||
              action == 'complete' ||
              action == 'pause' ||
              action == 'detach_roll') &&
          !hasHealthyRezkaFrame &&
          !isTrainingOrder) {
        final completed = await _runQueueAction(
          action,
          progressInput: input,
          rollCycleId: rollCycleId,
          uom: 'm',
        );
        return completed
            ? _ProgressActionOutcome.completed
            : _ProgressActionOutcome.failed;
      }
      final printerOption = await pickProgressPrinter(
        context,
        driverUrlPicker: widget.progressDriverUrlPicker,
      );
      if (!mounted || printerOption == null) {
        return _ProgressActionOutcome.cancelled;
      }
      final completed = await _runQueueAction(
        action,
        progressInput: input,
        rollCycleId: rollCycleId,
        uom: 'm',
        driverUrl: printerOption.driverUrl,
        printTransport: printerOption.transport,
        printer: printerOption.printer,
        printMode: printerOption.printMode,
        surfaceRezkaBobinaConflict: requiresRezkaOutputs,
        offlinePrinter: printerOption.offlinePrinter,
        bluetoothPrinter: printerOption.bluetoothPrinter,
        workerHandoff: workerHandoff,
        removeRollFromApparatus: removeRollFromApparatus,
        freezeRequestId: freezeRequest?.requestId ?? '',
      );
      if (mounted &&
          completed &&
          freezeRequestSafeStop &&
          !_lastQueueActionPrintFailed) {
        _showSheetNotice(
          context.l10n.productionText(
            'worker.freeze.safe_stop.healthy_success',
          ),
          tone: TopNoticeTone.success,
        );
      }
      if (completed && action == 'complete') {
        await ReturnedPaintDraftStore.instance.clear(scope);
        _returnedPaintDraft = null;
        _returnedPaintDraftScope = '';
      }
      return completed
          ? _ProgressActionOutcome.completed
          : _ProgressActionOutcome.failed;
    }

    _ProgressActionOutcome? rezkaOutcome;
    final input = await _showProgressQtyDialogForApparatus(
      context,
      action: action,
      apparatus: widget.apparatus,
      order: widget.order,
      returnedPaintDraft: _returnedPaintDraft,
      fullCompletionReportRequired:
          fullCompletionReportRequired ?? _completionNeedsFullReport(action),
      closingOutputBatchId: action == 'complete'
          ? _queueActionControl?.closingOutputBatchId ?? ''
          : '',
      rezkaTotalWasteOnlyReport:
          _queueActionControl?.completeRequiresRezkaTotalWasteOnly ?? false,
      workerHandoff: workerHandoff,
      removeRollFromApparatus: removeRollFromApparatus,
      freezeRequestSafeStop: freezeRequestSafeStop,
      stageNodeId: _queueActionControl?.stageNodeId ?? '',
      rezkaOutputKadrCounts: rezkaOutputKadrCounts,
      // Saved slots are immutable within a cycle. Keep commits made by this
      // dialog when the parent's control snapshot has not caught up yet.
      rezkaOutputReport: cachedRezkaOutputReport != null &&
              currentRezkaOutputReport != null &&
              cachedRezkaOutputReport.cycleId ==
                  currentRezkaOutputReport.cycleId &&
              cachedRezkaOutputReport.frames.length >
                  currentRezkaOutputReport.frames.length
          ? cachedRezkaOutputReport
          : currentRezkaOutputReport,
      onRezkaOutputReportChanged: (report) => _lastRezkaOutputReport = report,
      progressDriverUrlPicker: widget.progressDriverUrlPicker,
      submitRezkaProgress: requiresRezkaOutputs && !_isTrainingOrder
          ? (input) async {
              rezkaOutcome = await submit(input);
            }
          : null,
      reloadRezkaOutputReport: () async {
        if (!_rezkaOutputReportUnsupported &&
            !_isTrainingOrder &&
            !await TestModeController.instance.isEnabled()) {
          final generation = _actionControlGeneration;
          final latest = await MobileApi.instance
              .adminRezkaOutputReport(
                apparatus: widget.apparatus!.id,
                orderId: widget.order.map.id,
              )
              .timeout(_queueActionControlRefreshTimeout);
          if (!mounted ||
              generation != _actionControlGeneration ||
              _detailReadScope != currentSessionReadScope()) {
            return null;
          }
          if (latest != null) {
            final live = widget.currentQueueSnapshot?.call();
            if (!listEquals(latest.kadrCounts, rezkaOutputKadrCounts) ||
                (live != null &&
                    live.epoch.isNotEmpty &&
                    live.epoch != latest.epoch) ||
                (_pendingDetailRevision != null &&
                    latest.epoch == _pendingDetailEpoch &&
                    latest.revision < _pendingDetailRevision!)) {
              throw const MobileApiException(
                code: 'rezka_output_cycle_conflict', message: '',
              );
            }
            return latest.report;
          }
          _rezkaOutputReportUnsupported = true;
        }
        final latest = await _loadCurrentQueueActionControl();
        if (mounted) _queueActionControl = latest;
        return latest?.rezkaOutputReport;
      },
    );
    if (!mounted || input == null) return _ProgressActionOutcome.cancelled;
    return rezkaOutcome ?? await submit(input);
  }

  Future<void> _toggleMaterialIntakeMode() async {
    if (!mounted) return;
    if (_materialIntakeMode) {
      setState(() {
        _closeMaterialIntakeScanner();
        _quickScanStatus = context.l10n.productionText(
          'worker.scanner.prompt',
        );
      });
      return;
    }
    if (!_detailUiState.materialIntakeAllowed) return;
    setState(() => _intakeCandidatesExpanded = true);
    if (!await _loadMaterialAssignments(showLoading: false) || !mounted) {
      return;
    }
    if (!_detailUiState.materialIntakeAllowed) return;
    if (_intakeCandidateAssignments.isEmpty) {
      setState(() {
        _quickScanStatus = context.l10n.productionText(
          'worker.error.no_pending_material',
        );
      });
      _showSheetNotice(
        context.l10n.productionText('worker.error.no_pending_material'),
      );
      return;
    }
    setState(() {
      _materialIntakeMode = true;
      _ignoreClosedQuickScanCallbacks = false;
      _mergeScanMode = false;
      _intakeCandidatesExpanded = true;
      _quickScanStatus = context.l10n.productionText(
        'worker.scanner.additional_material_prompt',
      );
    });
  }

  void _closeMaterialIntakeScanner() {
    if (!_materialIntakeMode) return;
    _materialIntakeMode = false;
    _ignoreClosedQuickScanCallbacks = true;
  }

  Future<bool> _receiveAdditionalMaterialFromQuickScan(String barcode) async {
    final orderId = widget.order.map.id.trim();
    final apparatus = widget.apparatus?.id.trim() ?? '';
    if (orderId.isEmpty || apparatus.isEmpty) {
      _showSheetNotice(
        context.l10n.productionText('worker.error.order_machine_missing'),
      );
      return false;
    }
    if (mounted) {
      setState(() {
        _materialIntakeActiveCount += 1;
        _quickScanStatus = context.l10n.productionText(
          'worker.scanner.receiving_material',
        );
      });
    }
    try {
      if (!mounted || !_materialContextIsCurrent(orderId, apparatus)) {
        return false;
      }
      if (!_queueActionContractSynchronized ||
          !_detailUiState.materialIntakeAllowed) {
        throw const MobileApiException(
          code: 'raw_material_order_not_active',
          message: '',
        );
      }
      final material = _materialAssignmentForScannedBarcode(
        assignments: _intakeCandidateAssignments,
        barcode: barcode,
      );
      if (material == null) {
        throw MobileApiException(
          code: 'raw_material_assignment_not_found',
          message: context.l10n.productionText('worker.qr.material.unassigned'),
        );
      }
      if (material.executionStatus == 'awaiting_delivery' &&
          !await _receiveScannedMaterialAtApparatus(material)) {
        return false;
      }
      if (!mounted || !_materialContextIsCurrent(orderId, apparatus)) {
        return false;
      }
      final assignment =
          await MobileApi.instance.adminReceiveRawMaterialForActiveOrder(
        orderId: orderId,
        apparatus: apparatus,
        barcode: barcode,
      );
      if (!mounted) return false;
      await _loadMaterialAssignments();
      if (!mounted) return false;
      final qty = assignment.receivedQty;
      final uom = assignment.stockUom.trim();
      final quantityLabel =
          qty > 0 && uom.isNotEmpty ? ' (${formatRawQuantity(qty)} $uom)' : '';
      final hasRemainingCandidates = _intakeCandidateAssignments.isNotEmpty;
      setState(() {
        _intakeCandidatesExpanded = true;
        // Finishing an in-flight receipt must never reopen a closed scanner.
        if (!hasRemainingCandidates) _closeMaterialIntakeScanner();
        _quickScanStatus = hasRemainingCandidates
            ? context.l10n.productionText(
                'worker.notice.material_received',
                values: {'qty': quantityLabel},
              )
            : context.l10n.productionText(
                'worker.notice.all_materials_received',
              );
      });
      _showSheetNotice(
        context.l10n.productionText(
          'worker.notice.material_received_short',
          values: {'qty': quantityLabel},
        ),
        tone: TopNoticeTone.success,
      );
      return true;
    } catch (error) {
      if (mounted) {
        setState(() {
          _quickScanStatus = _readOnlyQueueActionErrorText(
            error,
            context.l10n,
          );
        });
        _showSheetNotice(_sheetActionErrorText(error));
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _materialIntakeActiveCount = _materialIntakeActiveCount > 0
              ? _materialIntakeActiveCount - 1
              : 0;
        });
      }
    }
  }

  Future<void> _loadInputProgressBatches({
    bool Function()? readIsCurrent,
    List<AdminProgressBatch>? preparedBatches,
  }) async {
    // Read-only admin sheets load graph/history WIP on expansion instead of
    // preparing a hidden worker start/resume candidate picker at startup.
    if (!widget.workerMode && !widget.canManageQueue) return;
    final station = widget.apparatus?.id.trim() ?? '';
    if (station.isEmpty) {
      return;
    }
    final interaction = _queueActionControl?.interaction;
    final openingWipRequired =
        interaction?.openingWipMode == AdminQueuePreviousWipMode.scanRequired;
    final previousWipRequired =
        interaction?.previousWipMode == AdminQueuePreviousWipMode.scanRequired;
    final previousStage = _queueActionControl?.previousStage.trim() ?? '';
    if (!_queueActionContractSynchronized ||
        (!openingWipRequired &&
            (!previousWipRequired || previousStage.isEmpty))) {
      return;
    }
    setState(() {
      _inputProgressLoading = true;
      _inputProgressError = '';
    });
    final orderId = widget.order.map.id.trim();
    try {
      final inputs = await Future.wait<Object>([
        openingWipRequired
            ? MobileApi.instance
                .adminOpeningWipCandidates(apparatus: station, orderId: orderId)
            : Future.value(const <AdminOpeningWipBatch>[]),
        previousWipRequired
            ? _fetchInputProgressBatches(
                previousStage, preparedBatches: preparedBatches)
            : Future.value(const <AdminProgressBatch>[]),
      ]);
      if (!mounted ||
          readIsCurrent?.call() == false ||
          !_materialContextIsCurrent(orderId, station)) {
        return;
      }
      final openingBatches = inputs[0] as List<AdminOpeningWipBatch>;
      final productionBatches = inputs[1] as List<AdminProgressBatch>;
      setState(() {
        _availableOpeningWipBatches = openingBatches;
        _availableInputProgressBatches = productionBatches;
        _inputProgressLoading = false;
        _inputProgressError = '';
        final currentOpening = _startInputOpeningWipBatch;
        _startInputOpeningWipBatch = currentOpening == null
            ? null
            : _matchingOpeningWipBatch(
                batches: openingBatches,
                batchId: currentOpening.batchId,
                qrPayload: currentOpening.qrPayload,
              );
        final currentProduction = _startInputProgressBatch;
        _startInputProgressBatch = currentProduction == null
            ? null
            : _matchingInputProgressBatch(
                batches: productionBatches, batch: currentProduction);
        _quickScanStatus = _defaultQuickScanStatus();
      });
    } catch (error) {
      if (!mounted || readIsCurrent?.call() == false) {
        return;
      }
      setState(() {
        _availableInputProgressBatches = const [];
        _availableOpeningWipBatches = const [];
        _startInputProgressBatch = null;
        _inputProgressLoading = false;
        _inputProgressError = error is TimeoutException ||
                error is http.ClientException
            ? context.l10n.productionText('worker.error.network_timeout')
            : error is MobileApiException && error.code.startsWith('wip_route_')
                ? context.l10n.productionErrorMessage(
                    error.code,
                    fallback: error.message,
                  )
                : context.l10n.productionText(
                    error is MobileApiException &&
                            (error.statusCode == 403 ||
                                error.code == 'forbidden')
                        ? 'worker.wip.access_denied'
                        : 'worker.wip.load_failed',
                  );
      });
    }
  }

  Future<List<AdminProgressBatch>> _fetchInputProgressBatches(
    String previousStage, {
    List<AdminProgressBatch>? preparedBatches,
  }) async {
    final station = widget.apparatus?.id.trim() ?? '';
    final orderId = widget.order.map.id.trim();
    final training = orderId.startsWith('training-');
    final batches = (training ? null : preparedBatches) ??
        await MobileApi.instance.adminWipBatches(
      status: 'waiting',
      apparatus: training ? previousStage : '',
      nextApparatus: training ? station : '',
      orderId: orderId,
      limit: 500,
    );
    if (training) return batches;
    // Source/destination machine filters can omit an alternative candidate.
    // Read this order's waiting rolls and keep the concrete consumer stage.
    // Scan acceptance still requires the server's scoped QR validation.
    final eligible = batches
        .where(
          (batch) =>
              batch.orderId.trim() == orderId &&
              batch.wipStatus.trim().toLowerCase() == 'waiting' &&
              productionMapWipConsumerIds(
                map: widget.order.map,
                nextApparatus: batch.nextApparatus,
                nextStageNodeId:
                    batch.payloadJson['next_stage_node_id']?.toString() ?? '',
                consumerStageNodeId: _queueActionControl?.stageNodeId ?? '',
              ).contains(station),
        )
        .toList();
    final accepted = _startInputProgressBatch;
    if (accepted != null &&
        !eligible.any((batch) => batch.batchId == accepted.batchId)) {
      // List rows retain immutable historical route IDs. A map edit can make
      // the display filter omit a scanned roll, and pagination can omit its
      // row entirely. Revalidate that QR independently of list membership
      // against the current backend route and ownership rules.
      final validated = await MobileApi.instance.adminProgressQrLookup(
        accepted.qrPayload,
        apparatus: station,
        orderId: orderId,
        requireActiveOrder: true,
      );
      if (validated.wipStatus.trim().toLowerCase() == 'waiting') {
        eligible.add(validated);
      }
    }
    return eligible;
  }

  void _showMapApparatusWipHistory(ProductionMapNode node) {
    final apparatusId = _orderMapNodeStationId(node);
    if (node.kind != 'apparatus' || apparatusId.isEmpty) return;

    final apparatus = _canonicalApparatusForId(
      widget.apparatusCatalog,
      apparatusId,
    );
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => _WorkerWipHistorySheet(
          order: widget.order,
          apparatus: apparatus,
          apparatusCatalog: widget.apparatusCatalog,
          allowWipQrReprint: widget.allowWipQrReprint,
          workerMode: widget.workerMode,
          progressDriverUrlPicker: widget.progressDriverUrlPicker,
          sourceApparatusId: apparatusId,
          sourceNode: node,
          apparatusTitle: node.title,
        ),
      ),
    );
  }

  void _showSheetNotice(
    String message, {
    TopNoticeTone tone = TopNoticeTone.error,
  }) {
    showTopNotice(
      context,
      message,
      anchorKey: _noticeAnchorKey,
      tone: tone,
    );
  }

  /// Uskunada hozir band bo'lgan BOSHQA buyurtma: avval boshqa
  /// ishlayotgan buyurtma qidiriladi. Topilmasa null — shunda
  /// umumiy matn ishlatiladi (joriy buyurtmani o'zi nomlanmaydi).
  ({String apparatusLabel, String orderTitle})? _busyOrderLabels() {
    final station = _detailUiState.station.trim();
    if (station.isEmpty) {
      return null;
    }
    final lookup = widget.busyOrderTitleLookup;
    if (lookup == null) {
      return null;
    }
    final currentId = _detailUiState.orderId.trim();
    String? busyId = _queueStates.entries.where((entry) =>
        entry.key.trim().isNotEmpty && entry.key.trim() != currentId &&
        apparatusQueueOrderStateFromRaw(entry.value) ==
            ApparatusQueueOrderState.inProgress).firstOrNull?.key.trim();
    final controls = widget.queueActionControlsByApparatus[station] ?? const {};
    for (final entry in controls.entries) {
      if (busyId != null) break;
      if (entry.key.trim().isEmpty || entry.key.trim() == currentId) {
        continue;
      }
      final mode = entry.value.interaction?.mode;
      if (mode == AdminQueueInteractionMode.inProgress ||
          mode == AdminQueueInteractionMode.freezeRequested) {
        busyId = entry.key.trim();
        break;
      }
    }
    busyId ??= () {
      final states =
          widget.queueStatesByApparatus[station] ?? const <String, String>{};
      for (final entry in states.entries) {
        if (entry.key.trim().isEmpty || entry.key.trim() == currentId) {
          continue;
        }
        if (apparatusQueueOrderStateFromRaw(entry.value) ==
            ApparatusQueueOrderState.inProgress) {
          return entry.key.trim();
        }
      }
      return null;
    }();
    if (busyId == null || busyId.isEmpty) {
      return null;
    }
    final title = lookup(busyId)?.trim() ?? '';
    final apparatusLabel =
        canonicalApparatusDisplayLabel(station, widget.apparatusCatalog).trim();
    if (title.isEmpty || apparatusLabel.isEmpty) {
      return null;
    }
    return (apparatusLabel: apparatusLabel, orderTitle: title);
  }

  /// "Uskuna X — “Y” buyurtmasi bilan band..." batafsil matni.
  /// Ma'lumot topilmasa null qaytadi.
  String? _apparatusBusyDetailText() {
    final labels = _busyOrderLabels();
    if (labels == null) {
      return null;
    }
    return context.l10n.productionText(
      'worker.waiting.apparatus_busy_detail',
      values: {
        'apparatus': labels.apparatusLabel,
        'order': labels.orderTitle,
      },
    );
  }

  /// apparatus_busy xatoligi uchun batafsil matn, qolganida eski matn.
  String _sheetActionErrorText(Object error) {
    if (error is MobileApiException &&
        error.code.trim().toLowerCase() == 'apparatus_busy') {
      final detail = _apparatusBusyDetailText();
      if (detail != null) {
        return detail;
      }
    }
    return _readOnlyQueueActionErrorText(error, context.l10n,
        orderTitle: widget.order.map.title);
  }

  /// _queueActionUnavailableText chaqiriqlari uchun bandlik yorliqlari.
  ({String apparatus, String order}) _unavailableBusyLabels() {
    final labels = _busyOrderLabels();
    if (labels == null) {
      return (apparatus: '', order: '');
    }
    return (apparatus: labels.apparatusLabel, order: labels.orderTitle);
  }
}

bool _sameMergeInputLineage(
  List<AdminRezkaInputLink> before,
  List<AdminRezkaInputLink> after,
) {
  if (before.length != after.length) return false;
  final byId = {for (final link in after) link.inputBatchId: link};
  return before.every((link) =>
      byId[link.inputBatchId]?.sequenceNo == link.sequenceNo &&
      byId[link.inputBatchId]?.status == link.status);
}

bool _rezkaMergeControlAdvanced(
  AdminApparatusQueueOrderActionControl? before,
  AdminApparatusQueueOrderActionControl? after,
) {
  if (before == null || after == null || !after.contractValid) return false;
  if (after.rezkaInputLineage.length <= before.rezkaInputLineage.length) {
    return false;
  }

  String activeInput(AdminApparatusQueueOrderActionControl control) {
    for (final link in control.rezkaInputLineage) {
      if (link.inUse) return link.inputBatchId;
    }
    return '';
  }

  final beforeActive = activeInput(before);
  final afterActive = activeInput(after);
  if (beforeActive.isEmpty ||
      afterActive.isEmpty ||
      beforeActive == afterActive) {
    return false;
  }
  final afterLinks = {
    for (final link in after.rezkaInputLineage) link.inputBatchId: link,
  };
  return before.rezkaInputLineage
          .every((link) => afterLinks.containsKey(link.inputBatchId)) &&
      afterLinks[beforeActive]?.status == 'processed' &&
      afterLinks[afterActive]?.inUse == true;
}

class _MaterialAssignmentsSnapshot {
  const _MaterialAssignmentsSnapshot({
    required this.assignments,
    required this.startAssignments,
    required this.intakeCandidateAssignments,
    required this.requirements,
  });
  final List<AdminRawMaterialAssignment> assignments;
  final List<AdminRawMaterialAssignment> startAssignments;
  final List<AdminRawMaterialAssignment> intakeCandidateAssignments;
  final AdminRawMaterialStartRequirements? requirements;
}

class _ReadOnlyOrderDetailSheet extends StatefulWidget {
  _ReadOnlyOrderDetailSheet({
    this.scopedWorkerDetail = false,
    required this.order,
    this.detailPending = false,
    this.detailError,
    this.onRetryDetail,
    this.apparatusCatalog = const [],
    this.baseMetraj,
    this.orderKg,
    this.preparationMetric,
    this.preparationMaterialLayers = const [],
    this.customerName,
    AdminApparatus? apparatus,
    this.canManageQueue = false,
    this.stageFreezeSupported = false,
    this.workerMode = false,
    this.initialControlConfirmed = false,
    this.currentQueueSnapshot,
    this.currentQueueEpoch,
    this.workerPresentationAllowed,
    this.queueSnapshotListenable,
    this.queueActionsInFlight,
    this.beginPrintPreflight,
    this.endPrintPreflight,
    this.initialQueueStates = const {},
    this.queueStatesByApparatus = const {},
    this.queueActionControlsByApparatus = const {},
    this.stageStatesByOrderId = const {},
    this.queueActionControl,
    this.queuePolicy = ApparatusQueuePolicy.strictSequence,
    this.sequenceOrderIds = const [],
    this.visibleOrderIds = const [],
    this.onQueueAction,
    this.onTemporaryPause,
    this.onReclose,
    this.progressDriverUrlPicker,
    this.allowWipQrReprint = true,
    this.initialOrderControls = const {},
    this.initialOrderSwitchBatch,
    this.initialScanQrPayload = '',
    this.initialFabPreparedScan,
    this.initialPauseRequestId = '',
    this.startPauseOnOpen = false,
    this.startWorkerHandoffOnOpen = false,
    this.startAstatkaOnOpen = false,
    this.expectedReportSessionId = '',
    this.startBosmaFinishOnOpen = false,
    this.startRollRemovalOnOpen = false,
    this.startResumeOnOpen = false,
    this.expectedPauseId,
    this.busyOrderTitleLookup,
  }) : apparatus = productionMapWorkflowApparatus(order.map, apparatus);
  final ProductionMapSaved order;

  /// A list summary may render the real UI but cannot start detail effects or
  /// authorize any action until its scoped full map has been validated.
  final bool detailPending;
  final String? detailError;
  final VoidCallback? onRetryDetail;
  final List<AdminApparatus> apparatusCatalog;
  final double? baseMetraj;
  final double? orderKg;
  final _PreparationMetric? preparationMetric;
  final List<PreparationOrderMaterialLayer> preparationMaterialLayers;
  final String? customerName;
  final AdminApparatus? apparatus;
  final bool canManageQueue;
  final bool stageFreezeSupported;
  final bool workerMode;
  final bool scopedWorkerDetail;
  final bool initialControlConfirmed;
  final AdminApparatusQueueSnapshot? Function()? currentQueueSnapshot;
  /// The list epoch stays available while scoped action authority is withdrawn.
  final String Function()? currentQueueEpoch;
  /// Known list freezes withdraw retained presentation before detail arrives.
  final bool Function()? workerPresentationAllowed;
  final ValueListenable<AdminApparatusQueueSnapshot?>? queueSnapshotListenable;
  final ValueListenable<Set<String>>? queueActionsInFlight;
  final bool Function()? beginPrintPreflight;
  final VoidCallback? endPrintPreflight;
  final Map<String, String> initialQueueStates;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final AdminApparatusQueueOrderActionControl? queueActionControl;
  final ApparatusQueuePolicy queuePolicy;
  final List<String> sequenceOrderIds;
  final List<String> visibleOrderIds;
  final _ReadOnlyQueueActionCallback? onQueueAction;
  final Future<bool> Function(AdminTemporaryPauseControl control)?
      onTemporaryPause;
  final Future<bool> Function(AdminReactivationRecloseControl control)?
      onReclose;
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;
  final bool allowWipQrReprint;
  final Map<String, AdminOrderControlState> initialOrderControls;
  final _ScannedWorkerWip? initialOrderSwitchBatch;
  final String initialScanQrPayload;
  final _WorkerFabPreparedScan? initialFabPreparedScan;
  final String initialPauseRequestId;
  final bool startPauseOnOpen;
  final bool startWorkerHandoffOnOpen;
  final bool startAstatkaOnOpen;
  final String expectedReportSessionId;
  final bool startBosmaFinishOnOpen;
  final bool startRollRemovalOnOpen;
  final bool startResumeOnOpen;
  final String? expectedPauseId;
  // Uskuna band bo'lganda qaysi buyurtma ishlayotganini ko'rsatish uchun:
  // orderId -> ko'rinadigan buyurtma nomi (topilmasa null).
  final String? Function(String orderId)? busyOrderTitleLookup;

  @override
  State<_ReadOnlyOrderDetailSheet> createState() =>
      _ReadOnlyOrderDetailSheetState();
}
