part of 'admin_warehouses_screen.dart';

bool isFilmStock(AdminRawMaterialStockEntry row) {
  final group = row.itemGroup.toLowerCase();
  return (row.micron ?? 0) > 0 ||
      ((row.widthMm ?? 0) > 0 && (row.lengthM ?? 0) > 0) ||
      const ['plyonka', 'plenka', 'пленк', 'плёнк', 'film'].any(group.contains);
}

class WarehouseStockScreen extends StatefulWidget {
  const WarehouseStockScreen({super.key, required this.rolls});
  final bool rolls;

  @override
  State<WarehouseStockScreen> createState() => _WarehouseStockScreenState();
}

class _WarehouseStockScreenState extends State<WarehouseStockScreen> {
  final _scope = currentSessionReadScope();
  final _search = TextEditingController();
  final _focus = FocusNode();
  late Future<List<AdminRawMaterialStockEntry>> _rows =
      MobileApi.instance.directorStock();
  String _sort = '';
  String _group = '', _micron = '', _expanded = '';

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_scope != currentSessionReadScope()) return;
    final next = MobileApi.instance.directorStock();
    setState(() {
      _group = _micron = _expanded = '';
      _rows = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  Widget _filter(
    String label,
    String value,
    List<String> values,
    ValueChanged<String> select, {
    required IconData icon,
  }) {
    return ExpandableFilterChip<String?>(
      label: label,
      emptyLabel: 'Barchasi',
      selectedValue: value.isEmpty ? null : value,
      icon: icon,
      padding: EdgeInsets.zero,
      options: [
        const FilterChipOption<String?>(value: null, label: 'Barchasi'),
        for (final v in values) FilterChipOption<String?>(value: v, label: v),
      ],
      expanded: _expanded == label,
      onToggle: () =>
          setState(() => _expanded = _expanded == label ? '' : label),
      onSelect: (v) => setState(() {
        _expanded = '';
        select(v ?? '');
      }),
    );
  }

  String _type(AdminRawMaterialStockEntry row) =>
      row.itemGroup.isEmpty ? row.itemName : row.itemGroup;

  Widget _list(List<AdminRawMaterialStockEntry> rows) {
    final stock = rows.where((r) => isFilmStock(r) == widget.rolls);
    final amounts = <(String, String, String), double>{};
    (String, String, String) key(AdminRawMaterialStockEntry r) =>
        (r.warehouse.toLowerCase(), r.itemCode, r.uom);
    if (!widget.rolls) {
      for (final r in stock) {
        amounts.update(key(r), (q) => q + r.qty, ifAbsent: () => r.qty);
      }
    }
    final types = stock.map(_type).where((t) => t.isNotEmpty).toSet().toList()
      ..sort();
    final typed = stock.where((r) => _group.isEmpty || _type(r) == _group);
    final microns =
        typed.map((r) => r.micron).whereType<double>().toSet().toList()..sort();
    final term = _search.text.toLowerCase().trim();
    final visible = typed
        .where((r) =>
            (_micron.isEmpty ||
                r.micron != null && '${_formatQty(r.micron!)} µm' == _micron) &&
            [r.warehouse, r.itemName, r.itemCode, r.barcode]
                .any((s) => s.toLowerCase().contains(term)))
        .toList();
    if (widget.rolls && _sort.isNotEmpty) {
      final byDate = _sort == 'Yangi' || _sort == 'Eski';
      final descending = _sort == 'Yangi' || _sort == 'Katta';
      visible.sort((a, b) {
        final x = byDate ? a.receivedAt?.millisecondsSinceEpoch : a.widthMm;
        final y = byDate ? b.receivedAt?.millisecondsSinceEpoch : b.widthMm;
        if (x == null) return y == null ? 0 : 1;
        if (y == null) return -1;
        var diff = x.compareTo(y);
        if (!byDate && diff == 0) {
          diff = (a.lengthM ?? 0).compareTo(b.lengthM ?? 0);
}
        return descending ? -diff : diff;
      });
    }
    String formatDate(DateTime? dt) {
      if (dt == null) return '';
      final t = dt.toUtc().add(const Duration(hours: 5));
      String two(int v) => v.toString().padLeft(2, '0');
      return '${two(t.day)}.${two(t.month)}.${t.year}';
    }

    Widget stockRow(AdminRawMaterialStockEntry stock, int index) {
      final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(
        index,
        visible.length,
      );
      final title = stock.itemName.trim().isEmpty
          ? (stock.itemCode.trim().isEmpty
              ? stock.barcode.trim()
              : stock.itemCode.trim())
          : stock.itemName.trim();
      final qtyLabel = '${_formatQty(stock.qty)} ${stock.uom}'.trim();
      final subtitleParts = widget.rolls
          ? <String>[
              if (formatDate(stock.receivedAt).isNotEmpty)
                formatDate(stock.receivedAt),
              if ((stock.widthMm ?? 0) > 0) '${_formatQty(stock.widthMm!)} mm',
              if ((stock.lengthM ?? 0) > 0) '${_formatQty(stock.lengthM!)} m',
              if ((stock.micron ?? 0) > 0) '${_formatQty(stock.micron!)} µm',
              if (stock.warehouse.trim().isNotEmpty) stock.warehouse.trim(),
            ]
          : <String>[
              stockCoverage(amounts[key(stock)]!, stock.used30),
              if (stock.warehouse.trim().isNotEmpty) stock.warehouse.trim(),
            ];
      return CatalogListRow(
        key: ValueKey(stock.id),
        slot: slot,
        addLeadingGap: false,
        icon: Icons.category_outlined,
        title: title,
        subtitle: subtitleParts.join(' · '),
        value: qtyLabel,
        onTap: () => _showWarehouseSummaryDetails(
          context,
          title: title,
          details: _warehouseRawStockDetails(stock, context.l10n),
          reservedOrderId: stock.reservedOrderId,
        ),
      );
    }

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.rolls) ...[
              _filter(
                'Saralash',
                _sort,
                const ['Katta', 'Kichik', 'Yangi', 'Eski'],
                (v) => _sort = v,
                icon: Icons.sort_rounded,
              ),
              const SizedBox(height: 6),
            ],
            if (!widget.rolls)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                child: Text(
                  'Ombordagi jami qoldiq va 30 kunlik o‘rtacha sarf bo‘yicha',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            _filter(
              'Turi',
              _group,
              types,
              (v) {
                _group = v;
                _micron = '';
              },
              icon: Icons.category_outlined,
            ),
            if (widget.rolls && microns.isNotEmpty) ...[
              const SizedBox(height: 6),
              _filter(
                'Qalinlik',
                _micron,
                [for (final m in microns) '${_formatQty(m)} µm'],
                (v) => _micron = v,
                icon: Icons.straighten_rounded,
              ),
            ],
          ],
        ),
      ),
      Expanded(
        child: AppRefreshIndicator(
          onRefresh: _refresh,
          allowRefreshOnShortContent: true,
          child: visible.isEmpty
              ? ListView(
                  physics: const TopRefreshScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: 160,
                      child: Center(child: Text('Qoldiq topilmadi')),
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const TopRefreshScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: M3SegmentedListGeometry.gap),
                  itemBuilder: (_, i) => stockRow(visible[i], i),
                ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: '',
        subtitle: '',
        nativeTopBar: true,
        contentPadding: EdgeInsets.zero,
        backFallbackRoute: AppRoutes.directorHome,
        bottom: const DirectorDock(),
        titleWidget: AppSearchField(
          controller: _search,
          focusNode: _focus,
          pageTitle: widget.rolls ? 'O‘ramalar ombori' : 'Xomashyolar',
          hintText: 'Nomi, ombor yoki shtrix-kod',
          showLeading: false,
          onChanged: (_) => setState(() {}),
          onClear: () => setState(_search.clear),
        ),
        child: FutureBuilder<List<AdminRawMaterialStockEntry>>(
          future: _rows,
          builder: (context, snapshot) {
            if (_scope != currentSessionReadScope()) {
              return const SizedBox.shrink();
            }
            if (snapshot.hasError) {
              return AppRetryState(
                  message: 'Qoldiqlar yuklanmadi', onRetry: _refresh);
            }
            if (!snapshot.hasData) {
              return const Center(child: AppLoadingIndicator());
            }
            return _list(snapshot.requireData);
          },
        ),
      );
}
