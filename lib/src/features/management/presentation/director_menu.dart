import 'package:material_ui/material_ui.dart';

import '../../../core/session/session_read_scope.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/widgets/buttons/switcher_add_button.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../preparation/presentation/preparation_apparatus_workers_screen.dart';
import 'director_views.dart';
import 'director_qadoq.dart';
import 'widgets/director_dock.dart';
import 'widgets/management_navigation_drawer.dart';
import '../../../core/session/session.dart';
import '../../preparation/presentation/preparation_screen.dart' show PreparationHomeCards;
import '../../preparation/presentation/preparation_navigation.dart' show directorSectionRoute;
import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/menu_action_row.dart';
import '../../../core/widgets/navigation/native_back_button.dart';
import '../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../core/widgets/shell/app_shell.dart';

part 'production_section_editor.dart';
part 'director_section_home.dart';

const _production = 'Ishlab chiqarish';
final _sectionRevision = ValueNotifier<int>(0);

class DirectorHomeScreen extends StatefulWidget {
  const DirectorHomeScreen({super.key});

  @override
  State<DirectorHomeScreen> createState() => _DirectorHomeScreenState();
}

class _DirectorHomeScreenState extends State<DirectorHomeScreen> {
  QadoqPreload? preload;

  @override
  void initState() {
    super.initState();
    _prepareQadoq();
  }

  void _prepareQadoq() {
    if (mounted && RouteAccess.canOpen(AppRoutes.directorQadoq)) {
      preload = QadoqPreload();
    }
  }

  @override
  Widget build(BuildContext context) {
    Future<void> open(String route) async {
      if (!RouteAccess.canOpen(route)) return;
      if (route == AppRoutes.directorQadoq) {
        if (ModalRoute.of(context)?.isCurrent != true) return;
        await Navigator.of(context).pushNamed(route, arguments: preload);
        _prepareQadoq();
        return;
      }
      DrawerNavigation.openRoute(context, route);
    }

    return DirectorMenu(onNavigate: open);
  }
}

typedef _Entry = (String, IconData, String);

class DirectorMenu extends StatefulWidget {
  const DirectorMenu(
      {super.key,
      this.drawer = false,
      this.onOpenGroup,
      required this.onNavigate});
  final bool drawer;
  final ValueChanged<String>? onOpenGroup;
  final ValueChanged<String> onNavigate;

  @override
  State<DirectorMenu> createState() => _DirectorMenuState();
}

class _DirectorMenuState extends State<DirectorMenu> {
  static const groups = <String, List<_Entry>>{
    'Director': [
      ('Qadoq', Icons.inventory_2_outlined, AppRoutes.directorQadoq),
      (_production, Icons.factory_outlined, _production),
    ],
    _production: [
      ('O‘ramalar ombori', Icons.inventory_2_outlined, AppRoutes.directorRolls),
      ('Xodimlar', Icons.groups_outlined, AppRoutes.directorStaff),
    ],
  };

