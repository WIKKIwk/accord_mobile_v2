import '../../../core/widgets/navigation/native_back_button.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/widgets/display/grouped_info_row.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import '../state/supplier_store.dart';
import 'widgets/supplier_dock.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/localization/urdu_aware_text.dart';

class SupplierConfirmArgs {
  const SupplierConfirmArgs({required this.item, required this.qty});

  final SupplierItem item;
  final double qty;
}

class SupplierConfirmScreen extends StatefulWidget {
  const SupplierConfirmScreen({
    super.key,
    required this.args,
    this.submitDispatch,
  });

  final SupplierConfirmArgs args;
  final Future<DispatchRecord> Function(SupplierConfirmArgs args)?
      submitDispatch;

  @override
  State<SupplierConfirmScreen> createState() => _SupplierConfirmScreenState();
}

class _SupplierConfirmScreenState extends State<SupplierConfirmScreen> {
  bool _submitting = false;

  Future<void> _handleSubmit() async {
    if (_submitting) {
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final submitDispatch = widget.submitDispatch ??
          (args) => MobileApi.instance.createDispatch(
                itemCode: args.item.code,
                qty: args.qty,
              );
      final DispatchRecord record = await submitDispatch(widget.args);
      SupplierStore.instance.recordCreatedPending();
      if (!mounted) {
        return;
      }
      await Navigator.of(
        context,
      ).pushNamed(AppRoutes.supplierSuccess, arguments: record);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
          SnackBar(content: UrduAwareText('Jo‘natish saqlanmadi: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final scheme = theme.colorScheme;
    final detailRows = <({String label, String value})>[
      (label: 'Mahsulot', value: widget.args.item.code),
      (label: 'Nomi', value: widget.args.item.name),
      (
        label: 'Miqdor',
        value: '${widget.args.qty.toStringAsFixed(2)} ${widget.args.item.uom}',
      ),
      if (widget.args.item.warehouse.trim().isNotEmpty)
        (label: 'Ombor', value: widget.args.item.warehouse),
    ];
    return AppShell(
      leading: NativeBackButtonSlot(
        onPressed: _submitting ? () {} : () => Navigator.of(context).maybePop(),
      ),
      title: 'Tasdiqlash',
      subtitle: '',
      contentPadding: const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0),
      bottom: AbsorbPointer(
        absorbing: _submitting,
        child: const SupplierDock(activeTab: null, centerActive: true),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          Card.filled(
            margin: EdgeInsets.zero,
            color: scheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.args.item.name, style: textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    widget.args.item.code,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card.filled(
                    margin: EdgeInsets.zero,
                    color: scheme.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        for (int index = 0;
                            index < detailRows.length;
                            index++) ...[
                          GroupedInfoRow(
                            label: detailRows[index].label,
                            value: detailRows[index].value,
                            isFirst: index == 0,
                            isLast: index == detailRows.length - 1,
                          ),
                          if (index != detailRows.length - 1)
                            Divider(
                              height: 1,
                              thickness: 1,
                              indent: 16,
                              endIndent: 16,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.55,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting ? null : _handleSubmit,
                      child: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                              ),
                            )
                          : const UrduAwareText('Ha, jo‘natishni saqlash'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const UrduAwareText('Orqaga qaytish'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
