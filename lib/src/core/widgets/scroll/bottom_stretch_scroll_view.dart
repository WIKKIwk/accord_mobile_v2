import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Stretches a single scrollable section when dragging past its bottom edge.
class BottomStretchScrollView extends StatefulWidget {
  const BottomStretchScrollView({
    super.key,
    required this.child,
    required this.physics,
    required this.padding,
    this.onScroll,
  });

  final Widget child;
  final ScrollPhysics physics;
  final EdgeInsetsGeometry padding;
  final ValueChanged<ScrollMetrics>? onScroll;

  @override
  State<BottomStretchScrollView> createState() =>
      _BottomStretchScrollViewState();
}

class _BottomStretchScrollViewState extends State<BottomStretchScrollView> {
  double _cardStretch = 0.0;
  double _cardPull = 0.0;

  bool _handleScrollNotification(ScrollNotification notification) {
    widget.onScroll?.call(notification.metrics);
    if (notification is OverscrollNotification) {
      final isAtBottom = notification.metrics.extentAfter <= 0.0;
      if (isAtBottom &&
          notification.dragDetails != null &&
          notification.overscroll > 0) {
        _cardPull = (_cardPull + notification.overscroll).clamp(0.0, 280.0);
        final easedPull = 1.0 - math.exp(-_cardPull / 110.0);
        final nextStretch = (easedPull * 0.075).clamp(0.0, 0.075).toDouble();
        if (nextStretch != _cardStretch) {
          setState(() => _cardStretch = nextStretch);
        }
        return false;
      }
    }

    if (notification is ScrollEndNotification) {
      if (_cardStretch != 0.0 || _cardPull != 0.0) {
        setState(() {
          _cardStretch = 0.0;
          _cardPull = 0.0;
        });
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: ListView(
        physics: widget.physics,
        padding: widget.padding,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 1.0, end: 1.0 + _cardStretch),
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            builder: (context, scaleY, child) {
              return Transform.scale(
                scaleY: scaleY,
                alignment: Alignment.bottomCenter,
                child: child,
              );
            },
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
