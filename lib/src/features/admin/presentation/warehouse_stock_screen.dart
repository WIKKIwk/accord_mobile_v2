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
    return Column(children: [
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
