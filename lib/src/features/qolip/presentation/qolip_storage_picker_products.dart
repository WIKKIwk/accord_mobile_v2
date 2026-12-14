part of 'qolip_storage_screen.dart';

String _productKey(String code) => code.trim().toLowerCase();
String _pickerMoldKey(QolipStorageMold mold) => mold.code.trim().toLowerCase();
bool _hasLinkedProduct(QolipStorageMold mold) => mold.products
    .any((product) => (product['code']?.toString() ?? '').trim().isNotEmpty);
bool _moldBelongsToProduct(QolipStorageMold mold, String key) =>
    key == 'unlinked'
        ? !_hasLinkedProduct(mold)
        : mold.products.any((product) =>
            'product:${_productKey(product['code']?.toString() ?? '')}' == key);

class _StorageProductGroup {
  _StorageProductGroup({required this.code, required this.name});

  final String code;
  final String name;
  final List<QolipStorageMold> visibleMolds = [];

  bool get unlinked => code.isEmpty;
  String get key => unlinked ? 'unlinked' : 'product:${_productKey(code)}';

  bool contains(QolipStorageMold mold) => _moldBelongsToProduct(mold, key);
}

List<_StorageProductGroup> _groupStorageProducts(
    Iterable<QolipStorageMold> molds,
    {String query = ''}) {
  final groups = <String, _StorageProductGroup>{};
  query = query.trim().toLowerCase();
  for (final mold in molds) {
    final codeMatches = query.isEmpty ||
        mold.code.toLowerCase().contains(query) ||
        mold.setId.toLowerCase().contains(query);
    final products = !_hasLinkedProduct(mold)
        ? <Map<String, dynamic>>[{}]
        : mold.products.where(
            (product) => (product['code']?.toString() ?? '').trim().isNotEmpty);
    for (final item in products) {
      final code = (item['code']?.toString() ?? '').trim();
      final name = (item['name']?.toString() ?? '').trim();
      if (!codeMatches &&
          !code.toLowerCase().contains(query) &&
          !name.toLowerCase().contains(query) &&
          !(code.isEmpty && mold.name.toLowerCase().contains(query))) {
        continue;
      }
      final candidate = _StorageProductGroup(code: code, name: name);
      groups.putIfAbsent(candidate.key, () => candidate).visibleMolds.add(mold);
    }
  }
  final sorted = groups.values.toList();
  sorted.sort((a, b) {
    if (a.unlinked != b.unlinked) return a.unlinked ? 1 : -1;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.code.compareTo(b.code);
  });
  return sorted;
}

List<QolipProduct> _storageProductRows(
        _StorageProductGroup group, Iterable<QolipStorageMold> molds) =>
    [
      for (final mold in molds)
        QolipProduct(
          code: group.code,
          name: group.name,
          itemGroup: '',
          qolipCode: mold.code,
          qolipSetId: mold.setId,
          warehouse: mold.warehouse,
          qolipSize: mold.size,
          qolipColor: mold.color,
          isInUse: mold.inUse,
          isInRework: mold.inRework,
        ),
    ];

class _StorageProductImages {
  _StorageProductImages({required this.isCurrent, required this.groups});

  final bool Function() isCurrent;
  final List<_StorageProductGroup> Function() groups;
  final providers = OrderImageThumbCache();
  final _urls = <String, String>{};
  final _changes = <String, ValueNotifier<String>>{};
  Future<void>? _task;
  bool _requested = false, _disposed = false;

  bool get _current => !_disposed && isCurrent();
  Listenable changes(String key) => _changes.putIfAbsent(
      key, () => ValueNotifier<String>(_urls[key] ?? ''));

  String imageUrl(String key) => _urls[key] ?? '';

  void dispose() {
    _disposed = true;
    providers.clear();
    for (final notifier in _changes.values) {
      notifier.dispose();
    }
  }

  void request() {
    if (!_current) return;
    _requested = true;
    if (_task != null) return;
    final task = _load();
    _task = task;
    unawaited(task.whenComplete(() {
      if (!identical(_task, task)) return;
      _task = null;
      if (_requested && _current) request();
    }));
  }

  Future<void> _load() async {
    try {
      while (_requested && _current) {
        _requested = false;
        await _resolve();
      }
    } catch (_) {
      // Images are optional and must not block the storage screens.
    }
  }

  Future<void> _resolve() async {
    final store = QolipCatalogStore.instance;
    final seenCursors = <String>{};
    while (_current) {
      final products = groups().where((group) => !group.unlinked).toList();
      if (products.isEmpty) return;
      final window = store.window('');
      final byId = {for (final item in window.items) item.id: item};
      var missing = false;
      for (final group in products) {
        final item = byId[qolipCatalogId(group.code)];
        if (item == null) {
          if (!_urls.containsKey(group.key)) missing = true;
          continue;
        }
        final imageOrder = item.orderImageOrderId.trim();
        final url = item.coverImageUrl.isNotEmpty
            ? item.coverImageUrl
            : imageOrder.isEmpty
                ? ''
                : MobileApi.instance.adminProductionMapOrderImageUrl(imageOrder);
        _urls[group.key] = url;
        _changes[group.key]?.value = url;
      }
      if (!missing) return;
      if (!window.loaded) {
        await store.first();
        continue;
      }
      final cursor = window.nextCursor;
      if (cursor == null || !seenCursors.add(cursor)) return;
      await store.more('');
    }
  }
}

