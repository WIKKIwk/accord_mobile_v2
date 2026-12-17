import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../../theme/app_motion.dart';

const workerOrderDetailSheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

Future<T?> showWorkerOrderDetailSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    showDragHandle: false,
    shape: workerOrderDetailSheetShape,
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: AppMotion.sheetEaseOut,
    builder: builder,
  );
}

class WorkerOrderDetailViewport extends StatelessWidget {
  const WorkerOrderDetailViewport({
    super.key,
    this.surfaceKey,
    required this.builder,
  });

  static const heightFraction = 0.86;
  static const listPadding = EdgeInsets.fromLTRB(4, 4, 4, 24);

  final Key? surfaceKey;
  final ScrollableWidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: heightFraction,
      minChildSize: heightFraction,
      maxChildSize: heightFraction,
      builder: (context, controller) => ColoredBox(
        key: surfaceKey,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: builder(context, controller),
      ),
    );
  }
}

class WorkerOrderDetailList extends StatelessWidget {
  const WorkerOrderDetailList({
    super.key,
    required this.children,
    this.respectKeyboard = false,
  });

  final List<Widget> children;
  final bool respectKeyboard;

  @override
  Widget build(BuildContext context) {
    final padding = WorkerOrderDetailViewport.listPadding;
    return WorkerOrderDetailViewport(
      builder: (context, _) => ListView(
        // The viewport has a fixed height. Let the list handle vertical drags.
        primary: false,
        keyboardDismissBehavior: respectKeyboard
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : ScrollViewKeyboardDismissBehavior.manual,
        padding: respectKeyboard
            ? padding.copyWith(
                bottom:
                    padding.bottom + MediaQuery.viewInsetsOf(context).bottom,
              )
            : padding,
        children: children,
      ),
    );
  }
}

class WorkerOrderDetailCard extends StatelessWidget {
  const WorkerOrderDetailCard({
    super.key,
    this.padding = const EdgeInsets.all(14),
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 2,
      shadowColor: scheme.shadow.withValues(alpha: 0.16),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class WorkerOrderDetailHeader extends StatelessWidget {
  const WorkerOrderDetailHeader(
      {super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 14, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null)
                  Text(subtitle!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      )),
                Text(title,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          WorkerOrderDetailCloseButton(
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class WorkerOrderDetailCloseButton extends StatelessWidget {
  const WorkerOrderDetailCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: context.l10n.productionText('worker.action.close'),
      onPressed: onPressed,
      icon: const Icon(Icons.close_rounded),
    );
  }
}

const workerOrderActionStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size.fromHeight(58)),
  padding: WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: 10, vertical: 16),
  ),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(28))),
  ),
);

class WorkerOrderActionRow extends StatelessWidget {
  const WorkerOrderActionRow({super.key, this.first, this.second});

  final Widget? first, second;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (first != null) Expanded(child: first!),
        if (first != null && second != null) const SizedBox(width: 10),
        if (second != null) Expanded(child: second!),
      ],
    );
  }
}

Widget workerRollActions(
  BuildContext context, {
  bool workerMode = true,
  bool showPause = true,
  bool showComplete = true,
  String? pauseLabel,
  required VoidCallback? onPause,
  required VoidCallback? onComplete,
}) =>
    WorkerOrderActionRow(
      first: showPause
          ? OutlinedButton(
              onPressed: onPause,
              style: workerMode
                  ? workerOrderActionStyle
                  : OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
              child: Text(pauseLabel ??
                  context.l10n.productionText('worker.action.detach_roll')),
            )
          : null,
      second: showComplete
          ? FilledButton(
              onPressed: onComplete,
              style: workerMode
                  ? workerOrderActionStyle
                  : FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
              child: Text(context.l10n.productionText(
                'worker.action.complete',
              )),
            )
          : null,
    );

Widget workerResumeAction(BuildContext context,
        {required VoidCallback? onResume}) =>
    FilledButton.icon(
      onPressed: onResume,
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text(
        context.l10n.productionText('worker.action.resume'),
      ),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
