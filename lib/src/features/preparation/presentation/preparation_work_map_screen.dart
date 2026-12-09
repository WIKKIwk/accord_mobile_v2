import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_router.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/m3_sequence_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../admin/presentation/widgets/admin_catalog_search_field.dart';
import '../../admin/presentation/widgets/admin_order_image_thumb.dart';
import '../../admin/presentation/widgets/admin_surface_tab_bar.dart';
import '../../admin/presentation/widgets/admin_top_notice.dart';
import '../../admin/presentation/widgets/production_sequence_row.dart';
import 'preparation_cutting_edit_screen.dart';
import 'preparation_cutting_job_sheet.dart';
import 'preparation_navigation.dart';
import 'preparation_roll_move_view.dart';
import '../models/preparation_cutting_work.dart';
import 'widgets/preparation_cutting_order_summary.dart';
import 'widgets/preparation_cutting_warehouse_picker.dart';

enum _WorkMapTab {
  sequence('Ketma-ketlik'),
  rolls('Rulonlar'),
  move('Ko‘chirish'),
  closed('Yopilgan'),
  audit('Tekshiruv');

  const _WorkMapTab(this.label);
  final String label;
}

class PreparationWorkMapScreen extends StatefulWidget {
  const PreparationWorkMapScreen({super.key});

  @override
  State<PreparationWorkMapScreen> createState() =>
      _PreparationWorkMapScreenState();
}

