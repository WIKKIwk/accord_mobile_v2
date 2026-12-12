part of '../fab_action_menu.dart';

class _DockActionOverlayState extends State<_DockActionOverlay>
    with TickerProviderStateMixin, _FabMenuMotion {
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
    super.dispose();
  }

  void _setOpen(bool open) {
    if (open) {
      dockActionMenuOpen.value = true;
    }
    _animateMenu(open, onClosed: widget.onClose);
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
}
