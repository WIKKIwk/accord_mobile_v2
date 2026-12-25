import '../../../core/widgets/navigation/native_back_button.dart';
import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/feedback/list_error_card.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/presentation/widgets/dispatch_record_list.dart';
import '../../shared/models/app_models.dart';
import '../state/supplier_store.dart';
import 'widgets/supplier_dock.dart';
import 'package:material_ui/material_ui.dart';

class SupplierStatusDetailArgs {
  const SupplierStatusDetailArgs({
    required this.kind,
    required this.itemCode,
    required this.itemName,
  });

  final SupplierStatusKind kind;
  final String itemCode;
  final String itemName;
}

class SupplierStatusDetailScreen extends StatefulWidget {
  const SupplierStatusDetailScreen({super.key, required this.args});

  final SupplierStatusDetailArgs args;

  @override
  State<SupplierStatusDetailScreen> createState() =>
      _SupplierStatusDetailScreenState();
}

class _SupplierStatusDetailScreenState
    extends State<SupplierStatusDetailScreen> {
  @override
  void initState() {
    super.initState();
    SupplierStore.instance.bootstrapDetail(
      widget.args.kind,
      widget.args.itemCode,
    );
  }

  Future<void> _reload() async {
    await SupplierStore.instance.refreshDetail(
      widget.args.kind,
      widget.args.itemCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: widget.args.itemName,
      subtitle: '',
      leading: NativeBackButtonSlot(
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      bottom: const SupplierDock(activeTab: null),
      child: AnimatedBuilder(
        animation: SupplierStore.instance,
        builder: (context, _) {
          final store = SupplierStore.instance;
          if (store.loadingDetail(widget.args.kind, widget.args.itemCode) &&
              store
                  .detailItems(widget.args.kind, widget.args.itemCode)
                  .isEmpty) {
            return const Center(child: AppLoadingIndicator());
          }
          final error = store.detailError(
            widget.args.kind,
            widget.args.itemCode,
          );
          if (error != null &&
              store
                  .detailItems(widget.args.kind, widget.args.itemCode)
                  .isEmpty) {
            return ListErrorCard(error: error);
          }
          final items = store.detailItems(
            widget.args.kind,
            widget.args.itemCode,
          );
          return DispatchRecordList(
            items: items,
            onRefresh: _reload,
            emptyText: context.l10n.noSupplierReceiptsYet,
            showAcceptedQuantity: true,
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
