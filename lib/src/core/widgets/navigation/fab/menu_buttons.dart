part of '../fab_action_menu.dart';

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

List<_FabMenuItem> _fabMenuItems(
  List<FabMenuAction> actions, {
  String keyPrefix = 'admin-fab-menu',
}) {
  final n = actions.length;
  return [
    for (var i = 0; i < actions.length; i++)
      _FabMenuItem(
        key: ValueKey('$keyPrefix-${actions[i].title}'),
        title: actions[i].title,
        icon: actions[i].icon,
        routeName: '',
        row: i,
        staggerOrder: n - 1 - i,
        enabled: actions[i].enabled,
        onTap: actions[i].onTap,
      ),
  ];
}

class _FabMenuPill extends StatelessWidget {
  const _FabMenuPill({
    super.key,
    required this.action,
    required this.spatial,
    required this.effectsAnimation,
    this.targetWidth,
    this.motionKey,
    required this.onTap,
    this.overflowAlignment = AlignmentDirectional.centerEnd,
  });

  final _FabMenuItem action;
  final double? targetWidth;
  final Animation<double> spatial;
  final Animation<double> effectsAnimation;
  final Key? motionKey;
  final VoidCallback? onTap;
  final AlignmentGeometry overflowAlignment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textDirection = Directionality.of(context);
    final foreground =
        action.enabled ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    final background =
        action.enabled ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    final TextStyle titleStyle = theme.textTheme.titleMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ) ??
        TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: foreground,
          fontWeight: FontWeight.w500,
        );
    final titlePainter = TextPainter(
      text: TextSpan(text: action.title, style: titleStyle),
      textDirection: textDirection,
      maxLines: 1,
    )..layout();
    final resolvedTargetWidth = targetWidth ??
        math.max(
          _fabMenuItemHeight,
          _fabActionPaddingStart +
              24 +
              _fabActionIconGap +
              titlePainter.width +
              _fabActionPaddingEnd,
        );

    return AnimatedBuilder(
      animation: Listenable.merge([spatial, effectsAnimation]),
      builder: (context, _) {
        final double widthT = _hubStaggerSpatialT(
          spatial.value,
          action.staggerOrder,
        );
        final double opacity = effectsAnimation.value.clamp(0.0, 1.0);
        final double scale = _fabSpringScale(widthT);
        final double currentWidth = _lerpDouble(
          _fabMenuItemHeight,
          resolvedTargetWidth,
          widthT,
        );

        return IgnorePointer(
          ignoring: opacity <= 0.001,
          child: ExcludeSemantics(
            excluding: opacity <= 0.001,
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(
                alignment: overflowAlignment,
                scale: scale,
                child: SizedBox(
                  key: motionKey,
                  width: currentWidth,
                  height: _fabMenuItemHeight,
                  child: Semantics(
                    button: true,
                    label: action.title,
                    child: Material(
                      color: background,
                      elevation: 0,
                      surfaceTintColor: Colors.transparent,
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onTap,
                        child: OverflowBox(
                          alignment: overflowAlignment,
                          minWidth: resolvedTargetWidth,
                          maxWidth: resolvedTargetWidth,
                          child: SizedBox(
                            width: resolvedTargetWidth,
                            height: _fabMenuItemHeight,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: _fabActionPaddingStart,
                                end: _fabActionPaddingEnd,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    action.icon,
                                    size: 24,
                                    color: foreground,
                                  ),
                                  const SizedBox(width: _fabActionIconGap),
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: Text(
                                      action.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: titleStyle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

double _fabSpringScale(double t) {
  final clamped = t.clamp(0.0, 1.14);
  if (clamped <= 1.0) {
    return _lerpDouble(0.86, 1.0, clamped);
  }
  return 1.0 + ((clamped - 1.0) * 0.18);
}

class _MorphFabButton extends StatelessWidget {
  const _MorphFabButton({
    super.key,
    required this.fabMorphAnimation,
    required this.effectsAnimation,
    required this.onTap,
    required this.closedSize,
    required this.openSize,
    required this.shapeTween,
    this.closedLabel,
    this.openLabel,
    this.closedIcon = Icons.add_rounded,
    this.openIcon = Icons.close_rounded,
  });

  final Animation<double> fabMorphAnimation;
  final Animation<double> effectsAnimation;
  final VoidCallback onTap;
  final double closedSize;
  final double openSize;
  final ShapeBorderTween shapeTween;
  final String? closedLabel;
  final String? openLabel;
  final IconData closedIcon;
  final IconData openIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AnimatedBuilder(
      animation: Listenable.merge([fabMorphAnimation, effectsAnimation]),
      builder: (context, child) {
        final double v = fabMorphAnimation.value;
        final double morphT = _m3SpatialLerpT(v);
        final double iconT = effectsAnimation.value.clamp(0.0, 1.0);
        final double stableT = v.clamp(0.0, 1.0);
        final double colorT = stableT;
        final double shapeT = morphT.clamp(0.0, 1.0);
        final double buttonSize = _lerpDouble(closedSize, openSize, morphT);
        final ShapeBorder shape = shapeTween.lerp(shapeT)!;
        final Color containerColor = Color.lerp(
          scheme.primaryContainer,
          scheme.primary,
          colorT,
        )!;
        final Color foregroundColor = Color.lerp(
          scheme.onPrimaryContainer,
          scheme.onPrimary,
          colorT,
        )!;
        const double iconSize = 24.0;

        return Semantics(
          button: true,
          label: iconT >= 0.5
              ? openLabel ?? context.l10n.closeAction
              : closedLabel ?? context.l10n.createHubTitle,
          child: SizedBox(
            width: buttonSize,
            height: buttonSize,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: shape,
                shadows: [
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: 0.18),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: containerColor,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: shape,
                  onTap: onTap,
                  child: SizedBox.expand(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: 1 - iconT,
                          child: Icon(
                            closedIcon,
                            size: iconSize,
                            color: foregroundColor,
                          ),
                        ),
                        Opacity(
                          opacity: iconT,
                          child: Icon(
                            openIcon,
                            size: iconSize,
                            color: foregroundColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

double _lerpDouble(double begin, double end, double t) =>
    begin + ((end - begin) * t);

double _m3SpatialLerpT(double v) => v.clamp(-0.06, 1.18);

double _hubStaggerSpatialT(double v, int staggerOrder) {
  final double start = (staggerOrder * 0.20).clamp(0.0, 0.76);
  final double end = (start + 0.56).clamp(0.0, 1.0);
  if (v <= start) {
    return 0.0;
  }
  final double span = end - start;
  if (span <= 0) {
    return 1.0;
  }
  const double growFraction = 0.86;
  final double spanGrow = span * growFraction;
  final double spanBounce = span - spanGrow;
  if (v < start + spanGrow) {
    final double linearT = ((v - start) / spanGrow).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(linearT);
  }
  if (v <= end && spanBounce > 1e-6) {
    final double u = ((v - start - spanGrow) / spanBounce).clamp(0.0, 1.0);
    const double peak = 0.055;
    return 1.0 + peak * math.sin(math.pi * u);
  }
  return 1.0;
}
