part of 'admin_production_map_orders_screen.dart';

Widget _orderSummaryLengthRow(BuildContext context, int meters) {
  final l10n = context.l10n;
  return AppInfoRow(
    label: l10n.productionText('worker.summary.length'),
    value: l10n.productionText(
      'worker.summary.length_value',
      values: {'value': meters.toString()},
    ),
    icon: Icons.straighten_rounded,
  );
}

class _OrderCalculationDetails extends StatefulWidget {
  const _OrderCalculationDetails({
    required this.map,
    required this.plannedMeters,
    required this.summaryRows,
  });

  final ProductionMapDefinition map;
  final int? plannedMeters;
  final List<Widget> summaryRows;

  @override
  State<_OrderCalculationDetails> createState() =>
      _OrderCalculationDetailsState();
}

class _OrderCalculationDetailsState extends State<_OrderCalculationDetails> {
  CalculateOrderTemplate? _calculation;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final scope = currentSessionReadScope();
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final calculation = await MobileApi.instance
          .adminProductionMapOrderSummary(widget.map.id);
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() {
        _calculation = calculation;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    String text(String key, [Map<String, Object> values = const {}]) =>
        l10n.productionText('worker.summary.$key', values: values);
    final calculation = _calculation;
    final plannedMeters = widget.plannedMeters;
    final showMicronVariants = calculation != null &&
        AppSession.instance.profile?.role == UserRole.admin &&
        calculation.effectiveLayers.any((layer) => layer.hasAlternatives);
    final summaryRows = <Widget>[
      Text(
        text('expected.subtitle'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w400,
        ),
      ),
      const SizedBox(height: 6),
      if (showMicronVariants)
        _OrderMicronVariants(
          key: ValueKey(calculation),
          map: widget.map,
          template: calculation,
          plannedMeters: plannedMeters,
        )
      else if (plannedMeters != null)
        _orderSummaryLengthRow(context, plannedMeters),
      ...widget.summaryRows,
    ];
    if (_loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...summaryRows,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(text('calculation_loading')),
          ),
        ],
      );
    }
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...summaryRows,
          const Divider(height: 24),
          Text(text('calculation_unavailable')),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(text('calculation_retry')),
          ),
        ],
      );
    }
    final products = calculation!.products;
    final layers = calculation.effectiveLayers;
    final width = widget.map.widthMm ?? calculation.widthMm;
    return Column(
      key: const ValueKey('production-order-calculation-details'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text('materials'), style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        if (layers.isEmpty)
          Text(text('materials_missing'))
        else
          for (var index = 0; index < layers.length; index++)
            AppInfoRow(
              label: text('layer', {'index': index + 1}),
              value: [
                if (layers[index].material.trim().isNotEmpty)
                  layers[index].material.trim(),
                if (layers[index].micron.trim().isNotEmpty)
                  text('micron_value', {'value': layers[index].micron.trim()}),
              ].join(' · '),
              icon: Icons.layers_outlined,
            ),
        if (width.isFinite && width > 0)
          AppInfoRow(
            label: text('material_width'),
            value: '${formatRawQuantity(width)} mm',
            icon: Icons.width_normal_outlined,
          ),
        const Divider(height: 24),
        ...summaryRows,
        AppInfoRow(
          label: text('waste_percent'),
          value: '${formatRawQuantity(calculation.wastePercent)} %',
          icon: Icons.percent_rounded,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            text('planned_explanation'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (products.isNotEmpty) ...[
          const Divider(height: 24),
          Text(text('product_frames'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final product in products)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.product,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(text('product_frame_value', {
                    'code': product.itemCode,
                    'count': product.frameCount,
                    'width': formatRawQuantity(product.frameProductSizeMm),
                  })),
                ],
              ),
            ),
        ],
        if (calculation.note.trim().isNotEmpty) ...[
          const Divider(height: 24),
          Text(text('note'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(calculation.note.trim()),
        ],
      ],
    );
  }
}

class _OrderMicronVariants extends StatefulWidget {
  const _OrderMicronVariants({
    super.key,
    required this.map,
    required this.template,
    required this.plannedMeters,
  });

  final ProductionMapDefinition map;
  final CalculateOrderTemplate template;
  final int? plannedMeters;

  @override
  State<_OrderMicronVariants> createState() => _OrderMicronVariantsState();
}

class _OrderMicronVariantsState extends State<_OrderMicronVariants> {
  var _otherVariants = const AsyncSnapshot<List<CalculateResult>>.nothing();

