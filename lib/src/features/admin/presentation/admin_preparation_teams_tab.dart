part of 'admin_worker_settings_screen.dart';

class _AdminPreparationTeamsTab extends StatefulWidget {
  const _AdminPreparationTeamsTab();

  @override
  State<_AdminPreparationTeamsTab> createState() =>
      _AdminPreparationTeamsTabState();
}

class _AdminPreparationTeamsTabState extends State<_AdminPreparationTeamsTab> {
  final _session = currentSessionReadScope();
  late Future<AdminPreparationTeams> _future =
      MobileApi.instance.adminPreparationTeams();
  bool _busy = false;

  bool get _current => mounted && _session == currentSessionReadScope();

  Future<void> _refresh() async {
    if (!_current) return;
    final future = MobileApi.instance.adminPreparationTeams();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // The list displays the load error and offers a retry.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!_current || _busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted && _current) {
        showAdminTopNotice(
          context,
          error is MobileApiException
              ? error.message
              : context.l10n.adminText('worker.preparation_save_failed'),
          tone: AdminTopNoticeTone.error,
        );
      }
    } finally {
      if (_current) {
        await _refresh();
        if (_current) setState(() => _busy = false);
      }
    }
  }

  Future<T?> _pick<T>(String label, List<T> items, String Function(T) title) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (context) => M3PickerSheet<T>(
        title: context.l10n.adminText(label),
        hintText: context.l10n.adminText('worker.preparation_search'),
        items: items,
        itemTitle: title,
        itemSubtitle: (_) => '',
        matchesQuery: (item, query) =>
            title(item).toLowerCase().contains(query.trim().toLowerCase()),
        onSelected: (item) => Navigator.of(context).pop(item),
      ),
    );
  }

  Future<void> _add(AdminPreparationTeams data) async {
    final assigned = data.workers.map((worker) => worker.id).toSet();
    final worker = await showModalBottomSheet<AdminWorker>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (context) => M3AsyncPickerSheet<AdminWorker>(
        title: context.l10n.adminText('worker.preparation_pick_worker'),
        hintText: context.l10n.adminText('worker.preparation_search'),
        loadPage: (query, offset, _) async {
          if (!_current || offset != 0) return const [];
          final workers = await MobileApi.instance.adminWorkers(query: query);
          if (!_current) return const [];
          return workers
              .where((worker) => !assigned.contains(worker.id))
              .toList();
        },
        itemTitle: (worker) => worker.name,
        itemSubtitle: (worker) => worker.phone,
        onSelected: (worker) => Navigator.of(context).pop(worker),
      ),
    );
    if (worker == null || !_current) return;
    await _assign(data, workerId: worker.id);
  }

  Future<void> _assign(
    AdminPreparationTeams data, {
    required String workerId,
    int? oldTeam,
    String? currentLevel,
  }) async {
    final oldMaster =
        data.teams.where((team) => team.id == oldTeam).firstOrNull?.masterRef;
    final master = await _pick(
      'worker.preparation_pick_master',
      data.masters.where((master) => master.id != oldMaster).toList(),
      (master) => master.name,
    );
    if (master == null || !_current) return;
    final level = _preparationWorkerLevels.contains(currentLevel)
        ? currentLevel
        : await _pick(
            'worker.level_title',
            _preparationWorkerLevels,
            (level) => _workerLevelLabel(level, context.l10n),
          );
    if (level == null || !_current) return;
    await _run(() => MobileApi.instance.adminAssignPreparationWorker(
          workerId: workerId,
          masterRef: master.id,
          expectedTeamId: oldTeam,
          level: level,
        ));
  }

  Future<void> _replaceMaster(
    AdminPreparationTeam team,
    List<AdminPreparationMaster> available,
  ) async {
    final master = await _pick(
      'worker.preparation_replace_master',
      available,
      (master) => master.name,
    );
    if (master == null || !_current) return;
    await _run(() => MobileApi.instance.adminReplacePreparationTeamMaster(
          teamId: team.id,
          expectedMasterRef: team.masterRef,
          masterRef: master.id,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) {
        if (!_current) return const SizedBox.shrink();
        return FutureBuilder<AdminPreparationTeams>(
          future: _future,
          builder: (context, snapshot) {
            final l10n = context.l10n;
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: AppLoadingIndicator());
            }
            final data = snapshot.data;
            if (data == null || snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: Text(l10n.adminText('worker.preparation_retry')),
                ),
              );
            }
            final masterNames = {
              for (final master in data.masters) master.id: master.name
            };
            final occupied = data.teams.map((team) => team.masterRef).toSet();
            final available = data.masters
                .where((master) => !occupied.contains(master.id))
                .toList();
            final workers = <int, List<AdminPreparationWorker>>{};
            for (final worker in data.workers) {
              workers.putIfAbsent(worker.teamId, () => []).add(worker);
            }
            return AppRefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 116),
                children: [
                  OutlinedButton.icon(
                    onPressed:
                        _busy || data.masters.isEmpty ? null : () => _add(data),
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: Text(l10n.adminText('worker.preparation_attach')),
                  ),
                  if (data.masters.isEmpty)
                    ListTile(
                        title: Text(
                            l10n.adminText('worker.preparation_no_masters')))
                  else if (data.teams.isEmpty)
                    ListTile(
                        title: Text(
                            l10n.adminText('worker.preparation_no_teams'))),
                  for (final team in data.teams)
                    Card(
                      child: ExpansionTile(
                        key: PageStorageKey('preparation-team-${team.id}'),
                        title: Text(
                          masterNames[team.masterRef] ??
                              l10n.adminText('worker.preparation_vacant'),
                        ),
                        children: [
                          if (available.isNotEmpty)
                            ListTile(
                              leading:
                                  const Icon(Icons.manage_accounts_outlined),
                              title: Text(l10n.adminText(
                                  'worker.preparation_replace_master')),
                              onTap: _busy
                                  ? null
                                  : () => _replaceMaster(team, available),
                            ),
                          for (final worker in workers[team.id] ??
                              const <AdminPreparationWorker>[])
                            ListTile(
                              title: Text(worker.name),
                              subtitle:
                                  Text(_workerLevelLabel(worker.level, l10n)),
                              trailing: IconButton(
                                tooltip:
                                    l10n.adminText('worker.preparation_move'),
                                onPressed: _busy ||
                                        !data.masters.any((master) =>
                                            master.id != team.masterRef)
                                    ? null
                                    : () => _assign(
                                          data,
                                          workerId: worker.id,
                                          oldTeam: team.id,
                                          currentLevel: worker.level,
                                        ),
                                icon: const Icon(Icons.swap_horiz_rounded),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
