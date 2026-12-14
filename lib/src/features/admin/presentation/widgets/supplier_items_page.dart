import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/models/app_models.dart';
import 'supplier_items_table.dart';

class SupplierItemsPage extends StatefulWidget {
  const SupplierItemsPage.available({
    super.key,
    required this.loadItems,
    required Future<void> Function(SupplierItem) onAssign,
  })  : _assigning = true,
        onConfirmed = onAssign;

  const SupplierItemsPage.assigned({
    super.key,
    required this.loadItems,
    required Future<void> Function(SupplierItem) onRemove,
  })  : _assigning = false,
        onConfirmed = onRemove;

  final bool _assigning;
  final Future<List<SupplierItem>> Function() loadItems;
  final Future<void> Function(SupplierItem) onConfirmed;

  @override
  State<SupplierItemsPage> createState() => _SupplierItemsPageState();
}

class _SupplierItemsPageState extends State<SupplierItemsPage> {
  bool _loading = true;
  bool _mutating = false;
  List<SupplierItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.loadItems();
      if (mounted) _items = items;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm(SupplierItem item) async {
    final l10n = context.l10n;
    final confirm = await showM3ConfirmDialog(
      context: context,
      title: l10n.adminText(
        widget._assigning
            ? 'supplier_items.add_title'
            : 'supplier_items.remove_title',
      ),
      message: l10n.adminText(
        widget._assigning
            ? 'supplier_items.add_message'
            : 'supplier_items.remove_message',
        values: {'item': item.name},
      ),
      cancelLabel: l10n.adminText('bulk_move.no'),
      confirmLabel: l10n.adminText('bulk_move.yes'),
    );
    if (!mounted || confirm != true || _mutating) return;

    setState(() => _mutating = true);
    try {
      await widget.onConfirmed(item);
      if (!mounted) return;
      _items = _items.where((current) => current.code != item.code).toList();
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppShell(
      title: l10n.adminText(
        widget._assigning
            ? 'supplier_items.add_title'
            : 'supplier_items.view_title',
      ),
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      bottom: const ManagementDock(activeTab: ManagementDockTab.user),
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: _loading
            ? const Center(child: AppLoadingIndicator())
            : SupplierItemsTable(
                items: _items,
                actionIcon: widget._assigning
                    ? Icons.add_rounded
                    : Icons.remove_rounded,
                emptyText: l10n.adminText(
                  widget._assigning
                      ? 'supplier_items.empty_available'
                      : 'supplier_items.empty_assigned',
                ),
                onActionTap: _mutating ? null : _confirm,
              ),
      ),
    );
  }
}
