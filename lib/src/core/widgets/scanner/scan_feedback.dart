import 'package:material_ui/material_ui.dart';

/// Keep the progress indicator and error as direct list or column children.
List<Widget> scanFeedback(
  BuildContext context, {
  required bool busy,
  required String error,
  required Key errorKey,
}) {
  return [
    if (busy) const LinearProgressIndicator(),
    if (error.isNotEmpty)
      Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          error,
          key: errorKey,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
  ];
}
