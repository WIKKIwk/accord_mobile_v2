part of 'opening_wip_screen.dart';

const int _openingWipListFetchLimit = 500;

class _OpeningWipListTab extends StatefulWidget {
  const _OpeningWipListTab({
    required this.orders,
    required this.apparatusCatalog,
    required this.refreshToken,
    this.progressDriverUrlPicker,
  });
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final int refreshToken;
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;

  @override
  State<_OpeningWipListTab> createState() => _OpeningWipListTabState();
}

class _OpeningWipListTabState extends State<_OpeningWipListTab> {
  late Future<List<AdminOpeningWipRecord>> _future;
  String _apparatusFilter = '';
  bool _apparatusFilterExpanded = false;
  String _deletingBatchId = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant _OpeningWipListTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      unawaited(_reload());
    }
  }

  Future<List<AdminOpeningWipRecord>> _load() {
    return MobileApi.instance.adminOpeningWipRecords(
      status: 'all',
      limit: _openingWipListFetchLimit,
    );
  }

  Future<void> _reload() async {
    final nextFuture = _load();
    setState(() {
      _future = nextFuture;
    });
    await nextFuture;
  }

  void _setApparatusFilter(String value) {
    final next = value.trim();
    if (_apparatusFilter == next) {
      setState(() => _apparatusFilterExpanded = false);
      return;
    }
    setState(() {
      _apparatusFilter = next;
      _apparatusFilterExpanded = false;
    });
  }

  Future<String?> _reprintBatch(AdminOpeningWipBatch batch) async {
    final printer = await pickProgressPrinter(
      context,
      driverUrlPicker: widget.progressDriverUrlPicker,
    );
    if (!mounted || printer == null) {
      throw const RpsQrReprintCancelled();
    }
    await printOpeningWipBatch(batch: batch, printer: printer);
    return null;
  }

  Future<void> _showBatchDetails(OpeningWipBatchEntry entry) async {
    final batch = entry.batch;
    final record = entry.record;
    final payload = batch.qrPayload.trim();
    if (payload.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.adminText(
              'production.opening_wip.reprint_qr_missing',
            ),
          ),
        ),
      );
      return;
    }
    final sourceId = openingWipSourceApparatus(record);
    final source = canonicalApparatusDisplayLabel(
      sourceId,
      widget.apparatusCatalog,
    );
    final locationId = _firstNonEmpty([
      record.intake.currentLocation,
      record.intake.resumeApparatus,
      sourceId,
    ]);
    final location = canonicalApparatusDisplayLabel(
      locationId,
      widget.apparatusCatalog,
    );
    final order = openingWipOrderForId(widget.orders, batch.orderId);
    final createdAt = formatUnixSecondsLocalDateTime(batch.createdAtUnix);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RpsQrReprintSheet(
        title: sheetContext.l10n.adminText(
          'production.opening_wip.details_title',
        ),
        payload: payload,
        itemName: _openingWipBatchTitle(batch),
        previewKey: ValueKey('opening-wip-preview-${batch.batchId}'),
        reprintButtonKey: ValueKey('opening-wip-reprint-${batch.batchId}'),
        details: [
          RpsQrDetail(
            sheetContext.l10n.adminText('production.opening_wip.order'),
            _openingWipOrderLabel(order, batch.orderId),
          ),
          RpsQrDetail(
            sheetContext.l10n.adminText(
              'production.opening_wip.batch_id',
            ),
            batch.batchId,
          ),
          RpsQrDetail(
            sheetContext.l10n.adminText('wip.quantity'),
            _openingWipQuantityText(batch),
          ),
          if (batch.bobinaKg != null)
            RpsQrDetail(
              sheetContext.l10n.adminText(
                'production.opening_wip.bobina_kg',
              ),
              formatQuantityWithUnit(
                batch.bobinaKg!,
                'kg',
                trimTrailingZeros: true,
              ),
            ),
          if (batch.diameter != null)
            RpsQrDetail(
              sheetContext.l10n.adminText(
                'production.opening_wip.diameter',
              ),
              formatQuantityWithUnit(
                batch.diameter!,
                'mm',
                trimTrailingZeros: true,
              ),
            ),
          RpsQrDetail(
            sheetContext.l10n.adminText(
              'production.opening_wip.source_apparatus',
            ),
            _openingWipDash(source),
          ),
          RpsQrDetail(
            sheetContext.l10n.adminText('wip.current_location'),
            _openingWipDash(location),
          ),
          RpsQrDetail(
            sheetContext.l10n.adminText(
              'production.opening_wip.quantity_basis',
            ),
            _openingWipQuantityBasisText(
              sheetContext,
              batch.quantityBasis,
            ),
          ),
          RpsQrDetail(
            sheetContext.l10n.adminText('wip.product_status'),
            _openingWipStatusLabel(sheetContext, batch.wipStatus),
          ),
          if (createdAt.isNotEmpty)
            RpsQrDetail(
              sheetContext.l10n.adminText('wip.created_at'),
              createdAt,
            ),
          if (record.intake.note.trim().isNotEmpty)
            RpsQrDetail(
              sheetContext.l10n.adminText('production.opening_wip.note'),
              record.intake.note.trim(),
            ),
        ],
        onReprint: () => _reprintBatch(batch),
        errorMessage: (error) => _openingWipReprintError(
          sheetContext,
          error,
        ),
        successMessage: sheetContext.l10n.adminText(
          'production.opening_wip.reprint_success',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(OpeningWipBatchEntry entry) async {
    final batch = entry.batch;
    if (_deletingBatchId.isNotEmpty) return;
    final canDelete = openingWipBatchCanDelete(batch);
    final confirmed = await showM3ConfirmDialog(
      context: context,
      title: context.l10n.adminText('wip.delete.title'),
      message: context.l10n.adminText(
        canDelete ? 'wip.delete.message' : 'wip.delete.locked',
      ),
      cancelLabel: context.l10n.adminText('wip.delete.cancel'),
      confirmLabel: context.l10n.adminText('wip.delete.confirm'),
      destructive: true,
      blurBackground: true,
      verticalActions: true,
      confirmButtonKey: const ValueKey('opening-wip-delete-confirm'),
      cancelButtonKey: const ValueKey('opening-wip-delete-cancel'),
    );
    if (!mounted || confirmed != true) return;
    if (!canDelete) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.adminText('wip.delete.locked')),
        ),
      );
      return;
    }
    setState(() => _deletingBatchId = batch.batchId);
    try {
      await MobileApi.instance.adminDeleteOpeningWipBatch(
        batchId: batch.batchId,
      );
      if (!mounted) return;
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.adminText('wip.delete.success')),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is MobileApiException
          ? error.message
          : context.l10n.adminText('wip.delete.failed');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _deletingBatchId = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: FutureBuilder<List<AdminOpeningWipRecord>>(
        future: _future,
        builder: (context, snapshot) {
          final records = activeOpeningWipRecords(
            snapshot.data ?? const <AdminOpeningWipRecord>[],
          );
          final options = openingWipApparatusOptions(records);
          final selected =
              options.contains(_apparatusFilter) ? _apparatusFilter : '';
          return Column(
            children: [
              _OpeningWipApparatusFilterBar(
                selectedApparatus: selected,
                apparatusIds: options,
                apparatusCatalog: widget.apparatusCatalog,
                expanded: _apparatusFilterExpanded,
                onToggle: () {
                  setState(() {
                    _apparatusFilterExpanded = !_apparatusFilterExpanded;
                  });
                },
                onChanged: _setApparatusFilter,
              ),
              Expanded(
                child: _buildOpeningWipListContent(
                  context: context,
                  snapshot: snapshot,
                  records: records,
                  selectedApparatus: selected,
                  orders: widget.orders,
                  apparatusCatalog: widget.apparatusCatalog,
                  bottomPadding: bottomPadding,
                  onRefresh: _reload,
                  onTap: _showBatchDetails,
                  onLongPress: _confirmDelete,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OpeningWipApparatusFilterBar extends StatelessWidget {
  const _OpeningWipApparatusFilterBar({
    required this.selectedApparatus,
    required this.apparatusIds,
    required this.apparatusCatalog,
    required this.expanded,
    required this.onToggle,
    required this.onChanged,
  });
  final String selectedApparatus;
  final List<String> apparatusIds;
  final List<AdminApparatus> apparatusCatalog;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return ExpandableFilterChip<String>(
      chipKey: const ValueKey('opening-wip-apparatus-filter-chip'),
      label: context.l10n.adminText('wip.apparatus'),
      emptyLabel: context.l10n.adminText('wip.all_apparatus'),
      icon: Icons.precision_manufacturing_outlined,
      selectedValue: selectedApparatus,
      expanded: expanded,
      onToggle: onToggle,
      onSelect: onChanged,
      optionKeyPrefix: 'opening-wip-apparatus-option-chip',
      options: [
        FilterChipOption(
          value: '',
          label: context.l10n.adminText('wip.all_apparatus'),
          key: const ValueKey('opening-wip-apparatus-option-chip-all'),
        ),
        for (final id in apparatusIds)
          FilterChipOption(
            value: id,
            label: canonicalApparatusDisplayLabel(id, apparatusCatalog),
            key: ValueKey('opening-wip-apparatus-option-chip-$id'),
          ),
      ],
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
    );
  }
}

Widget _buildOpeningWipListContent({
  required BuildContext context,
  required AsyncSnapshot<List<AdminOpeningWipRecord>> snapshot,
  required List<AdminOpeningWipRecord> records,
  required String selectedApparatus,
  required List<ProductionMapSaved> orders,
  required List<AdminApparatus> apparatusCatalog,
  required double bottomPadding,
  required Future<void> Function() onRefresh,
  required ValueChanged<OpeningWipBatchEntry> onTap,
  required ValueChanged<OpeningWipBatchEntry> onLongPress,
}) {
  if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
    return const Center(child: AppLoadingIndicator());
  }
  if (snapshot.hasError) {
    return AppRetryState(onRetry: onRefresh);
  }

  final batches = openingWipBatchEntries(records, selectedApparatus);
  return AppRefreshIndicator(
    onRefresh: onRefresh,
    allowRefreshOnShortContent: true,
    child: ListView(
      physics: const TopRefreshScrollPhysics(),
      padding: EdgeInsets.fromLTRB(4, 8, 4, bottomPadding),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            context.l10n.adminText('wip.opening_intro'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.3,
                ),
          ),
        ),
        const SizedBox(height: 10),
        if (batches.isEmpty)
          EmptyListCard(
            text: context.l10n.adminText('wip.empty.opening'),
          )
        else
          M3SegmentSpacedColumn(
            padding: EdgeInsets.zero,
            children: [
              for (var index = 0; index < batches.length; index++)
                _OpeningWipBatchTile(
                  entry: batches[index],
                  orders: orders,
                  apparatusCatalog: apparatusCatalog,
                  slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                    index,
                    batches.length,
                  ),
                  onTap: () => onTap(batches[index]),
                  onLongPress: () => onLongPress(batches[index]),
                ),
            ],
          ),
      ],
    ),
  );
}

