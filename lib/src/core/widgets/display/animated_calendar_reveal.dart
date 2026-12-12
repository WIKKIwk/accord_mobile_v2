import 'package:flutter/material.dart';

class AnimatedCalendarReveal extends StatelessWidget {
  const AnimatedCalendarReveal(
      {super.key, required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedAlign(
        alignment: Alignment.topCenter,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        heightFactor: open ? 1 : 0,
        child: IgnorePointer(
          ignoring: !open,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            opacity: open ? 1 : 0,
            child: child,
          ),
        ),
      ),
    );
  }
}
