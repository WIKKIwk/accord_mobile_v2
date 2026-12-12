import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/models/app_models.dart';
import 'supplier_items_table.dart';

class SupplierItemsPage extends StatefulWidget {
  const SupplierItemsPage({
    super.key,
    required this.title,
    required this.emptyText,
    required this.actionIcon,
    required this.confirmTitle,
    required this.confirmMessage,
    required this.loadItems,
    required this.onConfirmed,
  });

  final String title;
  final String emptyText;
  final IconData actionIcon;
  final String confirmTitle;
  final String Function(SupplierItem) confirmMessage;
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
      title: widget.confirmTitle,
      message: widget.confirmMessage(item),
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
    return AppShell(
      title: widget.title,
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
                actionIcon: widget.actionIcon,
                emptyText: widget.emptyText,
                onActionTap: _mutating ? null : _confirm,
              ),
      ),
    );
  }
}
