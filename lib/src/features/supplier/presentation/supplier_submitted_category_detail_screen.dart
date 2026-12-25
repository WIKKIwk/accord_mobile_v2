import '../../../core/widgets/navigation/native_back_button.dart';
import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/feedback/list_error_card.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/presentation/widgets/dispatch_record_list.dart';
import '../../shared/models/app_models.dart';
import '../state/supplier_store.dart';
import 'widgets/supplier_dock.dart';
import 'package:material_ui/material_ui.dart';

enum SupplierSubmittedCategory {
  pendingDispatches,
  pendingUnannounced,
  acceptedByWerka,
  approvedUnannounced,
}

class SupplierSubmittedCategoryArgs {
  const SupplierSubmittedCategoryArgs({required this.category});

  final SupplierSubmittedCategory category;
}

class SupplierSubmittedCategoryDetailScreen extends StatefulWidget {
  const SupplierSubmittedCategoryDetailScreen({super.key, required this.args});

  final SupplierSubmittedCategoryArgs args;

  @override
  State<SupplierSubmittedCategoryDetailScreen> createState() =>
      _SupplierSubmittedCategoryDetailScreenState();
}

class _SupplierSubmittedCategoryDetailScreenState
    extends State<SupplierSubmittedCategoryDetailScreen> {
  bool _isApprovedUnannounced(DispatchRecord item) {
    final note = item.note.trim().toLowerCase();
    return item.eventType == 'werka_unannounced_approved' ||
        note.startsWith('aytilmagan mahsulot tasdiqlandi') ||
        note.startsWith('unannounced item approved');
  }

  @override
  void initState() {
    super.initState();
    SupplierStore.instance.bootstrapHistory();
  }

  Future<void> _reload() async {
    await SupplierStore.instance.refreshHistory();
  }

  String get _title {
    switch (widget.args.category) {
      case SupplierSubmittedCategory.pendingDispatches:
        return context.l10n.supplierPendingDispatchesTitle;
      case SupplierSubmittedCategory.pendingUnannounced:
        return context.l10n.supplierPendingUnannouncedTitle;
      case SupplierSubmittedCategory.acceptedByWerka:
        return context.l10n.supplierAcceptedByWerkaTitle;
      case SupplierSubmittedCategory.approvedUnannounced:
        return context.l10n.supplierAcceptedUnannouncedTitle;
    }
  }

  List<DispatchRecord> _items() {
    switch (widget.args.category) {
      case SupplierSubmittedCategory.pendingDispatches:
        return SupplierStore.instance.historyItems
            .where(
              (item) =>
                  (item.status == DispatchStatus.pending ||
                      item.status == DispatchStatus.draft) &&
                  item.eventType != 'werka_unannounced_pending',
            )
            .toList();
      case SupplierSubmittedCategory.pendingUnannounced:
        return SupplierStore.instance.historyItems
            .where(
              (item) =>
                  (item.status == DispatchStatus.pending ||
                      item.status == DispatchStatus.draft) &&
                  item.eventType == 'werka_unannounced_pending',
            )
            .toList();
      case SupplierSubmittedCategory.acceptedByWerka:
        final all = SupplierStore.instance.historyItems.where(
          (item) => item.status == DispatchStatus.accepted,
        );
        return all.where((item) => !_isApprovedUnannounced(item)).toList();
      case SupplierSubmittedCategory.approvedUnannounced:
        final all = SupplierStore.instance.historyItems.where(
          (item) => item.status == DispatchStatus.accepted,
        );
        return all.where(_isApprovedUnannounced).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: _title,
      subtitle: '',
      contentPadding: const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0),
      leading: NativeBackButtonSlot(
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      bottom: const SupplierDock(activeTab: null),
      child: AnimatedBuilder(
        animation: SupplierStore.instance,
        builder: (context, _) {
          final store = SupplierStore.instance;
          final items = _items();
          if (store.loadingHistory && !store.loadedHistory) {
            return const Center(child: CircularProgressIndicator());
          }
          if (store.historyError != null && !store.loadedHistory) {
            return ListErrorCard(error: store.historyError!);
          }
          return DispatchRecordList(
            items: items,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            onRefresh: _reload,
            emptyText: context.l10n.noRecordsYet,
            showAcceptedQuantity: false,
            onOpen: (record) => Navigator.of(context).pushNamed(
              AppRoutes.notificationDetail,
              arguments: record.id,
            ),
          );
        },
      ),
    );
  }
}
