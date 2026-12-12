import 'app_root_navigation.dart';
import '../session/session.dart';
import 'package:flutter/widgets.dart';

abstract final class DrawerNavigation {
  DrawerNavigation._();

  /// Keep the signed-in user's home route available for back navigation.
  static void openRoute(BuildContext context, String routeName) {
    final current = ModalRoute.of(context)?.settings.name;
    if (current == routeName) {
      return;
    }
    final navigator = Navigator.of(context);
    if (AppRootNavigation.containsRoute(routeName)) {
      navigator.popUntil((route) => route.settings.name == routeName);
      return;
    }

    final homeRoute = AppSession.instance.homeRoute;
    if (current != homeRoute &&
        AppRootNavigation.containsRoute(homeRoute)) {
      navigator.pushReplacementNamed(routeName);
      return;
    }

    navigator.pushNamed(routeName);
  }
}