  String group = 'Director';
  final scope = currentSessionReadScope();
  _Catalog? catalog;
  bool loading = false;
  bool archive = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    _sectionRevision.addListener(_refresh);
    directorHomeResetRevision.addListener(_resetToRoot);
  }

  @override
  void dispose() {
    _sectionRevision.removeListener(_refresh);
    directorHomeResetRevision.removeListener(_resetToRoot);
    super.dispose();
  }

  void _resetToRoot() {
    if (!mounted || (group == 'Director' && !archive)) return;
    setState(() {
      group = 'Director';
      archive = false;
    });
  }

  Future<void> _refresh() async {
    if (group != _production || scope != currentSessionReadScope()) return;
    final request = ++generation;
    setState(() => loading = true);
    _Catalog? result;
    try {
      result = _Catalog(await MobileApi.instance.productionSections(scope));
    } catch (_) {
      // Keep warehouse and staff links available during an outage.
    }
    if (!mounted ||
        request != generation ||
        scope != currentSessionReadScope()) {
      return;
    }
    setState(() {
      catalog = result;
      loading = false;
    });
  }

  Future<void> _open(String route) async {
    if (scope != currentSessionReadScope()) return;
    if (!route.startsWith('@')) {
      widget.onNavigate(route);
      return;
    }
    final data = catalog;
    if (data == null || !RouteAccess.canOpen(AppRoutes.directorHome)) return;
    if (route == '@new') {
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => _SectionEditor(catalog: data)));
      return;
    }
    final row = data.sections.where((s) => '@${s['id']}' == route).firstOrNull;
    if (row == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: directorSectionRoute),
        builder: (_) => row['archived'] == true
            ? _SectionEditor(catalog: data, section: row)
            : _DirectorSectionHome(catalog: data, section: row)));
  }

  bool _select(String route) {
    if (route == '@archive') {
      setState(() => archive = !archive);
      return true;
    }
    if (route == '@retry') {
      _refresh();
      return true;
    }
    if (!groups.containsKey(route)) return false;
    setState(() {
      group = route;
      archive = false;
    });
    if (route == _production) _refresh();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.drawer && AppSession.instance.inQadoq) {
      return ManagementNavigationDrawer(
        selectedIndex: -1,
        selectedRouteName: ModalRoute.of(context)?.settings.name,
        onNavigate: widget.onNavigate,
      );
    }
    final back = group == 'Director'
        ? null
        : NativeBackButtonSlot(
            onPressed: () => _select(archive ? '@archive' : 'Director'));
    final title = archive ? 'Arxiv' : group;
    final data = catalog;
    final entries = <_Entry>[
      if (group == _production) ...[
        if (data != null)
          for (final row in data.sections)
            if (row['archived'] == archive)
              (row['name'] as String, Icons.layers_outlined, '@${row['id']}'),
        if (data == null && !loading)
          ('Bo‘limlarni qayta yuklash', Icons.refresh, '@retry'),
      ],
      if (!archive)
        for (final entry in groups[group]!)
          if (groups.containsKey(entry.$3) || RouteAccess.canOpen(entry.$3))
            entry,
      if (group == _production && data != null && !archive) ...[
        ('Bo‘lim yaratish', Icons.add_rounded, '@new'),
        if (data.sections.any((s) => s['archived'] == true))
          ('Arxiv', Icons.archive_outlined, '@archive'),
      ],
    ];
    if (widget.drawer) {
      return RoleNavigationDrawer(
        selectedIndex: -1,
        onSelectGroup: _select,
        headerLabel: back == null ? null : title,
        headerLeading: back,
        onNavigate: (route) {
          widget.onOpenGroup?.call(group);
          _open(route);
        },
        destinations: [
          for (final (title, icon, route) in entries)
            RoleNavigationDrawerDestination(
              label: title,
              icon: icon,
              selectedIcon: icon,
              routeName: route,
            ),
        ],
      );
    }
    return PopScope(
      canPop: group == 'Director',
      onPopInvokedWithResult: (popped, _) {
        if (!popped && mounted) _select(archive ? '@archive' : 'Director');
      },
      child: AppShell(
        title: title,
        contentPadding: EdgeInsets.zero,
        appBarBottomLoading: group == _production && loading,
        actions: group == _production
            ? [
                IconButton(
                    tooltip: 'Yangilash',
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: loading ? null : _refresh)
              ]
            : null,
        subtitle: '',
        nativeTopBar: true,
        leading: back,
        backFallbackRoute: back == null ? null : AppRoutes.directorHome,
        drawer: back == null
            ? DirectorMenu(
                drawer: true,
                onNavigate: widget.onNavigate,
                onOpenGroup: _select,
              )
            : null,
        bottom: DirectorDock(
          activeTab: DirectorDockTab.home,
          onHomeTap: _resetToRoot,
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          children: [
            if (archive && entries.isEmpty && !loading)
              const Center(child: Text('Arxiv bo‘sh')),
            M3SegmentSpacedColumn(children: [
              for (var i = 0; i < entries.length; i++)
                MenuActionRow(
                  slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                      i, entries.length),
                  title: entries[i].$1,
                  icon: entries[i].$2,
                  onTap: () {
                    final route = entries[i].$3;
                    if (!_select(route)) _open(route);
                  },
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
