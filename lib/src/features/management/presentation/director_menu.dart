import 'package:material_ui/material_ui.dart';

import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/menu_action_row.dart';
import '../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../core/widgets/shell/app_shell.dart';

class DirectorHomeScreen extends StatelessWidget {
  const DirectorHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(String route) {
      if (RouteAccess.canOpen(route)) {
        DrawerNavigation.openRoute(context, route);
      }
    }

    return AppShell(
      title: 'Director',
      subtitle: '',
      nativeTopBar: true,
      drawer: DirectorMenu(drawer: true, onNavigate: open),
      child: DirectorMenu(onNavigate: open),
    );
  }
}

typedef _Entry = (String, IconData, String);

class DirectorMenu extends StatefulWidget {
  const DirectorMenu(
      {super.key, this.drawer = false, required this.onNavigate});
  final bool drawer;
  final ValueChanged<String> onNavigate;

  @override
  State<DirectorMenu> createState() => _DirectorMenuState();
}

class _DirectorMenuState extends State<DirectorMenu> {
  static const groups = <String, List<_Entry>>{
    'Director': [
      ('Qadoq', Icons.inventory_2_outlined, 'Qadoq'),
      ('Polimer', Icons.layers_outlined, 'Polimer'),
    ],
    'Qadoq': [
      ('Qoliplar', Icons.grid_view_rounded, AppRoutes.qolipHome),
      ('Xomashyolar', Icons.science_outlined, AppRoutes.directorMaterials),
      ('O‘ramalar ombori', Icons.inventory_2_outlined, AppRoutes.directorRolls),
      ('Xodimlar', Icons.groups_outlined, AppRoutes.adminSuppliers),
      ('Tarix va statistika', Icons.assessment_outlined, AppRoutes.adminReport),
      (
        'Chiqindi omborlari',
        Icons.recycling_outlined,
        AppRoutes.wasteWarehouses
      ),
      (
        'Ish rejalari',
        Icons.calendar_month_outlined,
        AppRoutes.adminProductionMapOrders
      ),
      ('Zavod xaritasi', Icons.factory_outlined, AppRoutes.adminFactoryMap),
    ],
    'Polimer': [
      ('Tayyorlov', Icons.factory_outlined, AppRoutes.directorPreparation),
      ('O‘ramalar ombori', Icons.inventory_2_outlined, AppRoutes.directorRolls),
      ('Xodimlar', Icons.groups_outlined, AppRoutes.adminSuppliers),
    ],
  };

  String group = 'Director';

  bool _select(String route) {
    if (!groups.containsKey(route)) return false;
    setState(() => group = route);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final entries = <_Entry>[
      if (group != 'Director') (group, Icons.arrow_back, 'Director'),
      for (final entry in groups[group]!)
        if (groups.containsKey(entry.$3) || RouteAccess.canOpen(entry.$3))
          entry,
    ];
    if (widget.drawer) {
      return RoleNavigationDrawer(
        selectedIndex: -1,
        onSelectGroup: _select,
        onNavigate: widget.onNavigate,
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
        if (!popped && mounted) _select('Director');
      },
      child: ListView(
        children: [
          M3SegmentSpacedColumn(children: [
            for (var i = 0; i < entries.length; i++)
              MenuActionRow(
                slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                    i, entries.length),
                title: entries[i].$1,
                icon: entries[i].$2,
                onTap: () {
                  final route = entries[i].$3;
                  if (!_select(route)) widget.onNavigate(route);
                },
              ),
          ]),
        ],
      ),
    );
  }
}
