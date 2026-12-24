part of 'admin_warehouses_screen.dart';

bool isFilmStock(AdminRawMaterialStockEntry row) {
  final group = row.itemGroup.toLowerCase();
  return (row.micron ?? 0) > 0 ||
      ((row.widthMm ?? 0) > 0 && (row.lengthM ?? 0) > 0) ||
      const ['plyonka', 'plenka', 'пленк', 'плёнк', 'film'].any(group.contains);
}

String stockCoverage(double quantity, double? used30) {
  if (used30 == null || used30 <= 0) return '30 kunlik sarf yo‘q';
  final days = quantity * 30 / used30;
  return days < 1 ? '1 kundan kam' : '≈ ${days.round()} kun';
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
    setState(() {
      _group = _micron = _expanded = '';
      _rows = MobileApi.instance.directorStock();
    });
  }

  Widget _filter(String label, String value, List<String> values,
      ValueChanged<String> select) {
    return ExpandableFilterChip<String>(
      label: label,
      emptyLabel: 'Barchasi',
      selectedValue: value,
      icon: Icons.filter_alt_outlined,
      options: [
        const FilterChipOption(value: '', label: 'Barchasi'),
        for (final v in values) FilterChipOption(value: v, label: v),
      ],
      expanded: _expanded == label,
      onToggle: () =>
          setState(() => _expanded = _expanded == label ? '' : label),
      onSelect: (v) => setState(() {
        _expanded = '';
        select(v);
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
    return Column(children: [
      if (widget.rolls)
        _filter('Saralash', _sort, const ['Katta', 'Kichik', 'Yangi', 'Eski'],
            (v) => _sort = v),
      if (!widget.rolls)
        const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
                'Ombordagi jami qoldiq va 30 kunlik o‘rtacha sarf bo‘yicha')),
      _filter('Turi', _group, types, (v) {
        _group = v;
        _micron = '';
      }),
      if (widget.rolls && microns.isNotEmpty)
        _filter(
            'Qalinlik',
            _micron,
            [for (final m in microns) '${_formatQty(m)} µm'],
            (v) => _micron = v),
      Expanded(
          child: visible.isEmpty
              ? const Center(child: Text('Qoldiq topilmadi'))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (_, i) => _WarehouseRawStockRow(
                    key: ValueKey(visible[i].id),
                    slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                        i, visible.length),
                    stock: visible[i],
                    coverage: widget.rolls
                        ? null
                        : stockCoverage(
                            amounts[key(visible[i])]!, visible[i].used30),
                  ),
                )),
    ]);
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: '',
        subtitle: '',
        nativeTopBar: true,
        automaticallyImplyNativeLeading: false,
        drawer: ManagementNavigationDrawer(
            selectedIndex: -1,
            onNavigate: (route) => DrawerNavigation.openRoute(context, route)),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))
        ],
        titleWidget: AppSearchField(
          controller: _search,
          focusNode: _focus,
          pageTitle: widget.rolls ? 'O‘ramalar ombori' : 'Xomashyolar',
          hintText: 'Nomi, ombor yoki shtrix-kod',
          leadingIcon: Icons.menu_rounded,
          onBackWithContext: (context) =>
              AppShellDrawerScope.maybeOf(context)?.openDrawer(),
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
