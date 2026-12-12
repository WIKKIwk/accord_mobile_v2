part of '../fab_action_menu.dart';

class _FabActionMenuState extends State<FabActionMenu>
    with TickerProviderStateMixin {
  late bool _targetOpen = widget.open;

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

  @override
  void initState() {
    super.initState();
    _setOpen(widget.open, animate: false);
  }

  @override
  void didUpdateWidget(covariant FabActionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) {
      _setOpen(widget.open);
    }
  }

  @override
  void dispose() {
    _spatialController.dispose();
    _fabMorphController.dispose();
    _effectsController.dispose();
    super.dispose();
  }

  void _setOpen(bool open, {bool animate = true}) {
    _targetOpen = open;
    final target = open ? 1.0 : 0.0;
    if (!animate) {
      _spatialController.value = target;
      _fabMorphController.value = target;
      _effectsController.value = target;
      return;
    }
    if ((_spatialController.value - target).abs() < 0.001 &&
        (_fabMorphController.value - target).abs() < 0.001 &&
        (_effectsController.value - target).abs() < 0.001) {
      return;
    }
    _animateWithSpring(
      controller: _spatialController,
      spring: open
          ? _DockActionOverlayState._spatialSpring
          : _DockActionOverlayState._spatialSpringClose,
      target: target,
    );
    _animateWithSpring(
      controller: _fabMorphController,
      spring: open
          ? _DockActionOverlayState._fabMorphSpring
          : _DockActionOverlayState._fabMorphSpringClose,
      target: target,
    );
    _animateWithSpring(
      controller: _effectsController,
      spring: open
          ? _DockActionOverlayState._effectsSpring
          : _DockActionOverlayState._effectsSpringClose,
      target: target,
    );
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
    final n = widget.actions.length;
    return [
      for (var i = 0; i < widget.actions.length; i++)
        _FabMenuItem(
          key: ValueKey('admin-fab-menu-${widget.actions[i].title}'),
          title: widget.actions[i].title,
          icon: widget.actions[i].icon,
          routeName: '',
          row: i,
          staggerOrder: n - 1 - i,
          enabled: widget.actions[i].enabled,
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
    final actions = _menuActions();
    final columns = widget.columns.clamp(1, 4).toInt();
    final rowCount = (actions.length / columns).ceil();
    final menuHeight = rowCount * _fabMenuItemHeight +
        math.max(0, rowCount - 1) * _DockActionOverlayState._menuItemGap;
    final hostWidth = _menuWidth(context, actions, columns);
    final hostHeight = menuHeight +
        _DockActionOverlayState._groupButtonGap +
        _DockActionOverlayState._fabClosedSize;
    final motionAlignment = widget.alignEnd
        ? AlignmentDirectional.bottomEnd
        : AlignmentDirectional.bottomStart;
    return SizedBox(
      width: hostWidth,
      height: hostHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            start: widget.alignEnd ? null : 0,
            end: widget.alignEnd ? 0 : null,
            bottom: _DockActionOverlayState._fabClosedSize +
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
                            targetWidth: _targetActionWidth(
                              context,
                              actions[rowStart + offset],
                            ),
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
                            onTap: widget.actions[rowStart + offset].onTap,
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
              final buttonScale =
                  _targetOpen ? _fabSpringScale(progress) : 1.0;
              final anchoredBottom =
                  _DockActionOverlayState._fabClosedSize -
                      currentButtonSize;
              return PositionedDirectional(
                start: widget.alignEnd ? null : 0,
                end: widget.alignEnd ? 0 : null,
                bottom: anchoredBottom,
                child: Transform.scale(
                  alignment: motionAlignment,
                  scale: buttonScale,
                  child: _MorphFabButton(
                    fabMorphAnimation: _fabMorphController,
                    effectsAnimation: _effectsController,
                    onTap: () {
                      _setOpen(!_targetOpen);
                      widget.onToggle();
                    },
                    closedSize: _DockActionOverlayState._fabClosedSize,
                    openSize: _DockActionOverlayState._fabOpenSize,
                    shapeTween: _fabShapeTween,
                    closedLabel: widget.closedLabel,
                    openLabel: widget.openLabel,
                    closedIcon: widget.closedIcon,
                    openIcon: widget.openIcon,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  double _menuWidth(
    BuildContext context,
    List<_FabMenuItem> actions,
    int columns,
  ) {
    var width = 0.0;
    for (var rowStart = 0; rowStart < actions.length; rowStart += columns) {
      var rowWidth = 0.0;
      for (var offset = 0; offset < columns; offset++) {
        final index = rowStart + offset;
        if (index >= actions.length) {
          break;
        }
        rowWidth += _targetActionWidth(context, actions[index]);
        if (offset != columns - 1 && index + 1 < actions.length) {
          rowWidth += 8;
        }
      }
      if (rowWidth > width) {
        width = rowWidth;
      }
    }
    return math.max(width, _DockActionOverlayState._fabClosedSize);
  }

  double _targetActionWidth(BuildContext context, _FabMenuItem action) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textDirection = Directionality.of(context);
    final columns = widget.columns.clamp(1, 4).toInt();
    final availableWidth = MediaQuery.sizeOf(context).width - 32;
    final maxActionWidth =
        (availableWidth - math.max(0, columns - 1) * 8) / columns;
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ) ??
        TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w500,
        );
    final titlePainter = TextPainter(
      text: TextSpan(text: action.title, style: titleStyle),
      textDirection: textDirection,
      maxLines: 1,
    )..layout();
    final targetWidth = math.max(
      _fabMenuItemHeight,
      _fabActionPaddingStart +
          24 +
          _fabActionIconGap +
          titlePainter.width +
          _fabActionPaddingEnd,
    );
    return math.min(targetWidth, maxActionWidth);
  }
}
