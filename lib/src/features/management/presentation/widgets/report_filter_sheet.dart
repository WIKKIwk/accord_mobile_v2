import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../../core/widgets/feedback/dialog_title_row.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../../core/widgets/pickers/searchable_selection_sheet.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../directory/data/user_directory_repository.dart';
import '../../../shared/models/app_models.dart';
import '../../logic/report_condition.dart';

class ReportFilterSheet extends StatefulWidget {
  const ReportFilterSheet({super.key, required this.conditions});

  final List<ReportCondition> conditions;

  @override
  State<ReportFilterSheet> createState() => _ReportFilterSheetState();
}

class _ReportFilterSheetState extends State<ReportFilterSheet> {
  final _scope = currentSessionReadScope();
  final _scroll = ScrollController();
  late final _draft = widget.conditions.isEmpty
      ? [ReportCondition()]
      : widget.conditions.map(ReportCondition.copy).toList();
  (ReportCondition, String)? _open;
  List<AdminApparatus>? _catalog;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final machines = await MobileApi.instance.adminApparatus(limit: 10000);
      if (mounted) setState(() => _catalog = machines);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _add() {
    setState(() {
      _open = null;
      _draft.add(ReportCondition());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _pickWorkers(ReportCondition condition) async {
    setState(() => _open = null);
    final picked = await showModalBottomSheet<Map<String, String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _Workers(initial: condition.workers),
    );
    if (!mounted || picked == null || _scope != currentSessionReadScope()) {
      return;
    }
    setState(() {
      condition.workers
        ..clear()
        ..addAll(picked);
    });
  }

  Widget _field<T>(ReportCondition condition, String field, IconData icon,
      Map<T, String> options, Set<T> selected, ValueChanged<T> toggle) {
    final id = (condition, field);
    final text = context.l10n.reportText;
    return ExpandableFilterChip<T>(
      label: text(field),
      icon: icon,
      padding: const EdgeInsets.symmetric(vertical: 6),
      emptyLabel:
          options.isEmpty && field != 'worker' ? text('empty') : text('all'),
      selectedValue: null,
      selectedValues: selected,
      expanded: _open == id,
      options: [
        for (final item in options.entries)
          FilterChipOption(value: item.key, label: item.value),
      ],
      onToggle: field == 'worker'
          ? () => _pickWorkers(condition)
          : () => setState(() => _open = _open == id ? null : id),
      onSelect: (value) => setState(() => toggle(value)),
    );
  }

  Widget _condition(ReportCondition c) {
    final catalog = _catalog!;
    final text = context.l10n.reportText;
    final families = {for (final a in catalog) a.family: text(a.family)};
    final machines = {
      for (final a in catalog)
        if (c.family == null || c.family == a.family) a.id: a.name,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _field(c, 'process', Icons.account_tree_outlined, families,
          {if (c.family != null) c.family!}, (value) {
        c.selectFamily(value == c.family ? null : value, catalog);
        _open = null;
      }),
      _field(c, 'machine', Icons.precision_manufacturing_outlined, machines,
          c.machines.keys.toSet(), (value) {
        if (c.machines.remove(value) == null) {
          c.machines[value] = machines[value]!;
        }
      }),
      _field(c, 'worker', Icons.person_outline, c.workers,
          c.workers.keys.toSet(), (_) => _pickWorkers(c)),
      _field(
          c,
          'status',
          Icons.pending_actions_outlined,
          {for (final s in ReportStatus.values) s: text(s.name)},
          c.statuses, (s) {
        if (!c.statuses.add(s)) c.statuses.remove(s);
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = l10n.reportText;
    final valid = _scope == currentSessionReadScope();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DialogTitleRow(
              title: text('filter'), onClose: () => Navigator.pop(context)),
          if (!valid)
            Text(l10n.stageParticipantsText('scope_changed'))
          else if (_failed)
            AppRetryState(onRetry: _load, message: text('error'))
          else if (_catalog == null)
            const AppLoadingIndicator()
          else ...[
            Flexible(
                child: SingleChildScrollView(
              controller: _scroll,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in _draft) ...[
                      if (c != _draft.first)
                        Row(children: [
                          const Expanded(child: Divider()),
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(text('and'))),
                          const Expanded(child: Divider()),
                          IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: MaterialLocalizations.of(context)
                                  .deleteButtonTooltip,
                              onPressed: () => setState(() {
                                    _open = null;
                                    _draft.remove(c);
                                  })),
                        ]),
                      _condition(c),
                    ],
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(text('add')),
                      onPressed: _draft.any((c) => c.isEmpty) ? null : _add,
                    ),
                  ]),
            )),
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(
                  onPressed: () => setState(() {
                        _open = null;
                        _draft
                          ..clear()
                          ..add(ReportCondition());
                      }),
                  child: Text(l10n.clearTitle)),
              FilledButton(
                  style: appFilledActionButtonStyle(),
                  onPressed: () => Navigator.pop(
                      context, _draft.where((c) => !c.isEmpty).toList()),
                  child: Text(text('apply'))),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Workers extends StatefulWidget {
  const _Workers({required this.initial});
  final Map<String, String> initial;

  @override
  State<_Workers> createState() => _WorkersState();
}

class _WorkersState extends State<_Workers> {
  final _scope = currentSessionReadScope();
  late final _selected = Map.of(widget.initial);
  late Future<List<AdminUserListEntry>> _workers = _loadWorkers();

  Future<List<AdminUserListEntry>> _loadWorkers() async {
    final workers = <AdminUserListEntry>[];
    while (mounted && _scope == currentSessionReadScope()) {
      final page = await loadDirectoryPage(
        query: '',
        selectedKind: AdminUserKind.worker,
        limit: 50,
        offset: workers.length,
      );
      workers.addAll(page.items);
      if (!page.hasMore || page.items.isEmpty) break;
    }
    return workers;
  }

  @override
  Widget build(BuildContext context) {
    final text = context.l10n.reportText;
    return SafeArea(
        child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FutureBuilder(
        future: _workers,
        builder: (context, snapshot) {
          if (_scope != currentSessionReadScope()) {
            return Text(context.l10n.stageParticipantsText('scope_changed'));
          }
          if (snapshot.hasError) {
            return AppRetryState(
                message: text('error'),
                onRetry: () async {
                  setState(() => _workers = _loadWorkers());
                });
          }
          final workers = snapshot.data;
          if (workers == null) return const AppLoadingIndicator();
          final labels = {
            for (final worker in workers)
              '${worker.name} · ${worker.id}': worker
          };
          return SearchableSelectionSheet(
            title: text('worker'),
            searchKey: const ValueKey('report-worker-search'),
            searchHint: text('search'),
            emptyText: text('empty'),
            items: labels.keys.toList(),
            heightFactor: 0.85,
            listBottomPadding: 12,
            itemBuilder: (_, label) {
              final w = labels[label]!;
              return CheckboxListTile(
                title: Text(w.name),
                subtitle: Text(w.id),
                value: _selected.containsKey(w.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selected[w.id] = w.name;
                  } else {
                    _selected.remove(w.id);
                  }
                }),
              );
            },
            confirmButton: FilledButton(
                onPressed: () => Navigator.pop(context, _selected),
                child: Text(text('apply'))),
          );
        },
      ),
    ));
  }
}
