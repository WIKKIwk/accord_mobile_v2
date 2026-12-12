import 'package:flutter/widgets.dart';

class FabMenuAction {
  const FabMenuAction({
    required this.title,
    required this.icon,
    required this.onTap,
    this.enabled = true,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;
}

class DockMenuDestination {
  const DockMenuDestination({
    required this.key,
    required this.title,
    required this.icon,
    required this.routeName,
  });

  final Key key;
  final String title;
  final IconData icon;
  final String routeName;
}