extension _MoldPickerProducts on _MoldPickerState {
  List<_StorageProductGroup> _groupProducts() =>
      _groupStorageProducts(_molds.where(_eligible), query: _search.text)
          .where((group) => _productMolds[group.key]?.any(_eligible) ?? true)
          .toList();

  bool? _productSelection(_StorageProductGroup group) {
    final selected = _selected.values.where(group.contains).toList();
    if (selected.isEmpty) return false;
    final complete = _productMolds[group.key];
    if (complete == null) return null;
    final eligible = complete.where(_eligible).map(_pickerMoldKey).toSet();
    return eligible.isNotEmpty && eligible.every(_selected.containsKey)
        ? true
        : null;
  }

  Future<List<QolipStorageMold>?> _loadProduct(
      _StorageProductGroup group) async {
    if (!_current || _busy || _listPending) return null;
    final generation = _generation;
    final selectedAtStart = _inlineScanner
        ? Map<String, QolipStorageMold>.of(_selected)
        : null;
    _loadingProductKey = group.key;
    _productErrors.remove(group.key);
    _activityChanges.value++;
    try {
      final found = <String, QolipStorageMold>{};
      var offset = 0;
      while (true) {
        final page = await MobileApi.instance.qolipStorageMolds(
          query: group.code,
          offset: offset,
        );
        if (!await _continueAfterDiscard() ||
            !mounted ||
            !_current ||
            generation != _generation) {
          return null;
        }
        for (final mold in page.items.where(group.contains)) {
          found[_pickerMoldKey(mold)] = mold;
        }
        final next = page.nextOffset;
        if (next == null) break;
        if (next <= offset || next >= 10000) {
          throw const MobileApiException(
              code: 'qolip_product_load_limit', message: 'Incomplete product');
        }
        offset = next;
      }
      final molds = found.values.toList()
        ..sort((a, b) => _pickerMoldKey(a).compareTo(_pickerMoldKey(b)));
      final previousGroups = _groupProducts().map((group) => group.key).toSet();
      var removedUnavailable = false;
      final changed = <QolipStorageMold>[];
      _productMolds[group.key] = molds;
      _rememberMolds(molds);
      for (final mold in molds) {
        final key = _pickerMoldKey(mold);
        final previous = _selected[key];
        if (previous != null && _selectionUnchanged(selectedAtStart, key)) {
          changed.add(previous);
          if (_eligible(mold)) {
            _selected[key] = mold;
            changed.add(mold);
          } else {
            _selected.remove(key);
            removedUnavailable = true;
          }
        }
      }
      _rememberConcurrentScans(selectedAtStart, molds);
      final currentGroups = _groupProducts().map((group) => group.key).toSet();
      if (previousGroups.length != currentGroups.length ||
          !previousGroups.containsAll(currentGroups)) {
        _updatePicker(() {});
      }
      if (changed.isNotEmpty) _notifySelectionChanged(changed);
      if (removedUnavailable) _message(context, _s(context, 'changed'));
      return _inlineScanner ? _productMolds[group.key] : molds;
    } catch (error) {
      if (await _continueAfterDiscard() &&
          mounted &&
          _current &&
          generation == _generation) {
        _productErrors[group.key] = error;
        if (!_expandedProducts.contains(group.key)) {
          _message(
              context,
              error is MobileApiException &&
                      error.code == 'qolip_product_load_limit'
                  ? _s(context, 'product_load_limit')
                  : _s(context, 'failed'));
        }
      }
      return null;
    } finally {
      if (mounted && _loadingProductKey == group.key) {
        _loadingProductKey = null;
        _activityChanges.value++;
        _scheduleMoreIfNeeded();
      }
    }
  }

  Future<void> _expandProduct(_StorageProductGroup group) async {
    if (!_current || _busy || _listPending) return;
    if (_expandedProducts.contains(group.key)) {
      _expandedProducts.remove(group.key);
      _notifyProductChanged(group.key);
      return;
    }
    _expandedProducts.add(group.key);
    _notifyProductChanged(group.key);
    if (!_productMolds.containsKey(group.key) ||
        _productErrors.containsKey(group.key)) {
      await _loadProduct(group);
    }
  }

