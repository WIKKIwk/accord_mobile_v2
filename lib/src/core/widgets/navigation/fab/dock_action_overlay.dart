part of '../fab_action_menu.dart';

class _DockActionOverlayState extends State<_DockActionOverlay>
    with TickerProviderStateMixin {
  static const double _fabClosedSize = 80.0;
  static const double _fabOpenSize = 56.0;
  static const double _menuItemGap = 4.0;
  static const double _groupButtonGap = 10.0;
  static const double _menuTrailingInset = 16.0;
  static const double _stackTrailingInset = 16.0;
  static final SpringDescription _spatialSpring =
      SpringDescription.withDampingRatio(
    mass: 1.18,
    stiffness: 230.0,
    ratio: 0.88,
  );
  static final SpringDescription _effectsSpring =
      SpringDescription.withDampingRatio(
    mass: 1.12,
    stiffness: 500.0,
    ratio: 1.0,
  );
  static final SpringDescription _spatialSpringClose =
      SpringDescription.withDampingRatio(
    mass: 1.2,
    stiffness: 400.0,
    ratio: 0.82,
  );
  static final SpringDescription _effectsSpringClose =
      SpringDescription.withDampingRatio(
    mass: 1.08,
    stiffness: 700.0,
    ratio: 1.0,
  );

  /// FAB circle -> rounded rect: slightly under-damped for settle bounce.
  static final SpringDescription _fabMorphSpring =
      SpringDescription.withDampingRatio(
    mass: 0.55,
    stiffness: 2350.0,
    ratio: 0.72,
  );
  static final SpringDescription _fabMorphSpringClose = _fabMorphSpring;
  static const Duration _openDuration = Duration(milliseconds: 1080);
  static const Duration _closeDuration = Duration(milliseconds: 1080);

  static const double _spatialLower = -0.08;
  static const double _spatialUpper = 1.22;
  static const double _fabMorphLower = -0.05;
  static const double _fabMorphUpper = 1.14;

  /// Drives hub pill width + stagger only.
  late final AnimationController _spatialController = AnimationController(
    vsync: this,
    duration: _openDuration,
    reverseDuration: _closeDuration,
    lowerBound: _spatialLower,
    upperBound: _spatialUpper,
  );

  /// Drives FAB shape/size/color independently from [_spatialController].
  late final AnimationController _fabMorphController = AnimationController(
    vsync: this,
    duration: _openDuration,
    reverseDuration: _closeDuration,
    lowerBound: _fabMorphLower,
    upperBound: _fabMorphUpper,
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

  void setOpen(bool open) {
    _setOpen(open);
  }

  @override
  void dispose() {
    _dockMenuOverlayEntry = null;
    dockActionMenuOpen.value = false;
    _spatialController.dispose();
    _fabMorphController.dispose();
    _effectsController.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    _targetOpen = open;
    if (open) {
      dockActionMenuOpen.value = true;
    }

    final double target = open ? 1.0 : 0.0;
    if ((_spatialController.value - target).abs() < 0.001 &&
        (_fabMorphController.value - target).abs() < 0.001 &&
        (_effectsController.value - target).abs() < 0.001) {
      if (!open) {
        widget.onClose();
      }
      return;
    }

    final SpringDescription spatialSpring =
        open ? _spatialSpring : _spatialSpringClose;
    final SpringDescription effectsSpring =
        open ? _effectsSpring : _effectsSpringClose;
    final SpringDescription fabMorphSpring =
        open ? _fabMorphSpring : _fabMorphSpringClose;

    final spatialFuture = _animateWithSpring(
      controller: _spatialController,
      spring: spatialSpring,
      target: target,
    );
    final fabMorphFuture = _animateWithSpring(
      controller: _fabMorphController,
      spring: fabMorphSpring,
      target: target,
    );
    final effectsFuture = _animateWithSpring(
      controller: _effectsController,
      spring: effectsSpring,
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

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color targetBackdropColor = isDarkMode
        ? Colors.black.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.68);

    final viewMetrics = MediaQueryData.fromView(View.of(context));
    final double systemBottomInset = dockLayoutBottomInset(
      viewMetrics,
      thinGestureBottom: DockGestureOverlayScope.thinGestureBottomOf(context),
    );
    const double dockHeight = 60.0;
    final double toggleBottom = appNavigationBarPrimaryButtonBottom(
      dockHeight: dockHeight + systemBottomInset,
    );
    final actions = widget.buildItems(context);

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
                  final double progress = _effectsController.value.clamp(
                    0.0,
                    1.0,
                  );
                  final double backdropOpacity = progress;
                  return Container(
                    color: Color.lerp(
                      Colors.transparent,
                      targetBackdropColor,
                      backdropOpacity,
                    ),
                  );
                },
              ),
            ),
          ),
          PositionedDirectional(
            end: _stackTrailingInset,
            bottom: toggleBottom + _fabClosedSize + _groupButtonGap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int index = 0; index < actions.length; index++) ...[
                  _FabMenuPill(
                    key: actions[index].key,
                    action: actions[index],
                    spatial: _spatialController,
                    effectsAnimation: _buildEffectsStagger(
                      actions[index],
                      _effectsController,
                    ),
                    motionKey: ValueKey(
                      'admin-hub-reveal-${actions[index].row}',
                    ),
                    onTap: !actions[index].enabled
                        ? null
                        : () {
                            final customTap = actions[index].onTap;
                            if (customTap != null) {
                              widget.onClose();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                customTap();
                              });
                              return;
                            }
                            widget.onOpenRoute(actions[index].routeName);
                          },
                  ),
                  if (index != actions.length - 1)
                    const SizedBox(height: _menuItemGap),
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
              final double progress = _m3SpatialLerpT(
                _fabMorphController.value,
              );
              final double currentButtonSize = _lerpDouble(
                _fabClosedSize,
                _fabOpenSize,
                progress,
              );
              final double anchoredBottom =
                  toggleBottom + _fabClosedSize - currentButtonSize;
              return PositionedDirectional(
                end: _menuTrailingInset,
                bottom: anchoredBottom,
                child: _MorphFabButton(
                  key: const ValueKey('admin-hub-toggle-button'),
                  fabMorphAnimation: _fabMorphController,
                  effectsAnimation: _effectsController,
                  onTap: () => _setOpen(!_targetOpen),
                  closedSize: _fabClosedSize,
                  openSize: _fabOpenSize,
                  shapeTween: _fabShapeTween,
                ),
              );
            },
          ),
        ],
      ),
    );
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
}

class _FabMenuItem {
  const _FabMenuItem({
    required this.key,
    required this.title,
    required this.icon,
    required this.routeName,
    required this.row,
    required this.staggerOrder,
    this.enabled = true,
    this.onTap,
  });

  final Key key;
  final String title;
  final IconData icon;
  final String routeName;
  final int row;
  final int staggerOrder;
  final bool enabled;
  final VoidCallback? onTap;
}