  List<CalculateLayerInput> get _layers => widget.template.effectiveLayers;

  Iterable<MapEntry<int, CalculateLayerInput>> get _changingLayers =>
      _layers.asMap().entries.where((entry) => entry.value.hasAlternatives);

  Map<int, CalculateLayerAlternative> get _plannedOverrides => {
        for (final entry in _changingLayers)
          if (entry.value.effectivePlanned
              case final CalculateLayerAlternative planned)
            if (entry.value.primaryOption == null ||
                !entry.value.primaryOption!.matchesSpec(planned))
              entry.key: planned,
      };

  static bool _sameOverrides(
    Map<int, CalculateLayerAlternative> a,
    Map<int, CalculateLayerAlternative> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || !other.matchesSpec(entry.value)) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final request = _calculateRequestForOrder(
      map: widget.map,
      template: widget.template,
    );
    final count = _changingLayers.fold<int>(
          1,
          (total, entry) =>
              total * (entry.value.effectiveAlternatives.length + 1),
        ) -
        1;
    final scope = currentSessionReadScope();
    setState(
        () => _otherVariants = _otherVariants.inState(ConnectionState.waiting));
    try {
      final variants =
          await _calculateVariants(request, _plannedOverrides, count);
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() => _otherVariants =
          AsyncSnapshot.withData(ConnectionState.done, variants));
    } catch (error, stackTrace) {
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() => _otherVariants =
          AsyncSnapshot.withError(ConnectionState.done, error, stackTrace));
    }
  }

  Future<List<CalculateResult>> _calculateVariants(
    CalculateRequest request,
    Map<int, CalculateLayerAlternative> plannedOverrides,
    int count,
  ) async {
    final layers = _layers;
    final response = await MobileApi.instance.calculate(request);
    var hasPlan = false;
    final others = <CalculateResult>[];
    for (final result in response.results) {
      final overrides = result.resolvedLayerOverrides(layers);
      if (_sameOverrides(overrides, plannedOverrides)) {
        hasPlan = true;
      } else if (!others.any(
        (other) =>
            _sameOverrides(other.resolvedLayerOverrides(layers), overrides),
      )) {
        others.add(result);
      }
    }
    if (!response.ok ||
        !hasPlan ||
        others.length != count ||
        others.any((result) =>
            !result.roundedLength.isFinite || result.roundedLength <= 0)) {
      throw const FormatException('Incomplete order micron results');
    }
    return others;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final layers = _layers;
    final changingLayers = _changingLayers;
    String describe(Map<int, CalculateLayerAlternative> overrides) {
      return changingLayers.map((entry) {
        final layer = l10n.productionText('worker.summary.layer',
            values: {'index': entry.key + 1});
        final override = overrides[entry.key];
        final material = override?.material.trim().isNotEmpty == true
            ? override!.material
            : entry.value.material;
        final micron = override?.micron ?? entry.value.micron;
        return '$layer · $material $micron µm';
      }).join('\n');
    }

    String length(int meters) => l10n.productionText(
          'worker.summary.length_value',
          values: {
            'value': MaterialLocalizations.of(context).formatDecimal(meters)
          },
        );

    Widget variantRow(
      Map<int, CalculateLayerAlternative> overrides,
      int? meters, {
      bool planned = false,
    }) {
      return ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(describe(overrides)),
        subtitle: planned
            ? Text(l10n.productionText('worker.summary.current_micron_plan'))
            : null,
        trailing: meters == null
            ? null
            : Text(length(meters), style: theme.textTheme.titleSmall),
      );
    }

    return Column(
      key: const ValueKey('order-micron-variants'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          l10n.productionText('worker.summary.micron_variants'),
          style: theme.textTheme.titleSmall,
        ),
        variantRow(_plannedOverrides, widget.plannedMeters, planned: true),
        if (_otherVariants.connectionState == ConnectionState.waiting)
          Text(l10n.loading)
        else if (_otherVariants.hasError) ...[
          Text(l10n
              .productionText('worker.summary.micron_variants_unavailable')),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => unawaited(_load()),
              child:
                  Text(l10n.productionText('worker.summary.calculation_retry')),
            ),
          ),
        ] else
          for (final variant
              in _otherVariants.data ?? const <CalculateResult>[])
            variantRow(
              variant.resolvedLayerOverrides(layers),
              variant.roundedLength.round(),
            ),
      ],
    );
  }
}
