import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/shell/app_shell.dart';
import '../../models/app_models.dart';
import 'dispatch_record_summary.dart';

class DispatchRecordList extends StatelessWidget {
  const DispatchRecordList({
    super.key,
    required this.items,
    required this.onRefresh,
    required this.onOpen,
    required this.emptyText,
    required this.showAcceptedQuantity,
    this.padding = EdgeInsets.zero,
  });

  final List<DispatchRecord> items;
  final RefreshCallback onRefresh;
  final ValueChanged<DispatchRecord> onOpen;
  final String emptyText;
  final bool showAcceptedQuantity;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Center(child: Text(emptyText));
    final theme = Theme.of(context);
    return AppRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: padding,
        children: [
          Card.filled(
            margin: EdgeInsets.zero,
            color: theme.colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, record) in items.indexed) ...[
                  if (index != 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 18,
                      endIndent: 18,
                      color: theme.dividerColor.withValues(alpha: 0.55),
                    ),
                  InkWell(
                    onTap: () => onOpen(record),
                    child: DispatchRecordSummary(
                      record: record,
                      showAcceptedQuantity: showAcceptedQuantity,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
