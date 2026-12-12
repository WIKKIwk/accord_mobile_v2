part of '../fab_action_menu.dart';

/// Each menu owns its tickers. Reopening cancels any pending close callback.
mixin _FabMenuMotion<T extends StatefulWidget> on State<T>, TickerProvider {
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
  void dispose() {
    _spatialController.dispose();
    _fabMorphController.dispose();
    _effectsController.dispose();
    super.dispose();
  }

  void _animateMenu(
    bool open, {
    bool animate = true,
    bool skipIfSettled = true,
    VoidCallback? onClosed,
  }) {
    _targetOpen = open;

    final double target = open ? 1.0 : 0.0;
    if (!animate) {
      _spatialController.value = target;
      _fabMorphController.value = target;
      _effectsController.value = target;
      return;
    }
    if (skipIfSettled &&
        (_spatialController.value - target).abs() < 0.001 &&
        (_fabMorphController.value - target).abs() < 0.001 &&
        (_effectsController.value - target).abs() < 0.001) {
      if (!open) {
        onClosed?.call();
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

    if (!open && onClosed != null) {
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
        onClosed();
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
