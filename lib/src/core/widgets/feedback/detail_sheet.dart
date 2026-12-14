import 'package:material_ui/material_ui.dart';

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

/// Shared title, optional item code or description, and trailing actions.
class DetailSheetHeader extends StatelessWidget {
  const DetailSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconBackground,
    this.iconColor,
    this.trailing,
  }) : _isItem = false;

  DetailSheetHeader.item({
    super.key,
    required this.title,
    required String code,
    this.icon,
    this.iconBackground,
    this.iconColor,
    this.trailing,
  })  : subtitle =
            code.trim().isEmpty || code.trim() == title.trim() ? null : code,
        _isItem = true;

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconBackground;
  final Color? iconColor;
  final Widget? trailing;
  final bool _isItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            SizedBox.square(
              dimension: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: iconBackground ?? scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Icon(icon, color: iconColor ?? scheme.onSecondaryContainer),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  SizedBox(height: _isItem ? 2 : 4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: _isItem ? null : 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
