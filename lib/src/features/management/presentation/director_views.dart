import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/production/production_day.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/cards/summary_card.dart';
import '../../../core/widgets/display/grouped_info_row.dart';
import '../../../core/widgets/display/initial_avatar.dart';
import '../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/lists/catalog_list_row.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/menu_action_row.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../qolip/presentation/director_qolip_tabs.dart';
import '../../shared/models/app_models.dart';
import '../../shared/presentation/widgets/worker_output_history.dart';
import '../logic/report_condition.dart';
import '../logic/staff_work.dart';
import 'production_report_screen.dart' show showProductionReportFiles;
import 'widgets/director_dock.dart';

part 'people_cards.dart';
part 'staff_work_report.dart';
part 'director_statistics.dart';

typedef _Row = Map<String, dynamic>;
typedef _Rows = List<_Row>;
const _areas = {
  'qadoq': 'Qadoq',
  'pe': 'Polietilen',
  'cpp': 'CPP',
  'other': 'Boshqalar',
  'shared': 'Umumiy'
};
const _days = [7, 14, 30, 60, 90];
String _txt(Object? v) => v?.toString().trim() ?? '';
String _join(Iterable<Object?> values) =>
    values.map(_txt).where((s) => s.isNotEmpty).join(' · ');
String _when(Object? raw) {
  final t = DateTime.tryParse(_txt(raw))?.toUtc().add(const Duration(hours: 5));
  if (t == null) return 'Sana yo‘q';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year}  ${two(t.hour)}:${two(t.minute)}';
}

String _number(num value) =>
    value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
String _name(_Row row) => _txt(row['card']?['name'] ?? row['name']);
String _area(_Row row) => _txt(row['card']?['area']);
String _dept(_Row row) => _txt(row['card']?['department']);
bool _match(String term, Iterable<Object?> fields) =>
    fields.any((v) => _txt(v).toLowerCase().contains(term));
final _slot = M3SegmentedListGeometry.standaloneListSlotForIndex;

enum DirectorSection { hr, staff, stats, production, clients, recent }

class DirectorView extends StatefulWidget {
  const DirectorView.hr({super.key})
      : section = DirectorSection.hr,
        productionData = null;
  const DirectorView.staff({super.key})
      : section = DirectorSection.staff,
        productionData = null;
  const DirectorView.stats({super.key})
      : section = DirectorSection.stats,
        productionData = null;
  const DirectorView.production(this.productionData, {super.key})
      : section = DirectorSection.production;
  const DirectorView.molds({super.key, bool recent = false})
      : section = recent ? DirectorSection.recent : DirectorSection.clients,
        productionData = null;
  final DirectorSection section;
  final Map<String, dynamic>? productionData;
  String get area => productionData?['id'] as String? ?? 'qadoq';
  @override
  State<DirectorView> createState() => _ViewState();
}

