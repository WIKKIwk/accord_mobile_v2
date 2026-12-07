import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/transfer/transfer_list.dart';
import '../../admin/presentation/widgets/admin_order_image_thumb.dart';
import '../../admin/presentation/widgets/production_sequence_row.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_job_sheet.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_cutting_order_summary.dart';

class PreparationCuttingWorkScreen extends StatefulWidget {
  const PreparationCuttingWorkScreen({super.key, this.daily = false});

  final bool daily;

  @override
  State<PreparationCuttingWorkScreen> createState() =>
      _PreparationCuttingWorkScreenState();
}

class _PreparationCuttingWorkScreenState
    extends State<PreparationCuttingWorkScreen> with WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  List<PreparationCuttingJob> _jobs = const [];
  Timer? _refreshTimer;
  bool _foreground = true;
  bool _loading = true;
  int _generation = 0;
  int _readsInFlight = 0;
  String? _date;
  String? _requestedDate;
  String? _error;

  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.daily) {
      _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (_current &&
            _foreground &&
            ModalRoute.of(context)?.isCurrent == true) {
          unawaited(_read(quiet: true));
        }
      });
    }
    unawaited(_read());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _current) unawaited(_read());
  }

  Future<void> _read({bool quiet = false}) async {
    if (!_current || (quiet && _readsInFlight > 0)) return;
    _readsInFlight++;
    final generation = ++_generation;
    try {
      final result = widget.daily
          ? await MobileApi.instance
              .preparationCuttingDaily(date: _requestedDate)
          : (
              date: null,
              jobs: await MobileApi.instance.preparationCuttingQueue()
            );
      if (!_current || generation != _generation) return;
      setState(() {
        _jobs = result.jobs;
        _date = result.date;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!_current || generation != _generation) return;
      final forbidden = error is MobileApiException && error.statusCode == 403;
      if (quiet && !forbidden && _jobs.isNotEmpty) return;
      setState(() {
        if (forbidden) _jobs = const [];
        _error = forbidden
            ? 'Tayyorlov jamoasi navbati mavjud emas.'
            : cuttingWorkError(error);
        _loading = false;
      });
    } finally {
      _readsInFlight--;
    }
  }

  Future<void> _pickDate() async {
    final tashkent = DateTime.now().toUtc().add(const Duration(hours: 5));
    final today = DateTime(tashkent.year, tashkent.month, tashkent.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date == null ? today : DateTime.parse(_date!),
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked == null || !_current) return;
    setState(() {
      _requestedDate = picked.toIso8601String().split('T').first;
      _loading = true;
      _error = null;
    });
    await _read();
  }

  Future<void> _open(PreparationCuttingJob job, {required bool head}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: AppMotion.sheetEaseOut,
      builder: (_) => PreparationCuttingJobSheet(
        job: job,
        canStart: head,
        onChanged: _read,
      ),
    );
    if (_current && !widget.daily) await _read(quiet: true);
  }

  PreparationWorkerTab get _tab =>
      widget.daily ? PreparationWorkerTab.daily : PreparationWorkerTab.queue;

  @override
  Widget build(BuildContext context) => AppShell(
        title: widget.daily ? 'Kunlik ish' : 'Bichimlar navbati',
        subtitle: '',
        nativeTopBar: true,
        preferDrawerLeading: true,
        drawer: PreparationWorkerDrawer(tab: _tab),
        bottom: PreparationWorkerDock(tab: _tab),
        child: ListenableBuilder(
          listenable: AppSession.instance.revision,
          builder: (_, __) => !_current
              ? const SizedBox.shrink()
              : AppRefreshIndicator(
                  onRefresh: _read,
                  allowRefreshOnShortContent: true,
                  child: CustomScrollView(
                    physics: const TopRefreshScrollPhysics(),
                    slivers: [
                      if (widget.daily)
                        SliverToBoxAdapter(
                            child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(_date?.split('-').reversed.join('.') ??
                                'Bugun'),
                          ),
                        )),
                      if (_loading || _error != null || _jobs.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: _loading
                                ? const AppLoadingIndicator()
                                : _error != null
                                    ? Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(_error!,
                                              textAlign: TextAlign.center),
                                          TextButton(
                                            onPressed: () => unawaited(_read()),
                                            child: const Text('Qayta urinish'),
                                          ),
                                        ],
                                      )
                                    : Text(widget.daily
                                        ? 'Tanlangan kunda ish tugatilmagan.'
                                        : 'Navbatda bichim yo‘q.'),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: widget.daily
                              ? const EdgeInsets.all(6)
                              : const EdgeInsets.fromLTRB(4, 8, 4, 0),
                          sliver: SliverList.builder(
                            itemCount: _jobs.length,
                            itemBuilder: (_, index) {
                              final job = _jobs[index];
                              if (!widget.daily) {
                                return _queueRow(context, job, index);
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: M3SegmentFilledSurface(
                                  key:
                                      ValueKey('preparation-cut-job-${job.id}'),
                                  slot: M3SegmentedListGeometry
                                      .standaloneListSlotForIndex(
                                          index, _jobs.length),
                                  cornerRadius: 18,
                                  onTap: () =>
                                      unawaited(_open(job, head: false)),
                                  child: ListTile(
                                    leading: const CircleAvatar(
                                        child: Icon(Icons.check_rounded)),
                                    title: Text(cuttingJobTitle(job)),
                                    subtitle: Text(_subtitle(job)),
                                    trailing:
                                        const Icon(Icons.chevron_right_rounded),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      );

  Widget _queueRow(BuildContext context, PreparationCuttingJob job, int index) {
    final theme = Theme.of(context);
    final identity = 'preparation-cut-job-${job.id}';
    final accent = switch (job.status) {
      'in_progress' => productionSequenceInProgressAccent,
      'paused' => productionSequencePausedAccent,
      _ => null,
    };
    return Padding(
      key: ValueKey(identity),
      padding:
          EdgeInsets.only(top: index == 0 ? 0 : M3SegmentedListGeometry.gap),
      child: ProductionSequenceRow(
        slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
            index, _jobs.length),
        identity: identity,
        index: index,
        cover: AdminOrderCoverImage(
          displayName: job.plan.material,
          heroTag: identity,
        ),
        title: TransferItemTitle(
          code: '',
          title: cuttingJobTitle(job),
          identity: identity,
          theme: theme,
          scheme: theme.colorScheme,
        ),
        subtitle: _subtitle(job),
        backgroundColor:
            accent == null ? null : productionSequenceTint(context, accent),
        onTap: () => unawaited(_open(job, head: index == 0)),
      ),
    );
  }

  String _subtitle(PreparationCuttingJob job) {
    final completion = job.completion;
    if (completion != null) {
      final metres =
          completion.rolls.fold(0.0, (total, roll) => total + roll.metres);
      return '${completion.rolls.length} ta rulon · ${preparationCuttingNumber(metres)} m';
    }
    final status = switch (job.status) {
      'in_progress' => 'Ishda',
      'paused' => 'Pauzada',
      _ => 'Navbatda',
    };
    return '${job.plan.orders.length} ta buyurtma · $status';
  }
}
