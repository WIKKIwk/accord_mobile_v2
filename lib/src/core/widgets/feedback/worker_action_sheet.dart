import 'package:material_ui/material_ui.dart';

import '../../theme/app_motion.dart';

Future<T?> showWorkerActionSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: AppMotion.sheetEaseOut,
    builder: builder,
  );
}

class WorkerActionSheetBody extends StatelessWidget {
  const WorkerActionSheetBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: children,
      ),
    );
  }
}

class WorkerSheetActionButton extends StatelessWidget {
  const WorkerSheetActionButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.primary = false,
    this.style,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center);
    final leading = icon;
    if (leading == null) {
      return primary
          ? FilledButton(onPressed: onPressed, style: style, child: text)
          : OutlinedButton(onPressed: onPressed, style: style, child: text);
    }
    return primary
        ? FilledButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(leading),
            label: text,
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(leading),
            label: text,
          );
  }
}
