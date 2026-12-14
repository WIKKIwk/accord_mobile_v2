import 'package:material_ui/material_ui.dart';

/// A playback timeline. [value], [max] and [onChanged] use the same time unit.
class AudioProgressBar extends StatefulWidget {
  const AudioProgressBar({
    super.key,
    required this.value,
    required this.max,
    this.onChanged,
    this.compact = false,
  });

  final double value;
  final double max;
  final ValueChanged<double>? onChanged;
  final bool compact;

  double get _fraction => max > 0 ? (value / max).clamp(0.0, 1.0) : 0;

  @override
  State<AudioProgressBar> createState() => _AudioProgressBarState();
}

class _AudioProgressBarState extends State<AudioProgressBar>
    with SingleTickerProviderStateMixin {
  late final _progress =
      AnimationController(vsync: this, value: widget._fraction);
  double? _dragFraction;

  @override
  void didUpdateWidget(AudioProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onChanged == null || widget.max <= 0) _dragFraction = null;
    final target = widget._fraction;
    if (target == oldWidget._fraction) return;
    final shortStep = (target - _progress.value).abs() < 0.05;
    _progress.animateTo(
      target,
      duration: Duration(milliseconds: shortStep ? 150 : 250),
      curve: Curves.linearToEaseOut,
    );
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = widget.compact;
    final track = compact ? 3.0 : 4.0;
    final seek = widget.max > 0 ? widget.onChanged : null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dragging = _dragFraction != null;
    final diameter = (compact ? 8.0 : 10.0) + (dragging ? 4 : 0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        double fraction(Offset point) {
          if (width <= 0) return 0;
          final x = (point.dx / width).clamp(0.0, 1.0);
          return rtl ? 1 - x : x;
        }

        void drag(Offset point) =>
            setState(() => _dragFraction = fraction(point));
        void cancel() {
          if (_dragFraction != null) setState(() => _dragFraction = null);
        }

        // A cancelled pointer can also end a drag that already won the arena.
        return Listener(
          onPointerCancel: (_) => cancel(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: seek == null
                ? null
                : (event) => seek(fraction(event.localPosition) * widget.max),
            onHorizontalDragStart:
                seek == null ? null : (event) => drag(event.localPosition),
            onHorizontalDragUpdate:
                seek == null ? null : (event) => drag(event.localPosition),
            onHorizontalDragEnd: seek == null
                ? null
                : (_) {
                    final target = _dragFraction;
                    cancel();
                    if (target != null) seek(target * widget.max);
                  },
            onHorizontalDragCancel: seek == null ? null : cancel,
            child: SizedBox(
              height: compact ? 24 : 32,
              width: width,
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, _) {
                  final value = _dragFraction ?? _progress.value;
                  return Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [
                      Container(
                        height: track,
                        decoration: BoxDecoration(
                          color: scheme.onSurfaceVariant
                              .withValues(alpha: compact ? 0.15 : 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Container(
                        height: track,
                        width: value * width,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional(2 * value - 1, 0),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          curve: Curves.easeOutCubic,
                          width: diameter,
                          height: diameter,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: scheme.primary
                                    .withValues(alpha: compact ? 0.35 : 0.3),
                                blurRadius:
                                    (compact ? 3.0 : 4.0) * (dragging ? 2 : 1),
                                spreadRadius: dragging ? (compact ? 1 : 2) : 0,
                                offset:
                                    compact ? const Offset(0, 1) : Offset.zero,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
