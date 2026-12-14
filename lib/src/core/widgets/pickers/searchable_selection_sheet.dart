import 'package:material_ui/material_ui.dart';

import '../feedback/app_sheet_handle.dart';
import '../feedback/dialog_title_row.dart';

/// Filters labels locally. The caller owns the selection and confirmation.
class SearchableSelectionSheet extends StatefulWidget {
  const SearchableSelectionSheet({
    super.key,
    required this.title,
    required this.searchKey,
    required this.searchHint,
    required this.emptyText,
    required this.items,
    required this.itemBuilder,
    required this.confirmButton,
    required this.heightFactor,
    required this.listBottomPadding,
  });

  final String title;
  final Key searchKey;
  final String searchHint;
  final String emptyText;
  final List<String> items;
  final Widget Function(BuildContext, String) itemBuilder;
  final Widget confirmButton;
  final double heightFactor;
  final double listBottomPadding;

  @override
  State<SearchableSelectionSheet> createState() =>
      _SearchableSelectionSheetState();
}

class _SearchableSelectionSheetState extends State<SearchableSelectionSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final visible = widget.items.where((item) {
      return _query.isEmpty || item.toLowerCase().contains(_query);
    }).toList(growable: false);
    return FractionallySizedBox(
      heightFactor: widget.heightFactor,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            const SizedBox(height: 10),
            const AppSheetHandle(width: 42, centered: false),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 8),
              child: DialogTitleRow(
                title: widget.title,
                onClose: () => Navigator.of(context).pop(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: widget.searchKey,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: visible.isEmpty
                  ? Center(child: Text(widget.emptyText))
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                          12, 0, 12, widget.listBottomPadding),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) =>
                          widget.itemBuilder(context, visible[index]),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child:
                  SizedBox(width: double.infinity, child: widget.confirmButton),
            ),
          ],
        ),
      ),
    );
  }
}
