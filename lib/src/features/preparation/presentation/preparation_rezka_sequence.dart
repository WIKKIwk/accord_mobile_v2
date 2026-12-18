part of 'preparation_work_map_screen.dart';

class _RezkaSequence extends StatefulWidget {
  const _RezkaSequence({
    super.key,
    required this.machine,
    required this.query,
    required this.active,
    required this.liveSource,
    required this.padding,
  });

  final String machine, query;
  final bool active;
  final Stream<RawSplitSnapshot> Function(RawSplitSnapshot)? liveSource;
  final EdgeInsets padding;

  @override
  State<_RezkaSequence> createState() => _RezkaSequenceState();
}

class _RezkaSequenceState extends State<_RezkaSequence>
    with WidgetsBindingObserver {
  final _scope = currentSessionReadScope();
  final _live = WorkerListSync<RawSplitSnapshot>();
  RawSplitSnapshot? _snapshot;
  List<RawSplitRoll>? _pending;
  bool _foreground = true;
  bool _dragging = false;
  bool _saving = false;
  bool _editingPlan = false;
  String? _error;
  int _generation = 0;

  Future<void> _editRemainder(RawSplitRoll roll) async {
    if (!_active || _editingPlan || !roll.paused) return;
    _editingPlan = true;
    try {
      final saved = await chooseRezkaPlan(
        context,
        pausedStockId: roll.stockId,
        current: () => _active,
      );
      if (saved && mounted && _active) {
        showTopNotice(context, 'Qoldiq rulon kesimi saqlandi', tone: TopNoticeTone.success);
      }
    } catch (error) {
      if (mounted && _active) {
        showTopNotice(context, cuttingWorkError(error), tone: TopNoticeTone.error);
      }
    } finally {
      _editingPlan = false;
    }
  }

  bool get _active =>
      mounted &&
      widget.active &&
      _foreground &&
      _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_reload());
  }

  @override
  void didUpdateWidget(_RezkaSequence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _syncVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncVisibility();
  }

  void _syncVisibility() {
    if (_active) {
      unawaited(_reload());
    } else {
      _generation++;
      _live.clear();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live.clear();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!_active) return;
    final generation = ++_generation;
    _live.clear();
    setState(() {
      _pending = null;
      _error = null;
      _saving = false;
      _dragging = false;
      _snapshot = null;
    });
    final machine = widget.machine;
    try {
      final initial =
          await MobileApi.instance.preparationRezkaSequence(machine);
      if (!_active || generation != _generation) return;
      setState(() => _snapshot = initial);
      _live.follow(
        initial: initial,
        cache: WorkerWindowCache('preparation-rezka-sequence:$machine'),
        active: () => _active,
        source: widget.liveSource ??
            (snapshot) => MobileApi.instance
                .preparationRezkaSequenceLive(machine, snapshot),
        encode: (snapshot) => snapshot.toCache(),
        apply: (snapshot) {
          if (!_dragging) _apply(snapshot);
        },
        reload: _reload,
        denied: () => setState(() {
          _snapshot = null;
          _pending = null;
          _error = 'Apparat navbati yopiq';
        }),
      );
    } catch (error) {
      if (_active && generation == _generation) {
        setState(() => _error = cuttingWorkError(error));
      }
    }
  }

  void _apply(RawSplitSnapshot next) {
    setState(() {
      _snapshot = next;
      _pending = null;
    });
  }

  void _finishDrag() {
    _dragging = false;
    scheduleMicrotask(() {
      final next = _live.current;
      if (_active && !_dragging && next != null && next != _snapshot) {
        _apply(next);
      }
    });
  }

  Future<void> _move(int from, int to, List<RawSplitRoll> movable) async {
    final initial = _snapshot;
    if (!_active ||
        initial == null ||
        _saving ||
        _pending != null ||
        from == to ||
        from < 0 ||
        from >= movable.length ||
        to < 0 ||
        to >= movable.length) {
      return;
    }
    if (_live.current != initial) {
      showTopNotice(context, 'Rezka navbati o‘zgardi. Qayta urinib ko‘ring.',
          tone: TopNoticeTone.error);
      return;
    }
    final generation = _generation;
    final next = [...movable];
    final roll = next.removeAt(from);
    next.insert(to, roll);
    setState(() {
      _pending = next;
      _saving = true;
    });
    try {
      await MobileApi.instance.preparationMoveRezkaSequence(
        machine: widget.machine,
        baseline: initial.queue!,
        stockId: roll.stockId,
        beforeId: to + 1 < next.length ? next[to + 1].stockId : null,
      );
      if (!_active || generation != _generation) return;
      setState(() => _saving = false);
      _live.actions.expect(
        confirmed: () => _pending == null,
        reload: () => unawaited(_reload()),
      );
    } catch (error) {
      if (!mounted || !_active || generation != _generation) return;
      showTopNotice(context, cuttingWorkError(error),
          tone: TopNoticeTone.error);
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error case final message?) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(message),
        TextButton(onPressed: _reload, child: const Text('Qayta urinish')),
      ]));
    }
    final queue = _snapshot?.queue;
    if (queue == null) return const Center(child: AppLoadingIndicator());
    bool matches(RawSplitRoll row) => searchMatches(widget.query, [
          row.barcode,
          row.labelName,
          row.itemCode,
          row.warehouse,
          for (final lane in row.lanes) lane.code,
        ]);
    final fixed =
        queue.where((row) => row.startedAt != null && matches(row)).toList();
    final movable = (_pending ?? queue.where((row) => row.startedAt == null))
        .where(matches)
        .toList();
    final total = fixed.length + movable.length;
    final reorder = widget.query.isEmpty && movable.length > 1;
    Widget row(RawSplitRoll roll, int index, {Widget? drag}) =>
        RawSplitSequenceRow(
          roll: roll,
          index: index,
          slot:
              M3SegmentedListGeometry.standaloneListSlotForIndex(index, total),
          dragHandle: drag,
          onTap: roll.paused ? () => _editRemainder(roll) : null,
        );
    return AppRefreshIndicator(
      onRefresh: _reload,
      allowRefreshOnShortContent: true,
      child: Listener(
        onPointerCancel: (_) => _finishDrag(),
        child: M3SequenceList(
          listKey: PageStorageKey('rezka-${widget.machine}'),
          padding: widget.padding,
          header: Column(children: [
            if (total == 0)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Rulonlar topilmadi.')),
            for (final (index, item) in fixed.indexed)
              Padding(
                  padding: const EdgeInsets.only(
                      bottom: M3SegmentedListGeometry.gap),
                  child: row(item, index)),
          ]),
          itemCount: movable.length,
          itemKey: (index) =>
              ValueKey('rezka-sequence-${movable[index].stockId}'),
          itemBuilder: (_, index) => row(movable[index], fixed.length + index,
              drag: reorder
                  ? M3SequenceDragHandle(
                      index: index, enabled: !_saving && _pending == null)
                  : null),
          onReorderStart: (_) => _dragging = true,
          onReorderEnd: (_) => _finishDrag(),
          onReorder: (from, to) => unawaited(_move(from, to, movable)),
        ),
      ),
    );
  }
}
