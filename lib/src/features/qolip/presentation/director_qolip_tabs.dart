import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/session/session.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../shared/models/app_models.dart';

bool get directorQolipView =>
    AppSession.instance.profile?.role == UserRole.director;

class DirectorQolipTabs extends StatelessWidget {
  const DirectorQolipTabs({super.key, required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: index,
      child: Builder(
          builder: (context) => SurfaceTabBar(
                controller: DefaultTabController.of(context),
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  Tab(text: 'Yacheykalar'),
                  Tab(text: 'Mahsulotlar'),
                  Tab(text: 'Mijozlar'),
                  Tab(text: 'Oxirgi ishlatish')
                ],
                onTap: (next) => DrawerNavigation.openRoute(
                    context,
                    const [
                      AppRoutes.qolipHome,
                      AppRoutes.qolipProducts,
                      AppRoutes.directorClients,
                      AppRoutes.directorRecent
                    ][next]),
              )),
    );
  }
}
