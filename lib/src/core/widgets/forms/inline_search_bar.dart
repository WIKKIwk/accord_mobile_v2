import 'package:material_ui/material_ui.dart';

class InlineSearchBar extends StatelessWidget {
  const InlineSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.compact = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SearchBar(
      controller: controller,
      hintText: hintText,
      constraints: BoxConstraints(minHeight: compact ? 54 : 58),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: compact ? 16 : 18),
      ),
      leading: Icon(
        Icons.search_rounded,
        size: compact ? null : 26,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      elevation: const WidgetStatePropertyAll<double>(0),
      onChanged: onChanged,
    );
  }
}