class _ViewState extends State<DirectorView>
    with TickerProviderStateMixin {
  final scope = currentSessionReadScope();
  int days = 30;
  String search = '', department = '', presence = '', sort = 'Ism';
  String? statsApparatus;
  bool statsApparatusExpanded = false;
  String staffFilterExpanded = '';
  MachineKey? staffMachine;
  StaffWork? staffWork;
  bool ascending = false;
  late final TabController tabs;
  late final TabController periodTabs;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  late Future<List<_Rows>> pending;
  _Rows staff = [], metrics = [], incidents = [], molds = [];
  DirectorSection get section => widget.section;
  bool get hr => section == DirectorSection.hr;
  bool get production => section == DirectorSection.production;
  Map<String, String> sections = {};
  bool get isMold =>
      section == DirectorSection.clients || section == DirectorSection.recent;
  bool get current => mounted && scope == currentSessionReadScope();
  List<String> get labels => switch (section) {
        DirectorSection.hr => ['Xodimlar', 'Hodisalar'],
        DirectorSection.stats => ['Ko‘rsatkichlar', 'Hisobotlar'],
        _ => [],
      };
  String get title => switch (section) {
        DirectorSection.hr => 'HR',
        DirectorSection.staff => 'Xodimlar',
        DirectorSection.stats => 'Tarix va statistika',
        DirectorSection.production => widget.productionData!['name'] as String,
        DirectorSection.clients => 'Mijozlar',
        DirectorSection.recent => 'Oxirgi ishlatish',
      };
  @override
  void initState() {
    super.initState();
    tabs = TabController(length: labels.length, vsync: this);
    periodTabs = TabController(
      length: _days.length,
      initialIndex: _days.indexOf(days),
      vsync: this,
    );
    pending = load();
  }

  @override
  void dispose() {
    tabs.dispose();
    periodTabs.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<List<_Rows>> load() {
    Future<_Rows> read(String path, bool needed) => needed
        ? MobileApi.instance.managementRows(path, days: days,
            staff: section == DirectorSection.staff && path == 'director/metrics',
            onSections: (values) {
            if (current) sections = values;
          })
        : Future.value(<_Row>[]);
    return Future.wait([
      read('people/staff', !isMold && !production && section != DirectorSection.stats),
      read('director/metrics', !isMold && !hr),
      read('people/incidents',
          hr || production || section == DirectorSection.stats),
      read('director/molds', isMold),
    ]);
  }

  Future<void> reload() async {
    if (!current) return;
    final next = load();
    setState(() {
      pending = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  void change(VoidCallback fn) => setState(fn);
  Future<void> editRecord([_Row? person]) async {
    if (!current || !hr) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) =>
            _RecordForm(person: person, scope: scope, sections: sections)));
    if (saved == true && current) await reload();
  }

  Widget get period => SurfaceTabBar(
      controller: periodTabs,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      tabs: [for (final d in _days) Tab(text: '$d kun')],
      onTap: (index) {
        final next = _days[index];
        if (days == next) return;
        days = next;
        reload();
      });
  bool get hasSearch =>
      isMold || hr || section == DirectorSection.staff;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: AppSession.instance.revision,
      builder: (context, _, child) =>
          !current ? const SizedBox.shrink() : child!,
      child: AppShell(
          title: hasSearch ? '' : title,
          subtitle: '',
          nativeTopBar: true,
          contentPadding: EdgeInsets.zero,
          profileActionListenable: hasSearch ? _searchFocus : null,
          showProfileActionResolver:
              hasSearch ? () => !_searchFocus.hasFocus : null,
          titleWidget: hasSearch
              ? AppSearchField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  pageTitle: title,
                  hintText: 'Qidirish',
                  showLeading: false,
                  onChanged: (v) =>
                      setState(() => search = v.trim().toLowerCase()),
                  onClear: () => setState(() {
                    _searchController.clear();
                    search = '';
                  }),
                )
              : null,
          bottom: hr
              ? null
              : DirectorDock(
                  activeTab: switch (section) {
                    DirectorSection.stats => DirectorDockTab.stats,
                    DirectorSection.staff => DirectorDockTab.staff,
                    _ => null,
                  },
                ),
          showProfileAction: !production,
          backFallbackRoute: hr ? null : AppRoutes.directorHome,
          actions: section == DirectorSection.recent
              ? [
                  IconButton(
                      tooltip: ascending ? 'Yangilari avval' : 'Eskilari avval',
                      icon: Icon(ascending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward),
                      onPressed: () => setState(() => ascending = !ascending)),
                ]
              : null,
          child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
                if (isMold)
                  DirectorQolipTabs(
                      index: section == DirectorSection.clients ? 2 : 3),
                if (labels.isNotEmpty)
                  SurfaceTabBar(
                      controller: tabs,
                      tabs: [for (final s in labels) Tab(text: s)]),
                Expanded(
                    child: FutureBuilder<List<_Rows>>(
                        future: pending,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Center(child: AppLoadingIndicator());
                          }
                          if (snapshot.hasError) {
                            return AppRetryState(onRetry: reload);
                          }
                          final data = snapshot.requireData;
                          if (section == DirectorSection.staff &&
                              (staffWork == null || !identical(metrics, data[1]))) {
                            staffWork = StaffWork(data[0], data[1]);
                            if (!staffWork!.labels.containsKey(staffMachine)) {
                              staffMachine = null;
                              sort = 'Ism';
                            }
                          }
                          staff = data[0];
                          metrics = data[1];
                          incidents = data[2];
                          molds = data[3];
                          if (isMold) return moldList();
                          if (section == DirectorSection.staff) {
                            return peopleList();
                          }
                          if (production) return statistics();
                          return TabBarView(
                              controller: tabs,
                              children: switch (section) {
                                DirectorSection.hr => [
                                    peopleList(),
                                    incidentList()
                                  ],
                                _ => [statistics(), reports()],
                              });
                        })),
              ]))));
}

Widget _list(int count, Widget Function(int, M3SegmentVerticalSlot) row,
        {String empty = 'Ma’lumot topilmadi', Future<void> Function()? onRefresh}) {
  final content = count == 0
      ? ListView(
          physics: const TopRefreshScrollPhysics(),
          children: [
            SizedBox(height: 160, child: Center(child: Text(empty))),
          ],
        )
      : ListView.builder(
          physics: onRefresh != null ? const TopRefreshScrollPhysics() : null,
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          itemCount: count,
          itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: row(i, _slot(i, count))));
  if (onRefresh == null) return content;
  return AppRefreshIndicator(
    onRefresh: onRefresh,
    allowRefreshOnShortContent: true,
    child: content,
  );
}

Future<void> _open(BuildContext context, String title, Widget child) =>
    Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => AppShell(
            title: title,
            subtitle: '',
            nativeTopBar: true,
            contentPadding: EdgeInsets.zero,
            bottom: AppSession.instance.profile?.role == UserRole.director
                ? const DirectorDock()
                : null,
            child: Material(type: MaterialType.transparency, child: child))));

