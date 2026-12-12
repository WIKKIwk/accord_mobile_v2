part of '../fab_action_menu.dart';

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

class _FabActionMenuState extends State<FabActionMenu>
    with TickerProviderStateMixin, _FabMenuMotion {
  @override
  void initState() {
    super.initState();
    _animateMenu(widget.open, animate: false);
  }

  @override
  void didUpdateWidget(covariant FabActionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) {
      _animateMenu(widget.open);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = _fabMenuItems(widget.actions);
    final columns = widget.columns.clamp(1, 4).toInt();
    final rowCount = (actions.length / columns).ceil();
    final menuHeight = rowCount * _fabMenuItemHeight +
        math.max(0, rowCount - 1) * _menuItemGap;
    final hostWidth = _menuWidth(context, actions, columns);
    final hostHeight = menuHeight + _groupButtonGap + _fabClosedSize;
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
            bottom: _fabClosedSize + _groupButtonGap,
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
                      height: _menuItemGap,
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
                _fabClosedSize,
                _fabOpenSize,
                progress,
              );
              final buttonScale = _targetOpen ? _fabSpringScale(progress) : 1.0;
              final anchoredBottom = _fabClosedSize - currentButtonSize;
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
                      _animateMenu(!_targetOpen);
                      widget.onToggle();
                    },
                    closedSize: _fabClosedSize,
                    openSize: _fabOpenSize,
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
    return math.max(width, _fabClosedSize);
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