class _OpeningWipBatchTile extends StatelessWidget {
  const _OpeningWipBatchTile({
    required this.entry,
    required this.orders,
    required this.apparatusCatalog,
    required this.slot,
    required this.onTap,
    required this.onLongPress,
  });
  final OpeningWipBatchEntry entry;
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final M3SegmentVerticalSlot slot;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final batch = entry.batch;
    final record = entry.record;
    final sourceId = openingWipSourceApparatus(record);
    final source = canonicalApparatusDisplayLabel(sourceId, apparatusCatalog);
    final order = openingWipOrderForId(orders, batch.orderId);
    final orderLabel = _openingWipOrderLabel(order, batch.orderId);
    final title = _openingWipBatchTitle(batch);
    final locationId = _firstNonEmpty([
      record.intake.currentLocation,
      record.intake.resumeApparatus,
      sourceId,
    ]);
    final location = canonicalApparatusDisplayLabel(
      locationId,
      apparatusCatalog,
    );
    final quantity = _openingWipQuantityText(batch);
    final basis = _openingWipQuantityBasisText(context, batch.quantityBasis);
    final createdAt = formatUnixSecondsLocalDateTime(batch.createdAtUnix);

    return M3SegmentFilledSurface(
      key: ValueKey('opening-wip-batch-${batch.batchId}'),
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: scheme.surfaceContainerLowest,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        orderLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _OpeningWipStatusPill(status: batch.wipStatus),
              ],
            ),
            const SizedBox(height: 12),
            _OpeningWipInfoLine(
              icon: Icons.scale_outlined,
              label: context.l10n.adminText('wip.quantity'),
              value: quantity,
            ),
            _OpeningWipInfoLine(
              icon: Icons.output_rounded,
              label: context.l10n.adminText(
                'production.opening_wip.source_apparatus',
              ),
              value: _openingWipDash(source),
            ),
            _OpeningWipInfoLine(
              icon: Icons.place_outlined,
              label: context.l10n.adminText('wip.current_location'),
              value: _openingWipDash(location),
            ),
            _OpeningWipInfoLine(
              icon: Icons.verified_outlined,
              label: context.l10n.adminText(
                'production.opening_wip.quantity_basis',
              ),
              value: basis,
            ),
            if (createdAt.isNotEmpty)
              _OpeningWipInfoLine(
                icon: Icons.schedule_outlined,
                label: context.l10n.adminText('wip.created_at'),
                value: createdAt,
              ),
            if (record.intake.note.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                record.intake.note.trim(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
            if (batch.qrPayload.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                batch.qrPayload.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OpeningWipStatusPill extends StatelessWidget {
  const _OpeningWipStatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final normalized = status.trim().toLowerCase();
    final Color background;
    final Color foreground;
    switch (normalized) {
      case 'waiting':
        background = scheme.tertiaryContainer;
        foreground = scheme.onTertiaryContainer;
        break;
      case 'in_use':
        background = scheme.primaryContainer;
        foreground = scheme.onPrimaryContainer;
        break;
      case 'processed':
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
        break;
      default:
        background = scheme.surfaceContainerHighest;
        foreground = scheme.onSurfaceVariant;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          _openingWipStatusLabel(context, status),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _OpeningWipInfoLine extends StatelessWidget {
  const _OpeningWipInfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
