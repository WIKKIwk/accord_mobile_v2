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
      length: 2,
      initialIndex: index,
      child: Builder(
          builder: (context) => SurfaceTabBar(
                controller: DefaultTabController.of(context),
                tabs: const [
                  Tab(text: 'Yacheykalar'),
                  Tab(text: 'Mahsulotlar')
                ],
                onTap: (next) => DrawerNavigation.openRoute(context,
                    next == 0 ? AppRoutes.qolipHome : AppRoutes.qolipProducts),
              )),
    );
  }
}
