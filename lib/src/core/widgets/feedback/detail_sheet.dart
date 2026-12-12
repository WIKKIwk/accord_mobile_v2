import 'package:flutter/material.dart';

import 'app_sheet_handle.dart';

/// Shared scrolling surface for detail sheets with a built-in drag indicator.
class DetailSheet extends StatelessWidget {
  const DetailSheet({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewPaddingOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppSheetHandle(width: 36),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}
