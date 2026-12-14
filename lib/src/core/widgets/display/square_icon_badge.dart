import 'package:material_ui/material_ui.dart';

class SquareIconBadge extends StatelessWidget {
  const SquareIconBadge(this.icon, {super.key}) : _large = false;
  const SquareIconBadge.large(this.icon, {super.key}) : _large = true;

  final IconData icon;
  final bool _large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: _large ? 36 : 30,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(_large ? 9 : 8),
        ),
        child: Icon(
          icon,
          size: _large ? 18 : 16,
          color: scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
