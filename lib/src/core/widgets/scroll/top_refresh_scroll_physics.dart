import 'package:flutter/widgets.dart';

/// Scroll physics with springy bouncing overscroll at both edges while keeping
/// pull-to-refresh available even on short lists.
class TopRefreshScrollPhysics extends BouncingScrollPhysics {
  const TopRefreshScrollPhysics({
    super.decelerationRate,
    super.parent,
  });

  @override
  TopRefreshScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return TopRefreshScrollPhysics(
      decelerationRate: decelerationRate,
      parent: buildParent(ancestor),
    );
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;
}