  Future<void> _toggleProduct(_StorageProductGroup group) async {
    if (!_current || _busy || _listPending) return;
    final deselect = _productSelection(group) == true;
    final molds = _productErrors.containsKey(group.key)
        ? await _loadProduct(group)
        : _productMolds[group.key] ?? await _loadProduct(group);
    if (!await _continueAfterDiscard() || !mounted || !_current || molds == null) {
      return;
    }
    final eligible = molds.where(_eligible).toList();
    if (!deselect && eligible.isEmpty) {
      _message(context, _s(context, 'changed'));
      return;
    }
    if (!deselect &&
        {..._selected.keys, ...eligible.map(_pickerMoldKey)}.length > 1000) {
      _message(context, _s(context, 'capacity_error'));
      return;
    }
    if (deselect) {
      final changed = _selected.values.where(group.contains).toList();
      _selected.removeWhere((_, mold) => group.contains(mold));
      _notifySelectionChanged(changed);
    } else {
      _selectMolds(eligible);
    }
  }

  Widget _productGroupList(
      BuildContext context, List<_StorageProductGroup> groups) {
    return M3SegmentSpacedColumn(
        key: const ValueKey('qolip-picker-products'),
        children: [
          for (var i = 0; i < groups.length; i++)
            ListenableBuilder(
              key: ValueKey('qolip-picker-product-listener-${groups[i].key}'),
              listenable: Listenable.merge([
                _productChanges(groups[i].key),
                _activityChanges,
                _productImages.changes(groups[i].key),
              ]),
              builder: (context, _) =>
                  _productGroupCard(context, groups[i], i, groups.length),
            ),
        ]);
  }

  Widget _productGroupCard(
      BuildContext context, _StorageProductGroup group, int index, int count) {
    final expanded = _expandedProducts.contains(group.key);
    final loading = _loadingProductKey == group.key;
    final molds = _productMolds[group.key];
    final error = _productErrors[group.key];
    final canToggle = !_busy && !_listPending;
    final canSelect = canToggle &&
        (molds == null ||
            molds.any(_eligible) ||
            _productSelection(group) != false);
    final displayMolds =
        (molds ?? _molds.where(group.contains)).where(_eligible).toList();
    final byCode = <String, QolipStorageMold>{
      for (final mold in displayMolds) _pickerMoldKey(mold): mold,
    };
    final products = _storageProductRows(group, byCode.values);
    final slot =
        M3SegmentedListGeometry.standaloneListSlotForIndex(index, count);
    return QolipProductContainerCard(
      key: ValueKey('qolip-picker-product-${group.key}'),
      expandKey: ValueKey('qolip-picker-product-expand-${group.key}'),
      slot: slot,
      container: QolipProductContainer(
        code: group.code,
        name: group.unlinked ? _s(context, 'unlinked_molds') : group.name,
        itemGroup: '',
        children: products,
      ),
      imageUrl: _productImages.imageUrl(group.key),
      imageProviderCache: _productImages.providers,
      expanded: expanded,
      loading: loading,
      errorMessage: error == null
          ? null
          : error is MobileApiException &&
                  error.code == 'qolip_product_load_limit'
              ? _s(context, 'product_load_limit')
              : _s(context, 'failed'),
      onRetry: () async {
        await _loadProduct(group);
      },
      containerSelectionMode: false,
      qolipSelectionMode: true,
      selectedContainer: _productSelection(group) == true,
      selectedQolipCodes: const {},
      reworkCodes: {
        for (final mold in displayMolds)
          if (mold.inRework) _pickerMoldKey(mold),
      },
      sharing: false,
      onShare: null,
      onToggle: canToggle ? () => _expandProduct(group) : null,
      onLongPress: null,
      onToggleQolip: (_) {},
      onPrintCodeQr: (_) {},
      onCopyCode: (_) {},
      onEditQolip: (_) {},
      onAdd: () {},
      showMoldCount: molds != null,
      showExpandIcon: !_inlineScanner,
      emptyContent: Padding(
          padding: const EdgeInsets.all(16), child: Text(_s(context, 'empty'))),
      selectionControl: Checkbox(
        key: ValueKey('qolip-picker-product-select-${group.key}'),
        tristate: true,
        value: _productSelection(group),
        onChanged: canSelect ? (_) => _toggleProduct(group) : null,
      ),
      codeRowBuilder: (product) {
        final mold = byCode[product.qolipCode.trim().toLowerCase()]!;
        final selected = _selected.containsKey(_pickerMoldKey(mold));
        final selectable = canToggle && _eligible(mold);
        void toggle() => _toggle(mold, !selected);
        return QolipCodeRow(
          key: ValueKey('qolip-picker-mold-${mold.code}'),
          product: product,
          selectionMode: true,
          selected: selected,
          enabled: selectable,
          onTap: toggle,
          onCodeTap: toggle,
          onLongPress: null,
          onEdit: () {},
          isInRework: mold.inRework,
          codeTooltip: _s(context, 'select_molds'),
          subtitle: [
            if (group.unlinked && mold.name.isNotEmpty) mold.name,
            if (mold.size > 0) '${mold.size}',
            _moldStatus(context, mold, widget.warehouse),
          ].join(' • '),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: _s(context, 'mold_details'),
              icon: const Icon(Icons.info_outline),
              onPressed: canToggle ? () => _reviewMold(mold) : null,
            ),
            Checkbox(
              value: selected,
              onChanged:
                  selectable ? (value) => _toggle(mold, value == true) : null,
            ),
          ]),
        );
      },
    );
  }
}
