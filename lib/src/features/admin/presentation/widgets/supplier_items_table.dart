import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/display/common_widgets.dart';
import '../../../shared/models/app_models.dart';

class SupplierItemsTable extends StatelessWidget {
  const SupplierItemsTable({
    super.key,
    required this.items,
    required this.actionIcon,
    required this.emptyText,
    required this.onActionTap,
  });

  final List<SupplierItem> items;
  final IconData actionIcon;
  final String emptyText;
  final ValueChanged<SupplierItem>? onActionTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: SoftCard(
          child: Text(
            emptyText,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            const _ItemsTableHeader(),
            ...items.map(
              (item) => AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOutCubic,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(flex: 3, child: Text(item.name)),
                          Expanded(flex: 2, child: Text(item.code)),
                          SizedBox(
                            width: 44,
                            child: IconButton(
                              onPressed: onActionTap == null
                                  ? null
                                  : () => onActionTap!(item),
                              icon: Icon(actionIcon),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Theme.of(context).dividerColor),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemsTableHeader extends StatelessWidget {
  const _ItemsTableHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              context.l10n.adminText('supplier_items.item'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              context.l10n.adminText('supplier_items.code'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}