class _PreparationWorkMapScreenState extends State<PreparationWorkMapScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final TabController _tabs;
  _WorkMapTab _tab = _WorkMapTab.sequence;
  PreparationWorkMap? _workMap;
  List<PreparationCuttingJob>? _closed;
  int? _beforeId;
  String? _queueError, _closedError;
  Timer? _refreshTimer, _searchTimer;
  int _queueRequest = 0, _closedRequest = 0;
  bool _foreground = true, _reading = false, _readingClosed = false;
  bool _moving = false, _dragging = false, _openingEdit = false;

  bool get _current => mounted && _scope == currentSessionReadScope();
  String get _query => _search.text.trim();
  List<PreparationCuttingJob> get _jobs => _workMap?.jobs ?? const [];
  List<PreparationCuttingJob> get _movable =>
      _jobs.where((job) => job.canReorder).toList(growable: false);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _WorkMapTab.values.length, vsync: this)
      ..addListener(_tabChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_readQueue());
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_foreground) unawaited(_readQueue(quiet: true));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _current) unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _searchTimer?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _tabChanged() {
    final tab = _WorkMapTab.values[_tabs.index];
    if (!_current || _tab == tab) return;
    setState(() {
      _tab = tab;
      _dragging = false;
    });
    if (tab == _WorkMapTab.closed) unawaited(_readClosed());
  }

  void _searchChanged(String _) {
    _searchTimer?.cancel();
    setState(() {
      _closedRequest++;
      _readingClosed = false;
      _closed = null;
      _closedError = null;
      _beforeId = null;
    });
    if (_tab == _WorkMapTab.closed) {
      _searchTimer = Timer(const Duration(milliseconds: 280), _readClosed);
    }
  }

  Future<void> _refresh() =>
      _tab == _WorkMapTab.closed ? _readClosed() : _readQueue();

  Future<void> _readQueue({bool quiet = false}) async {
    if (!_current || _moving || _dragging || (quiet && _reading)) return;
    final request = ++_queueRequest;
    setState(() => _reading = true);
    try {
      final map = await MobileApi.instance.preparationWorkMap();
      if (!_current || request != _queueRequest || _dragging) return;
      setState(() {
        _workMap = map;
        _queueError = null;
      });
    } catch (error) {
      if (!_current || request != _queueRequest) return;
      setState(() {
        _queueError = cuttingWorkError(error);
        if (error is MobileApiException && error.statusCode == 403) {
          _workMap = null;
        }
      });
    } finally {
      if (_current && request == _queueRequest) {
        setState(() => _reading = false);
      }
    }
  }

  Future<void> _readClosed({bool more = false}) async {
    if (!_current || (more && (_readingClosed || _beforeId == null))) return;
    final request = ++_closedRequest;
    setState(() => _readingClosed = true);
    try {
      final page = await MobileApi.instance.preparationCompletedCuttingWork(
        search: _query.replaceFirst(RegExp(r'^#'), ''),
        beforeId: more ? _beforeId : null,
      );
      if (!_current || request != _closedRequest) return;
      setState(() {
        _closed = [if (more) ...?_closed, ...page.jobs];
        _beforeId = page.nextBeforeId;
        _closedError = null;
      });
    } catch (error) {
      if (!_current || request != _closedRequest) return;
      setState(() {
        _closedError = cuttingWorkError(error);
        if (error is MobileApiException && error.statusCode == 403) {
          _closed = null;
          _beforeId = null;
        }
      });
    } finally {
      if (_current && request == _closedRequest) {
        setState(() => _readingClosed = false);
      }
    }
  }

  Future<void> _move(int jobId, int? beforeId, String version) async {
    if (!_current || _moving) return;
    setState(() {
      _queueRequest++;
      _reading = false;
      _moving = true;
    });
    try {
      final map = await MobileApi.instance.preparationMoveCuttingSequence(
        version: version,
        jobId: jobId,
        beforeId: beforeId,
      );
      if (!_current) return;
      setState(() {
        _workMap = map;
        _queueError = null;
      });
      _notice('Rulonlar ketma-ketligi saqlandi.');
    } catch (error) {
      if (!_current) return;
      _notice(cuttingWorkError(error));
    } finally {
      if (_current) {
        setState(() => _moving = false);
        await _readQueue(quiet: true);
      }
    }
  }

  void _drag(
      int from, int to, List<PreparationCuttingJob> movable, String version) {
    if (from == to ||
        from < 0 ||
        from >= movable.length ||
        to < 0 ||
        to >= movable.length) {
      return;
    }
    final next = [...movable];
    final job = next.removeAt(from);
    next.insert(to, job);
    unawaited(
        _move(job.id, to + 1 < next.length ? next[to + 1].id : null, version));
  }

  Future<void> _open(PreparationCuttingJob job) async {
    FocusScope.of(context).unfocus();
    final canAssignWarehouse =
        job.plan.warehouse == null && job.status != 'completed' && !job.canEdit;
    final edit = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: AppMotion.sheetEaseOut,
      builder: (sheetContext) => PreparationCuttingJobSheet(
        job: job,
        canStart: false,
        readOnly: true,
        onChanged: _readQueue,
        editLabel: canAssignWarehouse ? 'Ombor tanlash' : 'Tahrirlash',
        onEdit: job.canEdit || canAssignWarehouse
            ? () => Navigator.of(sheetContext).pop(true)
            : null,
      ),
    );
    if (edit != true || !_current) return;
    if (canAssignWarehouse) {
      await _assignLegacyWarehouse(job);
    } else {
      await _edit(job);
    }
  }

  Future<void> _assignLegacyWarehouse(PreparationCuttingJob job) async {
    if (!_current || _openingEdit) return;
    setState(() => _openingEdit = true);
    try {
      final snapshot = await MobileApi.instance.preparationSnapshot();
      if (!_current) return;
      final warehouse = await pickPreparationCuttingWarehouse(
          context, snapshot.assignedWarehouses);
      if (!_current || warehouse == null) return;
      await MobileApi.instance
          .preparationSetLegacyCuttingWarehouse(job, warehouse);
      if (!_current) return;
      await _readQueue();
      if (_current) {
        showAdminTopNotice(context, 'Ombor biriktirildi',
            tone: AdminTopNoticeTone.success);
      }
    } catch (error) {
      if (_current) _notice(cuttingWorkError(error));
    } finally {
      if (_current) setState(() => _openingEdit = false);
    }
  }

  Future<void> _edit(PreparationCuttingJob job) async {
    if (!_current || !job.canEdit || _openingEdit) return;
    setState(() => _openingEdit = true);
    try {
      final source =
          await MobileApi.instance.preparationCuttingEditSource(job.id);
      if (!mounted || !_current) return;
      final saved = await Navigator.of(context).push<PreparationCuttingJob>(
        MaterialPageRoute(
            builder: (_) => PreparationCuttingEditScreen(source: source)),
      );
      if (!mounted || !_current || saved == null) return;
      if (_workMap case final map?) {
        setState(() => _workMap = (
              jobs: [
                for (final row in map.jobs) row.id == saved.id ? saved : row
              ],
              version: map.version,
            ));
      }
      showAdminTopNotice(context, 'Rulon o‘zgarishlari saqlandi',
          tone: AdminTopNoticeTone.success);
    } catch (error) {
      if (_current) _notice(cuttingWorkError(error));
    } finally {
      if (_current) {
        setState(() => _openingEdit = false);
        await _readQueue();
      }
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: context.l10n.adminWorkMapNavTitle,
        subtitle: '',
        nativeTopBar: true,
        automaticallyImplyNativeLeading: false,
        nativeTitleTextStyle: AppTheme.werkaNativeAppBarTitleStyle(context),
        profileActionListenable: _searchFocus,
        showProfileActionResolver: () => !_searchFocus.hasFocus,
        titleWidget: AdminCatalogSearchField(
          controller: _search,
          focusNode: _searchFocus,
          hintText: 'Rulonlarni qidirish',
          onChanged: _searchChanged,
          onClear: () {
            _search.clear();
            _searchChanged('');
          },
          onBackWithContext: (context) =>
              AppShellDrawerScope.maybeOf(context)?.openDrawer(),
          leadingIcon: Icons.menu_rounded,
          leadingTooltip:
              MaterialLocalizations.of(context).openAppDrawerTooltip,
        ),
        contentPadding: EdgeInsets.zero,
        drawer: const PreparationDrawer(
            selectedRouteName: AppRoutes.preparationWorkMap),
        bottom: const PreparationDock(),
        child: ListenableBuilder(
          listenable: AppSession.instance.revision,
          builder: (context, _) => !_current
              ? const SizedBox.shrink()
              : Column(
                  children: [
                    AdminSurfaceTabBar(
                      controller: _tabs,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        for (final tab in _WorkMapTab.values)
                          Tab(height: 38, text: tab.label),
                      ],
                    ),
                    if (_moving ||
                        (_openingEdit &&
                            ModalRoute.of(context)?.isCurrent != false) ||
                        (_tab == _WorkMapTab.closed
                            ? _readingClosed
                            : _reading))
                      const LinearProgressIndicator(minHeight: 2),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [
                          _sequence(),
                          _list(_WorkMapTab.rolls),
                          _movePane(),
                          _list(_WorkMapTab.closed),
                          _list(_WorkMapTab.audit),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      );

  bool _matches(PreparationCuttingJob job) {
    final query = _query.toLowerCase().replaceFirst(RegExp(r'^#'), '');
    return query.isEmpty ||
        [
          '${job.id}',
          cuttingJobTitle(job),
          preparationCuttingNumber(job.plan.parentMetres),
          job.plan.formula?.name ?? '',
          ...job.plan.orders.map((order) => order.label),
        ].any((part) => part.toLowerCase().contains(query));
  }

  Widget _sequence() {
    final version = _workMap?.version;
    final movable = _movable;
    if (_query.isNotEmpty || version == null || movable.length < 2) {
      return _list(_WorkMapTab.sequence);
    }
    final fixed = _jobs.where((job) => !job.canReorder).toList();
    final ongoing = fixed.where((job) => job.status != 'pending').toList();
    final blocked = fixed.where((job) => job.status == 'pending');
    final rows = [...movable, ...blocked];
    final total = ongoing.length + rows.length;
    return AppRefreshIndicator(
      onRefresh: _readQueue,
      child: Listener(
        onPointerCancel: (_) => _dragging = false,
        child: M3SequenceList(
          listKey: const PageStorageKey('preparation-work-map-sequence'),
          padding: _listPadding(),
          header: Column(
            children: [
              if (_queueError case final error?) ListTile(title: Text(error)),
              for (final (index, job) in ongoing.indexed)
                Padding(
                  padding: const EdgeInsets.only(
                      bottom: M3SegmentedListGeometry.gap),
                  child: _row(job, index, total),
                ),
            ],
          ),
          itemCount: rows.length,
          reorderableItemCount: movable.length,
          itemKey: (index) =>
              ValueKey('preparation-sequence-${rows[index].id}'),
          itemBuilder: (_, index) => _row(
            rows[index],
            index + ongoing.length,
            total,
            dragHandle: index < movable.length
                ? M3SequenceDragHandle(index: index, enabled: !_moving)
                : null,
          ),
          onReorderStart: (_) => _dragging = true,
          onReorderEnd: (_) => _dragging = false,
          onReorder: (from, to) => _drag(from, to, movable, version),
        ),
      ),
    );
  }

  Widget _movePane() {
    return Column(
      children: [
        if (_queueError case final error?) ListTile(title: Text(error)),
        Expanded(
          child: PreparationRollMoveView(
            rolls: _movable.where(_matches).toList(growable: false),
          ),
        ),
      ],
    );
  }

  Widget _list(_WorkMapTab tab) {
    final closed = tab == _WorkMapTab.closed;
    final data = closed ? _closed : _workMap?.jobs;
    final error = closed ? _closedError : _queueError;
    final loading = closed ? _readingClosed : _reading;
    if (data == null && error == null && (loading || closed)) {
      return const Center(child: AppLoadingIndicator());
    }
    final visible = (data ?? const <PreparationCuttingJob>[])
        .where((job) => switch (tab) {
              _WorkMapTab.closed => true,
              _WorkMapTab.audit => job.plan.formula == null && _matches(job),
              _ => _matches(job),
            })
        .toList(growable: false);
    final itemCount = visible.length;
    return AppRefreshIndicator(
      onRefresh: closed ? _readClosed : _readQueue,
      allowRefreshOnShortContent: true,
      child: CustomScrollView(
        key: PageStorageKey('preparation-work-map-${tab.name}'),
        physics: const TopRefreshScrollPhysics(),
        slivers: [
          if (error != null)
            SliverToBoxAdapter(child: ListTile(title: Text(error))),
          if (itemCount == 0 && error == null)
            SliverToBoxAdapter(
              child: ListTile(
                  title: Text(switch (tab) {
                _WorkMapTab.audit => 'Tekshiruvda muammo topilmadi.',
                _WorkMapTab.closed => 'Yopilgan rulonlar topilmadi.',
                _ => 'Rulonlar topilmadi.',
              })),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            sliver: SliverList.builder(
              itemCount: itemCount,
              itemBuilder: (context, index) => Padding(
                padding:
                    const EdgeInsets.only(bottom: M3SegmentedListGeometry.gap),
                child: _row(visible[index], index, itemCount),
              ),
            ),
          ),
          if (closed && _beforeId != null)
            SliverToBoxAdapter(
              child: Center(
                child: TextButton(
                  onPressed:
                      loading ? null : () => unawaited(_readClosed(more: true)),
                  child: const Text('Yana yuklash'),
                ),
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: _listPadding().bottom)),
        ],
      ),
    );
  }

  EdgeInsets _listPadding() => EdgeInsets.fromLTRB(
      4, 8, 4, MediaQuery.viewPaddingOf(context).bottom + 136);

  Widget _row(
    PreparationCuttingJob job,
    int index,
    int total, {
    Widget? dragHandle,
  }) {
    final identity = 'master-cutting-roll-${job.id}';
    final accent = switch (job.status) {
      'in_progress' => productionSequenceInProgressAccent,
      'paused' => productionSequencePausedAccent,
      _ => null,
    };
    return ProductionSequenceRow(
      key: ValueKey(identity),
      slot: total == 1 || index == 0
          ? M3SegmentVerticalSlot.top
          : index == total - 1
              ? M3SegmentVerticalSlot.bottom
              : M3SegmentVerticalSlot.middle,
      identity: identity,
      index: index,
      cover: AdminOrderCoverImage(
          displayName: job.plan.material, heroTag: identity),
      title: Text('Rulon #${job.id}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle:
          '${cuttingJobTitle(job)} · ${preparationCuttingNumber(job.plan.parentMetres)} m',
      statusLabel: preparationCuttingStatus(job),
      backgroundColor:
          accent == null ? null : productionSequenceTint(context, accent),
      dragHandle: dragHandle,
      onTap: () => unawaited(_open(job)),
      onLongPress: job.canEdit ? () => unawaited(_edit(job)) : null,
    );
  }
}
