part of '../fab_action_menu.dart';

class FabOverlayActionMenu extends StatefulWidget {
  const FabOverlayActionMenu({
    super.key,
    required this.actions,
    required this.closedLabel,
    required this.openLabel,
    required this.closedIcon,
    this.openIcon = Icons.close_rounded,
    this.alignEnd = true,
    this.columns = 1,
  });

  final List<FabMenuAction> actions;
  final String closedLabel;
  final String openLabel;
  final IconData closedIcon;
  final IconData openIcon;
  final bool alignEnd;
  final int columns;

  @override
  State<FabOverlayActionMenu> createState() =>
      _FabOverlayActionMenuState();
}

class _FabOverlayActionMenuState extends State<FabOverlayActionMenu> {
  OverlayEntry? _entry;
  final GlobalKey<_FabActionOverlayState> _overlayKey =
      GlobalKey<_FabActionOverlayState>();

  @override
  void dispose() {
    _removeOverlay(notify: false);
    super.dispose();
  }

  void _removeOverlay({bool notify = true}) {
    final entry = _entry;
    _entry = null;
    if (entry?.mounted ?? false) {
      entry!.remove();
    }
    if (notify && mounted) {
      setState(() {});
    }
  }

  void _showOverlay() {
    if (_entry != null) {
      _overlayKey.currentState?.setOpen(true);
      return;
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        return _FabActionOverlay(
          key: _overlayKey,
          actions: widget.actions,
          closedLabel: widget.closedLabel,
          openLabel: widget.openLabel,
          closedIcon: widget.closedIcon,
          openIcon: widget.openIcon,
          alignEnd: widget.alignEnd,
          columns: widget.columns,
          onClose: _removeOverlay,
        );
      },
    );
    _entry = entry;
    setState(() {});
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    if (_entry != null) {
      return const SizedBox(
        width: _DockActionOverlayState._fabClosedSize,
        height: _DockActionOverlayState._fabClosedSize,
      );
    }
    return _MorphFabButton(
      fabMorphAnimation: const AlwaysStoppedAnimation<double>(0),
      effectsAnimation: const AlwaysStoppedAnimation<double>(0),
      onTap: _showOverlay,
      closedSize: _DockActionOverlayState._fabClosedSize,
      openSize: _DockActionOverlayState._fabOpenSize,
      shapeTween: ShapeBorderTween(
        begin: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            appNavigationBarPrimaryButtonBorderRadius,
          ),
        ),
        end: const CircleBorder(),
      ),
      closedLabel: widget.closedLabel,
      openLabel: widget.openLabel,
      closedIcon: widget.closedIcon,
      openIcon: widget.openIcon,
    );
  }
}

class _FabActionOverlay extends StatefulWidget {
  const _FabActionOverlay({
    super.key,
    required this.actions,
    required this.closedLabel,
    required this.openLabel,
    required this.closedIcon,
    required this.openIcon,
    required this.alignEnd,
    required this.columns,
    required this.onClose,
  });

  final List<FabMenuAction> actions;
  final String closedLabel;
  final String openLabel;
  final IconData closedIcon;
  final IconData openIcon;
  final bool alignEnd;
  final int columns;
  final VoidCallback onClose;

  @override
  State<_FabActionOverlay> createState() => _FabActionOverlayState();
}
