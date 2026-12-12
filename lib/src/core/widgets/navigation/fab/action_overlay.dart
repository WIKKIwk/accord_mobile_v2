part of '../fab_action_menu.dart';

class _FabActionOverlayState extends State<_FabActionOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _spatialController = AnimationController(
    vsync: this,
    duration: _DockActionOverlayState._openDuration,
    reverseDuration: _DockActionOverlayState._closeDuration,
    lowerBound: _DockActionOverlayState._spatialLower,
    upperBound: _DockActionOverlayState._spatialUpper,
  );
  late final AnimationController _fabMorphController = AnimationController(
    vsync: this,
    duration: _DockActionOverlayState._openDuration,
    reverseDuration: _DockActionOverlayState._closeDuration,
    lowerBound: _DockActionOverlayState._fabMorphLower,
    upperBound: _DockActionOverlayState._fabMorphUpper,
  );
  late final AnimationController _effectsController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 860),
    reverseDuration: const Duration(milliseconds: 860),
  );
  late final ShapeBorderTween _fabShapeTween = ShapeBorderTween(
    begin: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        appNavigationBarPrimaryButtonBorderRadius,
      ),
    ),
    end: const CircleBorder(),
  );

  bool _targetOpen = false;

  @override
  void initState() {
    super.initState();
    _setOpen(true);
  }

  @override
  void dispose() {
    _spatialController.dispose();
    _fabMorphController.dispose();
    _effectsController.dispose();
    super.dispose();
  }

  void setOpen(bool open) {
    _setOpen(open);
  }

  void _setOpen(bool open) {
    _targetOpen = open;

    final double target = open ? 1.0 : 0.0;
    final spatialFuture = _animateWithSpring(
      controller: _spatialController,
      spring: open
          ? _DockActionOverlayState._spatialSpring
          : _DockActionOverlayState._spatialSpringClose,
      target: target,
    );
    final fabMorphFuture = _animateWithSpring(
      controller: _fabMorphController,
      spring: open
          ? _DockActionOverlayState._fabMorphSpring
          : _DockActionOverlayState._fabMorphSpringClose,
      target: target,
    );
    final effectsFuture = _animateWithSpring(
      controller: _effectsController,
      spring: open
          ? _DockActionOverlayState._effectsSpring
          : _DockActionOverlayState._effectsSpringClose,
      target: target,
    );

    if (!open) {
      unawaited(() async {
        try {
          await Future.wait<void>([
            spatialFuture.orCancel,
            fabMorphFuture.orCancel,
            effectsFuture.orCancel,
          ]);
        } on TickerCanceled {
          return;
        }
        if (!mounted || _targetOpen) {
          return;
        }
        widget.onClose();
      }());
    }
  }

  TickerFuture _animateWithSpring({
    required AnimationController controller,
    required SpringDescription spring,
    required double target,
  }) {
    final simulation = SpringSimulation(
      spring,
      controller.value,
      target,
      controller.velocity,
    )..tolerance = const Tolerance(distance: 0.001, velocity: 0.001);
    return controller.animateWith(simulation);
  }

  List<_FabMenuItem> _menuActions() {
    final visible = widget.actions;
    final n = visible.length;
    return [
      for (var i = 0; i < visible.length; i++)
        _FabMenuItem(
          key: ValueKey('admin-fab-menu-${visible[i].title}'),
          title: visible[i].title,
          icon: visible[i].icon,
          routeName: '',
          row: i,
          staggerOrder: n - 1 - i,
          enabled: visible[i].enabled,
        ),
    ];
  }

  Animation<double> _buildEffectsStagger(
    _FabMenuItem action,
    Animation<double> parent,
  ) {
    final int order = action.staggerOrder;
    final double start = (order * 0.20).clamp(0.0, 0.76);
    final double end = (start + 0.56).clamp(0.0, 1.0);
    return CurvedAnimation(
      parent: parent,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
      reverseCurve: Interval(start, end, curve: Curves.easeInCubic),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final targetBackdropColor = isDarkMode
        ? Colors.black.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.68);
    final viewMetrics = MediaQueryData.fromView(View.of(context));
    final systemBottomInset = dockLayoutBottomInset(
      viewMetrics,
      thinGestureBottom: DockGestureOverlayScope.thinGestureBottomOf(context),
    );
    const dockHeight = 60.0;
    final toggleBottom = appNavigationBarPrimaryButtonBottom(
      dockHeight: dockHeight + systemBottomInset,
    );
    final actions = _menuActions();
    final columns = widget.columns.clamp(1, 4).toInt();
    final menuInset = widget.alignEnd
        ? _DockActionOverlayState._menuTrailingInset
        : _DockActionOverlayState._stackTrailingInset;
    final availableWidth = MediaQuery.sizeOf(context).width - (menuInset * 2);
    final actionWidth =
        (availableWidth - math.max(0, columns - 1) * 8) / columns;

    return Material(
      color: Colors.transparent,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _setOpen(false),
              child: AnimatedBuilder(
                animation: _effectsController,
                builder: (context, _) {
                  final progress = _effectsController.value.clamp(0.0, 1.0);
                  return ColoredBox(
                    color: Color.lerp(
                      Colors.transparent,
                      targetBackdropColor,
                      progress,
                    )!,
                  );
                },
              ),
            ),
          ),
          PositionedDirectional(
            start: widget.alignEnd ? null : menuInset,
            end: widget.alignEnd ? menuInset : null,
            bottom: toggleBottom +
                _DockActionOverlayState._fabClosedSize +
                _DockActionOverlayState._groupButtonGap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: widget.alignEnd
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                for (var rowStart = 0;
                    rowStart < actions.length;
                    rowStart += columns) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var offset = 0; offset < columns; offset++)
                        if (rowStart + offset < actions.length) ...[
                          _FabMenuPill(
                            key: actions[rowStart + offset].key,
                            action: actions[rowStart + offset],
                            targetWidth: actionWidth,
                            spatial: _spatialController,
                            effectsAnimation: _buildEffectsStagger(
                              actions[rowStart + offset],
                              _effectsController,
                            ),
                            overflowAlignment: widget.alignEnd
                                ? AlignmentDirectional.centerEnd
                                : AlignmentDirectional.centerStart,
                            motionKey: ValueKey(
                              'admin-fab-menu-reveal-${actions[rowStart + offset].row}',
                            ),
                            onTap: () {
                              final action =
                                  widget.actions[rowStart + offset].onTap;
                              widget.onClose();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                action();
                              });
                            },
                          ),
                          if (offset != columns - 1 &&
                              rowStart + offset + 1 < actions.length)
                            const SizedBox(width: 8),
                        ],
                    ],
                  ),
                  if (rowStart + columns < actions.length)
                    const SizedBox(
                      height: _DockActionOverlayState._menuItemGap,
                    ),
                ],
              ],
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([
              _fabMorphController,
              _effectsController,
            ]),
            builder: (context, _) {
              final progress = _m3SpatialLerpT(_fabMorphController.value);
              final currentButtonSize = _lerpDouble(
                _DockActionOverlayState._fabClosedSize,
                _DockActionOverlayState._fabOpenSize,
                progress,
              );
              final anchoredBottom = toggleBottom +
                  _DockActionOverlayState._fabClosedSize -
                  currentButtonSize;
              return PositionedDirectional(
                start: widget.alignEnd ? null : menuInset,
                end: widget.alignEnd ? menuInset : null,
                bottom: anchoredBottom,
                child: _MorphFabButton(
                  fabMorphAnimation: _fabMorphController,
                  effectsAnimation: _effectsController,
                  onTap: () => _setOpen(!_targetOpen),
                  closedSize: _DockActionOverlayState._fabClosedSize,
                  openSize: _DockActionOverlayState._fabOpenSize,
                  shapeTween: _fabShapeTween,
                  closedLabel: widget.closedLabel,
                  openLabel: widget.openLabel,
                  closedIcon: widget.closedIcon,
                  openIcon: widget.openIcon,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class FabActionMenu extends StatefulWidget {
  const FabActionMenu({
    super.key,
    required this.open,
    required this.actions,
    required this.onToggle,
    required this.closedLabel,
    required this.openLabel,
    required this.closedIcon,
    this.openIcon = Icons.close_rounded,
    this.alignEnd = true,
    this.columns = 1,
  });

  final bool open;
  final List<FabMenuAction> actions;
  final VoidCallback onToggle;
  final String closedLabel;
  final String openLabel;
  final IconData closedIcon;
  final IconData openIcon;
  final bool alignEnd;
  final int columns;

  @override
  State<FabActionMenu> createState() => _FabActionMenuState();
}
