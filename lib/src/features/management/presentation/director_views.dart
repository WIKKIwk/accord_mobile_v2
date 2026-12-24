import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/cards/summary_card.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/menu_action_row.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../preparation/presentation/preparation_production_screen.dart';
import '../../qolip/presentation/director_qolip_tabs.dart';
import '../../shared/models/app_models.dart';
import 'director_menu.dart';

part 'people_cards.dart';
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
        productionData = null,
        settings = null;
  const DirectorView.staff({super.key})
      : section = DirectorSection.staff,
        productionData = null,
        settings = null;
  const DirectorView.stats({super.key})
      : section = DirectorSection.stats,
        productionData = null,
        settings = null;
  const DirectorView.production(this.productionData, {super.key, this.settings})
      : section = DirectorSection.production;
  const DirectorView.molds({super.key, bool recent = false})
      : section = recent ? DirectorSection.recent : DirectorSection.clients,
        productionData = null,
        settings = null;
  final DirectorSection section;
  final Map<String, dynamic>? productionData;
  final Widget Function()? settings;
  String get area => productionData?['id'] as String? ?? 'qadoq';
  @override
  State<DirectorView> createState() => _ViewState();
}

class _ViewState extends State<DirectorView>
    with SingleTickerProviderStateMixin {
  final scope = currentSessionReadScope();
  int days = 30;
  String search = '', department = '', presence = '', sort = 'Ism';
  bool ascending = false;
  late final TabController tabs;
  late Future<List<_Rows>> pending;
  _Rows staff = [], metrics = [], incidents = [], molds = [];
  DirectorSection get section => widget.section;
  bool get hr => section == DirectorSection.hr;
  bool get production => section == DirectorSection.production;
  bool isMaster(_Row row) =>
      row['role'] == 'tayyorlov_masteri' &&
      (widget.productionData!['masters'] as List).contains(row['id']);
  Map<String, String> sections = {};
  bool get isMold =>
      section == DirectorSection.clients || section == DirectorSection.recent;
  bool get current => mounted && scope == currentSessionReadScope();
  List<String> get labels => switch (section) {
        DirectorSection.hr => ['Xodimlar', 'Hodisalar'],
        DirectorSection.production => ['Ish rejalari', 'Tarix', 'Xomashyolar'],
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
    pending = load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<List<_Rows>> load() {
    Future<_Rows> read(String path, bool needed) => needed
        ? MobileApi.instance.managementRows(path, days: days,
            onSections: (values) {
            if (current) sections = values;
          })
        : Future.value(<_Row>[]);
    return Future.wait([
      read('people/staff', !isMold && section != DirectorSection.stats),
      read('director/metrics', !isMold && !hr),
      read('people/incidents',
          hr || production || section == DirectorSection.stats),
      read('director/molds', isMold),
    ]);
  }

  Future<void> reload() async {
    if (!current) return;
    setState(() {
      pending = load();
    });
  }

  void change(VoidCallback fn) => setState(fn);
  Future<void> editRecord([_Row? person]) async {
    if (!current || !hr) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) =>
            _RecordForm(person: person, scope: scope, sections: sections)));
    if (saved == true && current) await reload();
  }

  Widget get period => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final d in _days)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                  label: Text('$d kun'),
                  selected: days == d,
                  onSelected: (_) {
                    if (days == d) return;
                    days = d;
                    reload();
                  }))
      ]));
  Widget get finder => Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: TextField(
          onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Qidirish',
              isDense: true)));
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: AppSession.instance.revision,
      builder: (context, _, child) =>
          !current ? const SizedBox.shrink() : child!,
      child: AppShell(
          title: title,
          subtitle: '',
          nativeTopBar: true,
          contentPadding: EdgeInsets.zero,
          bottom: isMold
              ? DirectorQolipTabs(
                  index: section == DirectorSection.clients ? 2 : 3)
              : null,
          showProfileAction: !production,
          backFallbackRoute: hr ? null : AppRoutes.directorHome,
          drawer: hr
              ? null
              : DirectorMenu(
                  drawer: true,
                  onNavigate: (r) => DrawerNavigation.openRoute(context, r)),
          actions: [
            if (widget.settings case final settings?)
              IconButton(
                  tooltip: 'Bo‘lim sozlamalari',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () async {
                    if (!current) return;
                    final saved = await Navigator.of(context).push<_Row>(
                        MaterialPageRoute(builder: (_) => settings()));
                    if (context.mounted && current && saved != null) {
                      Navigator.pop(context);
                    }
                  }),
            if (section == DirectorSection.recent)
              IconButton(
                  tooltip: ascending ? 'Yangilari avval' : 'Eskilari avval',
                  icon: Icon(
                      ascending ? Icons.arrow_upward : Icons.arrow_downward),
                  onPressed: () => setState(() => ascending = !ascending)),
            IconButton(
                tooltip: 'Yangilash',
                onPressed: reload,
                icon: const Icon(Icons.refresh_rounded)),
          ],
          child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
                if (labels.isNotEmpty)
                  SurfaceTabBar(
                      controller: tabs,
                      tabs: [for (final s in labels) Tab(text: s)]),
                if (isMold || hr || section == DirectorSection.staff) finder,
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
                          staff = data[0];
                          metrics = data[1];
                          incidents = data[2];
                          molds = data[3];
                          if (isMold) return moldList();
                          if (section == DirectorSection.staff) {
                            return peopleList();
                          }
                          return TabBarView(
                              controller: tabs,
                              children: switch (section) {
                                DirectorSection.hr => [
                                    peopleList(),
                                    incidentList()
                                  ],
                                DirectorSection.production => [
                                    masters(0),
                                    statistics(),
                                    masters(2)
                                  ],
                                _ => [statistics(), reports()],
                              });
                        })),
              ]))));
}

Widget _list(int count, Widget Function(int, M3SegmentVerticalSlot) row,
        {String empty = 'Ma’lumot topilmadi'}) =>
    count == 0
        ? Center(child: Text(empty))
        : ListView.builder(
            padding: const EdgeInsets.all(6),
            itemCount: count,
            itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: row(i, _slot(i, count))));

Future<void> _open(BuildContext context, String title, Widget child) =>
    Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => AppShell(
            title: title,
            subtitle: '',
            nativeTopBar: true,
            child: Material(type: MaterialType.transparency, child: child))));

Widget _details(Map<String, Object?> fields) => ListView(children: [
      for (final e in fields.entries)
        if (_txt(e.value).isNotEmpty)
          ListTile(title: Text(e.key), subtitle: SelectableText(_txt(e.value))),
    ]);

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
      return moldRows(visible);
    }
    final ids = clients.keys.toList()
      ..sort((a, b) =>
          clients[a]!.toLowerCase().compareTo(clients[b]!.toLowerCase()));
    return _list(ids.length, (i, slot) {
      final name = clients[ids[i]]!, rows = byClient[ids[i]]!;
      return SummaryCard(
          slot: slot,
          cornerRadius: 18,
          title: name,
          value: '${rows.length} ta',
          onTap: () => _open(context, name, moldRows(rows)));
    });
  }

  Widget moldRows(_Rows rows) => _list(rows.length, (i, slot) {
        final r = rows[i];
        final date = r['last_used'] == null
            ? 'Ishlatish qaydi yo‘q'
            : _when(r['last_used']);
        return SummaryCard(
            slot: slot,
            cornerRadius: 18,
            title: _txt(r['item']),
            value: _txt(r['code']),
            subtitle: _join([date, r['address']]),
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
      });
}
