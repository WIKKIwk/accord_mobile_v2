part of '../fab_action_menu.dart';

class _FabActionOverlayState extends State<_FabActionOverlay>
    with TickerProviderStateMixin, _FabMenuMotion {
  @override
  void initState() {
    super.initState();
    setOpen(true);
  }

  void setOpen(bool open) {
    _animateMenu(open, skipIfSettled: false, onClosed: widget.onClose);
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
    final actions = _fabMenuItems(widget.actions);
    final columns = widget.columns.clamp(1, 4).toInt();
    final menuInset =
        widget.alignEnd ? _menuTrailingInset : _stackTrailingInset;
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
              onTap: () => setOpen(false),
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
            bottom: toggleBottom + _fabClosedSize + _groupButtonGap,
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
              final anchoredBottom =
                  toggleBottom + _fabClosedSize - currentButtonSize;
              return PositionedDirectional(
                start: widget.alignEnd ? null : menuInset,
                end: widget.alignEnd ? menuInset : null,
                bottom: anchoredBottom,
                child: _MorphFabButton(
                  fabMorphAnimation: _fabMorphController,
                  effectsAnimation: _effectsController,
                  onTap: () => setOpen(!_targetOpen),
                  closedSize: _fabClosedSize,
                  openSize: _fabOpenSize,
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
