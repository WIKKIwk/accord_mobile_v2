part of 'raw_material_assignment_panel.dart';

class _RawMaterialAssignmentData {
  const _RawMaterialAssignmentData({
    required this.orders,
    required this.assignments,
  });

  const _RawMaterialAssignmentData.empty()
      : orders = const [],
        assignments = const [];

  final List<ProductionMapSaved> orders;
  final List<AdminRawMaterialAssignment> assignments;
}

class _MaterialGroupScopeMissingState extends StatelessWidget {
  const _MaterialGroupScopeMissingState({required this.bottomPadding});

  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          _rawMaterialAssignmentPanelGap,
          10,
          _rawMaterialAssignmentPanelGap,
          bottomPadding,
        ),
        children: [
          AppSegmentSurfaceCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.adminText(
                          'raw_material.group_missing',
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.l10n.adminText(
                          'raw_material.group_missing_message',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignmentOrderPicker extends StatelessWidget {
  const _AssignmentOrderPicker({
    required this.orders,
    required this.selectedOrderLabel,
    required this.disabled,
    required this.onPickOrder,
  });

  final List<ProductionMapSaved> orders;
  final String selectedOrderLabel;
  final bool disabled;
  final VoidCallback onPickOrder;

  @override
  Widget build(BuildContext context) {
    return OrderPickerField(
      labelText: context.l10n.adminText('raw_material.order_label'),
      valueText: selectedOrderLabel,
      emptyText: context.l10n.adminText('raw_material.not_found'),
      selectText: context.l10n.adminText('raw_material.select'),
      hasOptions: orders.isNotEmpty,
      disabled: disabled,
      onPick: onPickOrder,
    );
  }
}

class _AssignmentEditor extends StatelessWidget {
  const _AssignmentEditor({
    required this.orders,
    required this.selectedOrderLabel,
    required this.scannedBarcode,
    required this.scannedMaterial,
    required this.scannedDiagnostic,
    required this.scanLookupError,
    required this.scanLookupLoading,
    required this.saving,
    required this.unlinking,
    required this.onPickOrder,
    required this.onScan,
    required this.onSave,
    required this.onUnlink,
  });

  final List<ProductionMapSaved> orders;
  final String selectedOrderLabel;
  final String scannedBarcode;
  final AdminRawMaterialLookup? scannedMaterial;
  final AdminRawMaterialAssignmentDiagnostic? scannedDiagnostic;
  final String scanLookupError;
  final bool scanLookupLoading;
  final bool saving;
  final bool unlinking;
  final VoidCallback onPickOrder;
  final VoidCallback onScan;
  final VoidCallback onSave;
  final VoidCallback onUnlink;

  @override
  Widget build(BuildContext context) {
    return AppSegmentSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AssignmentOrderPicker(
            orders: orders,
            selectedOrderLabel: selectedOrderLabel,
            disabled: saving || scannedMaterial?.assignment != null,
            onPickOrder: onPickOrder,
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: saving ? null : onScan,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: Text(context.l10n.adminText('raw_material.qr_scan')),
          ),
          if (scannedBarcode.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _ScannedRawMaterialCard(
              barcode: scannedBarcode,
              detail: scannedMaterial,
              diagnostic: scannedDiagnostic,
              loading: scanLookupLoading,
              error: scanLookupError,
              unlinking: unlinking,
              onUnlink: onUnlink,
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: saving ||
                    scanLookupLoading ||
                    selectedOrderLabel.trim().isEmpty ||
                    scannedMaterial == null ||
                    scanLookupError.trim().isNotEmpty ||
                    scannedMaterial?.assignment != null ||
                    scannedDiagnostic?.compatible == false
                ? null
                : onSave,
            icon: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.link_rounded),
            label: Text(context.l10n.adminText('raw_material.assign')),
          ),
        ],
      ),
    );
  }
}

class _ManualListSectionTitle extends StatelessWidget {
  const _ManualListSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class _ManualCandidateListRow extends StatelessWidget {
  const _ManualCandidateListRow({
    required this.slot,
    required this.candidate,
    required this.busy,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final AdminRawMaterialAssignmentCandidate candidate;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = candidate.itemName.trim().isEmpty
        ? candidate.itemCode
        : candidate.itemName;
    final subtitle = [
      candidate.barcode.trim(),
      _formatQty(candidate.qty, candidate.uom),
      candidate.warehouse.trim(),
    ].where((item) => item.isNotEmpty).join(' • ');
    return SummaryCard(
      key: ValueKey('raw-material-candidate-${candidate.barcode}'),
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      onTap: busy ? null : onTap,
      backgroundColor: scheme.surfaceContainerLowest,
      fixedHeight: 61,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
      value: '',
      showChevron: false,
      leading: SizedBox.square(
        dimension: 30,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.inventory_2_outlined,
            size: 16,
            color: scheme.onSecondaryContainer,
          ),
        ),
      ),
      trailing: busy
          ? const AppLoadingIndicator(size: 30, glyphSize: 18)
          : Icon(Icons.add_link_rounded, color: scheme.primary),
      title: title,
      subtitle: subtitle,
      titleMaxLines: 1,
      subtitleMaxLines: 1,
      titleStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
      subtitleStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.05,
          ),
      elevation: 1,
    );
  }
}

class _ManualAssignmentListRow extends StatelessWidget {
  const _ManualAssignmentListRow({
    required this.slot,
    required this.assignment,
    required this.busy,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final AdminRawMaterialAssignment assignment;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = assignment.itemName.trim().isEmpty
        ? assignment.itemCode
        : assignment.itemName;
    final subtitle = [
      assignment.barcode.trim(),
      if (assignment.stockQty > 0)
        _formatQty(assignment.stockQty, assignment.stockUom),
      assignment.stockWarehouse.trim(),
    ].where((item) => item.isNotEmpty).join(' • ');
    return SummaryCard(
      key: ValueKey('manual-raw-material-${_assignmentKey(assignment)}'),
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      onTap: busy ? null : onTap,
      backgroundColor: scheme.surfaceContainerLowest,
      fixedHeight: 61,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
      value: '',
      showChevron: false,
      leading: SizedBox.square(
        dimension: 30,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.link_rounded,
            size: 16,
            color: scheme.onPrimaryContainer,
          ),
        ),
      ),
      trailing: busy
          ? const AppLoadingIndicator(size: 30, glyphSize: 18)
          : Icon(Icons.link_rounded, color: scheme.primary),
      title: title,
      subtitle: subtitle,
      titleMaxLines: 1,
      subtitleMaxLines: 1,
      titleStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
      subtitleStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.05,
          ),
      elevation: 1,
    );
  }
}