String _formatSourceLabel(
  _Row row, {
  bool includeAction = true,
  bool production = false,
}) {
  final rawId = _txt(row['id']);
  final incident = row['occurred_at'] != null;
  if (incident) return 'Hodisalar jurnali';
  final isWaste = row['kind'] == 'waste';
  final item = _txt(row['item']).toLowerCase();
  if (isWaste) {
    return item.contains('rezka') ? 'Rezka chiqindisi' : 'Chiqindi jurnali';
  }
  if (rawId.startsWith('progress-batch:')) {
    final parts = rawId.split(':');
    final actionCode = parts.length > 4 ? parts.last.trim().toLowerCase() : '';
    final actionLabel = switch (actionCode) {
      'complete' => 'Tugatildi',
      'roll_complete' => 'Rulon tugatildi',
      'detach_roll' => 'Rulon yechildi',
      'pause' => 'Pauza',
      'freeze' => 'Muzlatildi',
      _ => '',
    };
    return includeAction && actionLabel.isNotEmpty
        ? 'Ishlab chiqarish partiyasi · $actionLabel'
        : 'Ishlab chiqarish partiyasi';
  }
  if (production || row['area'] != 'qadoq') {
    return item == 'rezka' ? 'Rulon kesish (Rezka)' : 'Tayyorlov kirimi';
  }
  return rawId.isEmpty ? '' : 'Ishlab chiqarish qaydi';
}

Widget _details(Map<String, Object?> fields, {String sourceId = ''}) {
  final visible = [
    for (final e in fields.entries)
      if (_txt(e.value).isNotEmpty) (e.key, _txt(e.value)),
  ];
  final cleanSourceId = sourceId.trim();
  return Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final dividerColor = scheme.outlineVariant.withValues(alpha: 0.45);
      final totalRows = visible.length + (cleanSourceId.isNotEmpty ? 1 : 0);
      return ListView(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
        children: [
          Material(
            color: scheme.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 18,
                      endIndent: 18,
                      color: dividerColor,
                    ),
                  GroupedInfoRow(
                    label: visible[i].$1,
                    value: visible[i].$2,
                    isFirst: i == 0,
                    isLast: i == totalRows - 1,
                  ),
                ],
                if (cleanSourceId.isNotEmpty) ...[
                  if (visible.isNotEmpty)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 18,
                      endIndent: 18,
                      color: dividerColor,
                    ),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: cleanSourceId));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(content: Text('Qayd ID nusxalandi')),
                        );
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                      child: Row(
                        children: [
                          Text(
                            'Qayd ID',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              cleanSourceId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

extension _Molds on _ViewState {
  Widget moldList() {
    final clients = <String, String>{};
    final byClient = <String, _Rows>{};
    final visible = <_Row>[];
    for (final row in molds) {
      final links = (row['clients'] as List? ?? []).cast<_Row>();
      final names = links.map((c) => c['name']).join(', ');
      final item = {...row, 'names': names};
      if (!_match(search, [row['item'], row['code'], row['address'], names])) {
        continue;
      }
      visible.add(item);
      for (final c in links.isEmpty
          ? [
              {'ref': '', 'name': 'Mijoz biriktirilmagan'}
            ]
          : links) {
        clients[c['ref']] = c['name'];
        (byClient[c['ref']] ??= []).add(item);
      }
    }
    if (section == DirectorSection.recent) {
      visible.sort((a, b) {
        final left = DateTime.tryParse(_txt(a['last_used']));
        final right = DateTime.tryParse(_txt(b['last_used']));
        if (left == null) {
          return right == null ? _txt(a['code']).compareTo(_txt(b['code'])) : 1;
        }
        if (right == null) return -1;
        return ascending ? left.compareTo(right) : right.compareTo(left);
      });
      return moldRows(visible, onRefresh: reload);
    }
    final ids = clients.keys.toList()
      ..sort((a, b) =>
          clients[a]!.toLowerCase().compareTo(clients[b]!.toLowerCase()));
    return _list(ids.length, (i, slot) {
      final name = clients[ids[i]]!, rows = byClient[ids[i]]!;
      return CatalogListRow(
          slot: slot,
          addLeadingGap: false,
          icon: Icons.person_outline_rounded,
          title: name,
          subtitle: '${rows.length} ta qolip',
          value: '${rows.length} ta',
          onTap: () => _open(context, name, moldRows(rows)));
    }, onRefresh: reload);
  }

  Widget moldRows(_Rows rows, {Future<void> Function()? onRefresh}) =>
      _list(rows.length, (i, slot) {
        final r = rows[i];
        final date = r['last_used'] == null
            ? 'Ishlatish qaydi yo‘q'
            : _when(r['last_used']);
        return CatalogListRow(
            slot: slot,
            addLeadingGap: false,
            icon: Icons.grid_view_rounded,
            title: _txt(r['item']),
            subtitle: _join([date, r['address']]),
            value: _txt(r['code']),
            onTap: () => _open(
                context,
                r['code'],
                _details({
                  'Mahsulot': r['item'],
                  'Mijoz': r['names'],
                  'Yacheyka': r['address'],
                  'O‘lcham': r['size'],
                  'Oxirgi ishlab chiqarish': date,
                  'Buyurtma': r['order'],
                  'Uskuna': r['machine']
                })));
      }, onRefresh: onRefresh);
}
