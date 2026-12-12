part of '../fab_action_menu.dart';

void showDockActionMenu(
  BuildContext context, {
  required List<FabMenuAction> actions,
}) {
  _showDockMenu(context, (_) {
    final n = actions.length;
    return [
      for (var i = 0; i < actions.length; i++)
        _FabMenuItem(
          key: ValueKey('admin-hub-custom-${actions[i].title}'),
          title: actions[i].title,
          icon: actions[i].icon,
          routeName: '',
          row: i,
          staggerOrder: n - 1 - i,
          enabled: actions[i].enabled,
          onTap: actions[i].onTap,
        ),
    ];
  });
}

/// Rebuild route labels and permissions with the overlay's current context.
void showDockRouteMenu(
  BuildContext context, {
  required List<DockMenuDestination> Function(BuildContext) destinations,
}) {
  _showDockMenu(context, (context) {
    final visible = destinations(context);
    final n = visible.length;
    return [
      for (var i = 0; i < visible.length; i++)
        _FabMenuItem(
          key: visible[i].key,
          title: visible[i].title,
          icon: visible[i].icon,
          routeName: visible[i].routeName,
          row: i,
          staggerOrder: n - 1 - i,
        ),
    ];
  });
}

void _showDockMenu(
  BuildContext context,
  List<_FabMenuItem> Function(BuildContext) buildItems,
) {
  if (_dockMenuOverlayEntry != null) {
    _dockMenuOverlayKey.currentState?.setOpen(true);
    return;
  }

  final overlay = Overlay.of(context, rootOverlay: true);
  final navigator = Navigator.of(context);
  late final OverlayEntry entry;

  void closeMenuNow() {
    dockActionMenuOpen.value = false;
    if (entry.mounted) {
      entry.remove();
    }
    if (_dockMenuOverlayEntry == entry) {
      _dockMenuOverlayEntry = null;
    }
  }

  void requestCloseMenu() {
    final currentState = _dockMenuOverlayKey.currentState;
    if (currentState != null) {
      currentState.setOpen(false);
      return;
    }
    closeMenuNow();
  }

  void openRoute(String routeName) {
    requestCloseMenu();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigator.pushNamed(routeName);
    });
  }

  entry = OverlayEntry(
    builder: (overlayContext) {
      return _DockActionOverlay(
        key: _dockMenuOverlayKey,
        buildItems: buildItems,
        onClose: closeMenuNow,
        onOpenRoute: openRoute,
      );
    },
  );

  _dockMenuOverlayEntry = entry;
  dockActionMenuOpen.value = true;
  overlay.insert(entry);
}

class _DockActionOverlay extends StatefulWidget {
  const _DockActionOverlay({
    super.key,
    required this.buildItems,
    required this.onClose,
    required this.onOpenRoute,
  });

  final List<_FabMenuItem> Function(BuildContext) buildItems;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenRoute;

  @override
  State<_DockActionOverlay> createState() => _DockActionOverlayState();
}
