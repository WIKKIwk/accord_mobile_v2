part of 'worker_daily_work_screen.dart';

typedef _DailyReport = ({
  List<AdminProgressBatch> batches,
  PreparationDailyWork? preparation,
});

class _WorkerDailyWorkScreenState extends State<WorkerDailyWorkScreen>
    with WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  final _preparation =
      AppSession.instance.profile?.role == UserRole.tayyorlovIshchisi;
  bool get _current => mounted && _scope == currentSessionReadScope();
  late DateTime _selectedDate;
  late Future<_DailyReport> _future;
  final Map<String, AdminProgressBatch> _correctedBatches = {};
  final Set<String> _correctingBatchIds = {};
  List<AdminApparatus> _apparatus = const [];
  bool get _showsRezkaTeam =>
      AppSession.instance.profile?.role == UserRole.rezkaMaster;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedDate = DateUtils.dateOnly(widget.initialDate ?? productionToday());
    _future = _loadHistory();
    if (!_preparation) unawaited(_loadApparatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _current &&
        ModalRoute.isCurrentOf(context) == true) {
      unawaited(_retry());
    }
  }

  Future<void> _loadApparatus() async {
    try {
      final loader = widget.apparatusLoader;
      final apparatus = loader == null
          ? await MobileApi.instance.adminApparatus(limit: 300)
          : await loader();
      if (_current) setState(() => _apparatus = apparatus);
    } catch (_) {
      // Daily history remains usable; unresolved IDs are never used as names.
    }
  }

  AdminApparatus? _canonicalApparatus(String apparatusId) {
    final normalized = apparatusId.trim();
    if (normalized.isEmpty) return null;
    for (final apparatus in _apparatus) {
      if (apparatus.id.trim() == normalized) return apparatus;
      if (apparatus.physicalAssetId.trim().isNotEmpty &&
          apparatus.physicalAssetId.trim() == normalized) {
        return apparatus;
      }
      if (apparatus.workUnitId.trim().isNotEmpty &&
          apparatus.workUnitId.trim() == normalized) {
        return apparatus;
      }
    }
    // Legacy IDs like `apparatus:default:asset:010` vs
    // `apparatus:default:asset-010` — match by trailing token.
    final suffix = _dailyWorkIdSuffix(normalized);
    if (suffix.isNotEmpty) {
      for (final apparatus in _apparatus) {
        if (apparatus.name.trim().isEmpty) continue;
        if (_dailyWorkIdSuffix(apparatus.id) == suffix) return apparatus;
        if (apparatus.physicalAssetId.trim().isNotEmpty &&
            _dailyWorkIdSuffix(apparatus.physicalAssetId) == suffix) {
          return apparatus;
        }
        if (apparatus.workUnitId.trim().isNotEmpty &&
            _dailyWorkIdSuffix(apparatus.workUnitId) == suffix) {
          return apparatus;
        }
      }
    }
    return null;
  }

  String _apparatusName(String apparatusId) =>
      _canonicalApparatus(apparatusId)?.name.trim() ?? '';

  String _apparatusOrLocationName(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '—';
    final canonicalName = _apparatusName(trimmed);
    if (canonicalName.isNotEmpty) return canonicalName;
    // Never leak technical IDs like `apparatus:default:asset:010`
    // to workers — fall back to their own apparatus name.
    if (trimmed.contains(':')) {
      try {
        final assigned =
            AppSession.instance.profile?.assignedApparatus ?? const <String>[];
        for (final id in assigned) {
          final name = _apparatusName(id);
          if (name.isNotEmpty) return name;
        }
        for (final apparatus in _apparatus) {
          if (apparatus.name.trim().isNotEmpty) {
            return apparatus.name.trim();
          }
        }
      } catch (_) {}
      return '—';
    }
    return trimmed;
  }

  Future<_DailyReport> _loadHistory() async {
    final date = _selectedDate;
    if (_preparation) {
      final report = await MobileApi.instance.preparationCuttingDaily(
        date: date.toIso8601String().split('T').first,
      );
      return (preparation: report, batches: const <AdminProgressBatch>[]);
    }
    final batches = await (widget.historyLoader?.call() ??
        MobileApi.instance.adminProgressQrHistory(productionDay: date));
    return (
      preparation: null,
      batches: dailyWorkBatches(batches, date)
    );
  }

  Future<void> _retry() async {
    if (!_current) return;
    final future = _loadHistory();
    setState(() => _future = future);
    // FutureBuilder renders any error and the retry action.
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _chooseDate() async {
    final today = productionToday();
    final selected = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => _DailyWorkDatePickerDialog(
        initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
        firstDate: DateTime(2000),
        lastDate: today,
      ),
    );
    if (!_current || selected == null) {
      return;
    }
    if (selected == _selectedDate) return;
    setState(() {
      _selectedDate = selected;
      _future = _loadHistory();
    });
  }

  Future<void> _showJob(PreparationCuttingJob job) async {
    if (!_current || job.completion == null) return;
    await showWorkerOrderDetailSheet<void>(
      context: context,
      builder: (_) => PreparationCuttingJobSheet(
        job: job,
        canStart: false,
        onChanged: _retry,
      ),
    );
  }

  Future<void> _showWip(AdminProgressBatch batch) async {
    if (!_current) return;
    final payload = batch.qrPayload.trim();
    if (payload.isEmpty) {
      await showMissingWipQrDialog(context);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RpsQrReprintSheet(
        title: context.l10n.productionText('worker.daily.wip_qr'),
        payload: payload,
        itemName: _dailyWorkProductTitle(batch, 0),
        previewKey: ValueKey('daily-work-wip-preview-${batch.batchId}'),
        reprintButtonKey: ValueKey('daily-work-wip-reprint-${batch.batchId}'),
        editButtonKey: ValueKey('daily-work-wip-sheet-edit-${batch.batchId}'),
        details: _dailyWorkSheetDetails(context, batch),
        onReprint: () async {
          if (!_current) throw const RpsQrReprintCancelled();
          final printer = await pickProgressPrinter(context);
          if (!_current) throw const RpsQrReprintCancelled();
          return reprintWipQr(batch: batch, printer: printer);
        },
        onEdit: _canCorrectWip(batch) && !_isCorrecting(batch)
            ? () async {
                Navigator.of(sheetContext).pop();
                await Future<void>.delayed(Duration.zero);
                if (_current) {
                  await _editWip(batch);
                }
              }
            : null,
        errorMessage: (error) => _dailyWorkReprintError(error, context.l10n),
        successMessage: context.l10n.productionText(
          'worker.daily.wip_qr.reprinted',
        ),
      ),
    );
  }

  /// Bottom sheet details — har bir metrika alohida aniq qator.
  /// Card'dan farqli: sheet'da vertikal joy muammo emas, aniqlik muhim.
  /// Shared `RpsQrReprintSheet` widget o'zgarmaydi.
  List<RpsQrDetail> _dailyWorkSheetDetails(
    BuildContext context,
    AdminProgressBatch batch,
  ) {
    final l10n = context.l10n;
    final details = <RpsQrDetail>[];
    if (batch.orderId.trim().isNotEmpty) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.daily.order'),
          batch.orderId.trim(),
        ),
      );
    }
    details.add(
      RpsQrDetail(
        l10n.productionText('worker.wip.info.qr'),
        _dailyWorkQrOrDash(batch),
      ),
    );
    final lengthM = _dailyWorkLengthM(batch);
    details.add(
      RpsQrDetail(
        l10n.productionText('worker.daily.field.length'),
        lengthM == null
            ? formatQuantityWithUnit(
                batch.producedQty,
                batch.uom,
                trimTrailingZeros: true,
              )
            : formatQuantityWithUnit(lengthM, 'm', trimTrailingZeros: true),
      ),
    );
    if (batch.finishedGoodsKg != null) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.daily.field.weight'),
          formatQuantityWithUnit(
            batch.finishedGoodsKg!,
            'kg',
            trimTrailingZeros: true,
          ),
        ),
      );
    }
    if (batch.bobinaKg != null) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.daily.field.roll'),
          formatQuantityWithUnit(
            batch.bobinaKg!,
            'kg',
            trimTrailingZeros: true,
          ),
        ),
      );
    }
    if (batch.diameter != null) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.daily.field.diameter'),
          formatQuantityWithUnit(
            batch.diameter!,
            'mm',
            trimTrailingZeros: true,
          ),
        ),
      );
    }
    details.add(
      RpsQrDetail(
        l10n.productionText('worker.daily.status'),
        _dailyWorkStatusLabel(context, batch),
      ),
    );
    if (batch.startedAtUnix > 0) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.wip.info.started'),
          productionDateTimeLabel(batch.startedAtUnix),
        ),
      );
    }
    if (batch.completedAtUnix > 0) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.wip.info.finished'),
          productionDateTimeLabel(batch.completedAtUnix),
        ),
      );
    }
    final hasSource = batch.apparatus.trim().isNotEmpty;
    final hasCurrent = batch.currentLocation.trim().isNotEmpty;
    final source = hasSource ? _apparatusOrLocationName(batch.apparatus) : '';
    final current =
        hasCurrent ? _apparatusOrLocationName(batch.currentLocation) : '';
    if (source.isNotEmpty) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.wip.info.source'),
          source,
        ),
      );
    }
    if (current.isNotEmpty) {
      details.add(
        RpsQrDetail(
          l10n.productionText('worker.wip.info.location'),
          current,
        ),
      );
    }
    return details;
  }

  bool _isCorrecting(AdminProgressBatch batch) =>
      _correctingBatchIds.contains(batch.batchId.trim());

  Future<void> _editWip(AdminProgressBatch batch) async {
    if (!_current || !_canCorrectWip(batch) || _isCorrecting(batch)) {
      return;
    }
    final draft = await showDialog<_DailyWorkWipCorrectionDraft>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _DailyWorkWipEditDialog(
        batch: batch,
        operation: _canonicalApparatus(batch.apparatus)?.operation.trim() ?? '',
      ),
    );
    if (!mounted || !_current || draft == null) {
      return;
    }
    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (_) => const _DailyWorkCorrectionReasonDialog(),
    );
    if (!mounted || !_current || reason == null) {
      return;
    }
    final batchId = batch.batchId.trim();
    setState(() => _correctingBatchIds.add(batchId));
    try {
      final input = draft.toInput(batch: batch, reason: reason);
      final saver = widget.correctionSaver;
      final corrected = saver == null
          ? await MobileApi.instance.adminProgressBatchCorrect(input)
          : await saver(input);
      if (!mounted || !_current) {
        return;
      }
      setState(() => _correctedBatches[batchId] = corrected);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.productionText('worker.daily.wip_updated'),
          ),
        ),
      );
    } catch (error) {
      if (!mounted || !_current) {
        return;
      }
      final message = _dailyWorkCorrectionError(error, context.l10n);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (_current) {
        setState(() => _correctingBatchIds.remove(batchId));
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSession.instance.revision,
        builder: (context, _) => _current
            ? FutureBuilder<_DailyReport>(
                future: _future,
                builder: _buildPage,
              )
            : const SizedBox.shrink(),
      );

  Widget _buildPage(
      BuildContext context, AsyncSnapshot<_DailyReport> snapshot) {
    final workspace = snapshot.data?.preparation?.apparatus;
    final splitting =
        workspace != null && workspace != PreparationWorkerApparatus.preparation;
    final profile = AppSession.instance.profile;
    final apparatusLabel = _dailyWorkApparatusLabel(
      profile?.assignedApparatus ?? const <String>[],
      _apparatus,
      context.l10n,
    );
    final workerName = _showsRezkaTeam
        ? context.l10n.productionText('worker.daily.rezka_team')
        : _dailyWorkFirstNotEmpty([
            profile?.displayName ?? '',
            profile?.legalName ?? '',
            apparatusLabel,
          ]);
    return AppShell(
      title: context.l10n.productionText('worker.daily'),
      subtitle: _preparation
          ? ''
          : context.l10n.productionText(
              'worker.daily.subtitle',
              values: {'apparatus': apparatusLabel},
            ),
      nativeTopBar: true,
      preferDrawerLeading: _preparation,
      drawer: splitting
          ? const RawMaterialSplitDrawer(daily: true)
          : _preparation
              ? const PreparationWorkerDrawer(tab: PreparationWorkerTab.daily)
              : AparatchiNavigationDrawer(
                  selectedIndex: 1,
                  selectedRouteName: AppRoutes.apparatusDailyWork,
                  onNavigate: (routeName) =>
                      DrawerNavigation.openRoute(context, routeName),
                ),
      bottom: splitting
          ? const RawMaterialSplitDock(daily: true)
          : _preparation
              ? const PreparationWorkerDock(tab: PreparationWorkerTab.daily)
              : const AparatchiDock(activeTab: null),
      contentPadding: EdgeInsets.zero,
      child: ColoredBox(
        color: AppTheme.shellStart(context),
        child: _buildBody(
          context,
          snapshot,
          splitting ? '$workerName • ${workspace.label}' : workerName,
          splitting,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<_DailyReport> snapshot,
    String workerName,
    bool splitting,
  ) {
    final l10n = context.l10n;
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: AppLoadingIndicator());
    }
    if (snapshot.hasError) {
      final error = snapshot.error;
      return AppRetryState(
        onRetry: _retry,
        message: l10n.productionText(
          error is MobileApiException &&
                  error.code == 'daily_split_history_incomplete'
              ? 'worker.daily.incomplete_history'
              : 'worker.daily.load_failed',
        ),
      );
    }
    final report = snapshot.requireData;
    final batches = report.batches.map((batch) {
      final edited = _correctedBatches[batch.batchId.trim()];
      return edited != null && edited.revision > batch.revision
          ? edited
          : batch;
    }).toList(growable: false);
    final groups = dailyWorkOrderGroups(batches);
    final jobs = report.preparation?.jobs ?? const <PreparationCuttingJob>[];
    final splits = report.preparation?.splits ?? const <RawSplitResult>[];
    final count = splitting
        ? splits.length
        : _preparation
            ? jobs.length
            : groups.length;
    final totals = preparationDailyTotals(jobs);
    final n = preparationCuttingNumber;
    final metrics = splitting
        ? _splitMetrics(l10n, splits)
        : _preparation
            ? [
                (l10n.productionText('worker.daily.cuts'), '${jobs.length}'),
                (l10n.productionText('worker.daily.rolls'), '${totals.rolls}'),
                (
                  l10n.productionText('worker.daily.field.length'),
                  '${n(totals.metres)} m'
                ),
                (
                  l10n.productionText('worker.daily.remainder'),
                  '${n(totals.remainder)} m'
                ),
              ]
            : [
                (
                  l10n.productionText('worker.daily.order'),
                  '${dailyWorkOrderCount(batches)}'
                ),
                ('WIP', '${batches.length}'),
                (
                  l10n.productionText('worker.daily.used'),
                  '${batches.where((batch) => dailyWorkStatus(batch) == 'Ishlatilgan').length}'
                ),
              ];
    return AppRefreshIndicator(
      onRefresh: _retry,
      allowRefreshOnShortContent: true,
      child: ListView.builder(
        key: ValueKey(_selectedDate),
        physics: const TopRefreshScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          4,
          4,
          4,
          MediaQuery.viewPaddingOf(context).bottom + 120,
        ),
        itemCount: count == 0 ? 2 : count + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DailyWorkSummary(
                  date: _selectedDate,
                  workerName: workerName,
                  metrics: metrics,
                  onChooseDate: _chooseDate,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                  child: Text(
                    l10n.productionText(splitting
                        ? 'worker.daily.completed_splits'
                        : _preparation
                            ? 'worker.daily.completed_cuts'
                            : 'worker.daily.produced_wips'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            );
          }
          if (count == 0) {
            return splitting
                ? const _DailyWorkEmpty(messageKey: 'worker.daily.no_splits')
                : const _DailyWorkEmpty();
          }
          final row = index - 1;
          if (splitting) {
            return _splitRow(splits[row], row, count);
          }
          if (_preparation) {
            final job = jobs[row];
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: SummaryCard(
                key: ValueKey('preparation-cut-job-${job.id}'),
                slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                    row, count),
                cornerRadius: 18,
                title: cuttingJobTitle(job),
                subtitle: cuttingJobSubtitle(job),
                value: '#${job.id}',
                onTap: () => unawaited(_showJob(job)),
              ),
            );
          }
          final group = groups[row];
          return Padding(
            key: ValueKey(group.key),
            padding: const EdgeInsets.only(bottom: 10),
            child: _DailyWorkOrderGroupCard(
              key: ValueKey('daily-work-order-group-${group.key}'),
              group: group,
              onLongPress: _showWip,
              onEdit: _editWip,
              isCorrecting: _isCorrecting,
              apparatusLabel: _apparatusOrLocationName,
            ),
          );
        },
      ),
    );
  }

  List<(String, String)> _splitMetrics(
      AppLocalizations l10n, List<RawSplitResult> splits) {
    final (:rolls, :metres, :netKg, :wasteKg, :astatka) = splitDailyTotals(splits);
    return [
      (l10n.productionText('worker.daily.splits'), '${splits.length}'),
      (l10n.productionText('worker.daily.split_outputs'), '$rolls'),
      (
        l10n.productionText('worker.daily.field.length'),
        metres == null ? '—' : '${rawSplitDisplayUnits(metres)} m'
      ),
      (
        l10n.productionText('worker.paddon.total_net'),
        '${rawSplitDisplayUnits(netKg)} kg'
      ),
      if (astatka > BigInt.zero)
        (l10n.productionText('worker.daily.remainder'), '${rawSplitDisplayUnits(astatka)} m'),
      (
        l10n.productionText('worker.daily.field.total_waste'),
        '${rawSplitDisplayUnits(wasteKg)} kg'
      ),
    ];
  }

  Widget _splitRow(RawSplitResult split, int row, int count) {
    final theme = Theme.of(context);
    final instant = DateTime.tryParse(split.createdAt ?? '');
    final warehouse = split.source.warehouse.trim();
    final location = [
      if (instant != null)
        productionDateTimeLabel(
          instant.millisecondsSinceEpoch ~/ 1000,
          includeDate: false,
        ),
      if (warehouse.isNotEmpty) warehouse,
    ].join(' • ');
    final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(row, count);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SummaryCard(
        key: ValueKey('daily-split-${split.id}'),
        slot: slot,
        cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
        borderRadiusOverride: count == 1
            ? BorderRadius.circular(M3SegmentedListGeometry.cornerLarge)
            : null,
        title: split.source.labelName,
        titleStyle: theme.textTheme.titleMedium,
        subtitle: [
          if (location.isNotEmpty) location,
          '${rawSplitTitle(split)} • ${rawSplitSubtitle(split, includeWarehouse: false)}',
        ].join('\n'),
        subtitleStyle: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          height: 1.5,
        ),
        subtitleMaxLines: 5,
        value: '',
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          builder: (_) => RawSplitDetailsSheet.readOnly(result: split),
        ),
      ),
    );
  }
}

class _DailyWorkOrderGroupCard extends StatefulWidget {
  const _DailyWorkOrderGroupCard({
    super.key,
    required this.group,
    required this.onLongPress,
    required this.onEdit,
    required this.isCorrecting,
    required this.apparatusLabel,
  });

  final DailyWorkOrderGroup group;
  final ValueChanged<AdminProgressBatch> onLongPress;
  final ValueChanged<AdminProgressBatch> onEdit;
  final bool Function(AdminProgressBatch) isCorrecting;
  final String Function(String value) apparatusLabel;

  @override
  State<_DailyWorkOrderGroupCard> createState() =>
      _DailyWorkOrderGroupCardState();
}
