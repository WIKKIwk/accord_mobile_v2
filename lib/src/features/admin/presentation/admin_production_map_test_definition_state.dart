part of 'admin_production_map_test_screen.dart';

extension _AdminProductionMapTestDefinitionState
    on _AdminProductionMapTestScreenState {
  void _syncNextNodeIndexFromExistingNodes() {
    var maxIndex = 0;
    for (final node in nodes) {
      final match = RegExp(r'_(\d+)$').firstMatch(node.id.trim());
      if (match == null) {
        continue;
      }
      final value = int.tryParse(match.group(1) ?? '');
      if (value != null && value > maxIndex) {
        maxIndex = value;
      }
    }
    if (maxIndex >= _nextNodeIndex) {
      _nextNodeIndex = maxIndex + 1;
    }
  }

  Future<void> _loadCanonicalApparatusCatalog() async {
    if (mounted) {
      _updateScreenState(() {
        _apparatusCatalogLoading = true;
        _apparatusCatalogError = null;
      });
    }
    try {
      final apparatus = await MobileApi.instance.adminApparatus(limit: 500);
      if (mounted) {
        _updateScreenState(() {
          _apparatusCatalog = List<AdminApparatus>.unmodifiable(
            apparatus.where((item) => item.isActive),
          );
          _apparatusCatalogLoading = false;
          _apparatusCatalogError = null;
        });
      }
    } catch (error, stackTrace) {
      debugPrint('Production-map canonical apparatus load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        _updateScreenState(() {
          _apparatusCatalogLoading = false;
          _apparatusCatalogError = error;
        });
      }
    }
  }

  List<ProductionMapNode> _defaultTestNodes() {
    return [
      const ProductionMapNode(
        id: 'start',
        kind: 'start',
        title: 'Start',
        x: 420,
        y: 32,
      ),
      const ProductionMapNode(
        id: 'cpp_calc',
        kind: 'formula',
        title: 'CPP hisob',
        x: 420,
        y: 164,
        formula: ProductionFormula(
          target: 'cpp_kg',
          expression: 'order_qty * 1.08',
        ),
      ),
      const ProductionMapNode(
        id: 'qty_check',
        kind: 'condition',
        title: 'Katta partiyami?',
        x: 420,
        y: 296,
        formula: ProductionFormula(target: '', expression: 'order_qty >= 100'),
      ),
      const ProductionMapNode(
        id: 'end',
        kind: 'end',
        title: 'End',
        x: 420,
        y: 520,
      ),
    ];
  }

  List<ProductionMapEdge> _defaultTestEdges() {
    return [
      const ProductionMapEdge(from: 'start', to: 'cpp_calc'),
      const ProductionMapEdge(from: 'cpp_calc', to: 'qty_check'),
    ];
  }

  List<ProductionMapNode> _orderFlowNodes(ProductionMapOrderContext context) {
    return productionMapOrderFlowNodes(context);
  }

  List<ProductionMapEdge> _orderFlowEdges() {
    return productionMapOrderFlowEdges(widget.orderContext!);
  }

  Future<void> _saveMap() async {
    if (widget.readOnly) {
      return;
    }
    if (_savingMap) {
      return;
    }
    final templateStore = CalculateOrderTemplateStore.instance;
    final templateScope = templateStore.captureScope();
    final creatingOrder = _orderMode && !_orderNumberLocked;
    final orderNumber =
        _orderMode && _orderNumberLocked ? _orderNumber.trim() : null;
    _updateScreenState(() => _savingMap = true);
    try {
      var documentOrderNumber = '';
      if (creatingOrder) {
        if (_templateDraft != null) {
          final number = await confirmProductionMapOrderWithDocumentNumber(context);
          if (number == null) return;
          documentOrderNumber = number;
        } else if (!await showProductionMapOrderConfirmationSheet(context)) {
          return;
        }
        if (!mounted || !templateStore.isCurrentScope(templateScope)) {
          return;
        }
      }
      final definition = _currentMapDefinition(orderNumber: orderNumber);
      _validateCanonicalApparatusReferences(definition);
      _validateRezkaFrames(definition);
      final currentDraft = _templateDraft;
      final options = currentDraft?.productionOptions;
      final draft = options == null ? currentDraft : currentDraft!.copyWith(
        productionOptions: CalculateOrderProductionOptions(
          printMethod: options.printMethod,
          coldGlue: options.coldGlue,
          diameterMm: options.diameterMm,
          flexoLak: nodes.any((node) => node.flexoLak),
        ),
      );
      if (draft != null) {
        final templateDefinition = definition.withoutAlternativeAssignments();
        // Single server-side operation: map + zakaz saved together.
        final result = await MobileApi.instance.adminSaveProductionMapWithOrder(
          map: templateDefinition,
          template: draft,
          documentOrderNumber: documentOrderNumber,
          pendingOrderId: widget.orderContext?.pendingOrderId ?? '',
          templateAction: _lastSavedTemplate == null
              ? (widget.orderContext?.templateAction ?? '')
              : 'update',
        );
        if (!mounted || !templateStore.isCurrentScope(templateScope)) {
          return;
        }
        _lastSavedTemplate = result.template;
        _templateDraft = result.template ?? draft;
        final savedTemplate = result.template;
        if (savedTemplate != null) {
          templateStore.remember(savedTemplate, scope: templateScope);
        }
        if (_orderMode) {
          _savedOrderMapId = result.saved.map.id.trim();
          _orderNumber = result.saved.map.orderNumber.trim();
        }
        showAdminTopNotice(
          context,
          _mapSavedMessage(result.saved.map, creatingOrder),
          tone: AdminTopNoticeTone.success,
        );
        if (widget.orderContext?.pendingOrderId.isNotEmpty ?? false) {
          Navigator.of(context).pop(savedTemplate);
          return;
        }
      } else {
        final saved = await MobileApi.instance.adminSaveProductionMap(
          definition,
          expectedRevision: _editRevision,
        );
        if (!mounted || !templateStore.isCurrentScope(templateScope)) {
          return;
        }
        _editRevision = saved.editRevision ?? _editRevision;
        _savedGraphSignature = _graphSignature;
        if (_orderMode) {
          _savedOrderMapId = saved.map.id.trim();
          _orderNumber = saved.map.orderNumber.trim();
        }
        showAdminTopNotice(
          context,
          _mapSavedMessage(saved.map, creatingOrder),
          tone: AdminTopNoticeTone.success,
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAdminTopNotice(
        context,
        switch (error) {
          MobileApiException(:final code) when const {
            'wip_route_source_unresolved',
            'wip_route_destination_unresolved',
            'wip_route_ambiguous',
            'production_map_edit_conflict',
          }.contains(code) => context.l10n.adminText('production.save.$code'),
          MobileApiException(:final message) => message,
          _ => 'Production map saqlanmadi',
        },
        tone: AdminTopNoticeTone.error,
      );
    } finally {
      if (mounted) {
        _updateScreenState(() => _savingMap = false);
      }
    }
  }

  void _validateRezkaFrames(ProductionMapDefinition definition) {
    for (final node in definition.nodes) {
      if (!_isRezkaProductionNode(node, _apparatusCatalog)) continue;
      final count = node.rezkaKadrCount ?? 0;
      final groups = node.rezkaFrameGroups;
      if (count <= 0 ||
          (groups.isNotEmpty &&
              (groups.any((value) => value <= 0) ||
                  groups.fold<int>(0, (sum, value) => sum + value) != count))) {
        throw MobileApiException(
          code: 'rezka_kadr_count_required',
          message:
              '${node.title}: kadr sozlamasi to‘liq emas. Rezka sozlash oynasini ochib, kadrlarni saqlang.',
        );
      }
    }
  }

  void _validateCanonicalApparatusReferences(
    ProductionMapDefinition definition,
  ) {
    final packageApparatusIds =
        _templateDraft?.status.trim().toLowerCase() == 'rulon'
            ? _apparatusCatalog
                .where((apparatus) => apparatus.operation == 'package')
                .map((apparatus) => apparatus.id.trim())
                .toSet()
            : const <String>{};
    for (final node in definition.nodes) {
      if (node.kind != 'apparatus') continue;
      if (packageApparatusIds.contains(node.apparatusId.trim()) ||
          packageApparatusIds
              .contains(node.alternativeAssignedApparatusId.trim())) {
        throw const MobileApiException(
          code: 'rulon_order_package_not_allowed',
          message: 'Rulon buyurtmasiga paket apparatini qo‘shib bo‘lmaydi',
        );
      }
      if (!isCanonicalApparatusId(node.apparatusId)) {
        throw const MobileApiException(
          code: 'canonical_apparatus_id_required',
          message: 'Aparatni canonical ro‘yxatdan qayta tanlang',
        );
      }
      final assignedTitle = node.alternativeAssignedTitle.trim();
      final assignedId = node.alternativeAssignedApparatusId.trim();
      if ((assignedTitle.isNotEmpty || assignedId.isNotEmpty) &&
          !isCanonicalApparatusId(assignedId)) {
        throw const MobileApiException(
          code: 'canonical_assigned_apparatus_id_required',
          message: 'Alternative aparatni canonical ro‘yxatdan qayta tanlang',
        );
      }
    }
  }

  bool get _orderNumberLocked =>
      RegExp(r'^\d{4}$').hasMatch(_orderNumber.trim());

  String _mapSavedMessage(ProductionMapDefinition saved, bool creatingOrder) {
    final number = saved.orderNumber.trim();
    if (_orderMode && number.isNotEmpty) {
      return creatingOrder
          ? 'Map saqlandi. №$number buyurtmasi ochildi.'
          : 'Map saqlandi. №$number buyurtmasi yangilandi.';
    }
    return 'Production map saqlandi';
  }

  String get _mapTitle {
    final context = widget.orderContext;
    final savedMap = widget.savedMap;
    return context == null
        ? (savedMap?.title.trim().isNotEmpty ?? false)
            ? savedMap!.title.trim()
            : 'Production map test'
        : (context.orderName.trim().isEmpty
            ? 'Zakaz'
            : context.orderName.trim());
  }

  ProductionMapDefinition _currentMapDefinition({String? orderNumber}) {
    final context = widget.orderContext;
    final savedMap = widget.savedMap;
    final normalizedOrderNumber = (orderNumber ?? _orderNumber).trim();
    final productCode = context == null
        ? (savedMap?.productCode.trim().isNotEmpty ?? false)
            ? savedMap!.productCode.trim()
            : 'production-map-test'
        : _firstNonEmpty([
            context.itemCode,
            context.productName,
            context.orderName,
            context.templateId,
          ]);
    return ProductionMapDefinition(
      products:
          context?.templateDraft?.products ?? savedMap?.products ?? const [],
      combo: context?.templateDraft?.combo ?? savedMap?.combo,
      id: widget.templateOnly
          ? _templateMapId(context, savedMap)
          : _orderMode
              ? (_savedOrderMapId.trim().isNotEmpty
                  ? _savedOrderMapId.trim()
                  : _newOrderDraftId)
              : (context == null
                  ? (savedMap?.id.trim().isNotEmpty ?? false)
                      ? savedMap!.id.trim()
                      : 'production-map-test'
                  : _orderMapId(context, normalizedOrderNumber)),
      productCode: productCode,
      title: _mapTitle,
      code: widget.templateOnly
          ? (savedMap?.code.trim() ?? '')
          : _orderMode && normalizedOrderNumber.isNotEmpty
              ? normalizedOrderNumber
              : _firstNonEmpty(
                  [context?.orderCode ?? '', savedMap?.code ?? '']),
      orderNumber: widget.templateOnly ? '' : normalizedOrderNumber,
      customerName: savedMap?.customerName ?? '',
      imageId: savedMap?.imageId ?? '',
      // Re-saving an opened zakaz must keep its pechat constraints.
      rollCount: context?.rollCount ?? savedMap?.rollCount,
      widthMm: context?.widthMm ?? savedMap?.widthMm,
      printValSizeMm:
          context != null ? context.printValSizeMm : savedMap?.printValSizeMm,
      orderKg: savedMap?.orderKg,
      baseLength: savedMap?.baseLength,
      duplicateRezkaLabels: widget.templateOnly
          ? null
          : context?.duplicateRezkaLabels ?? savedMap?.duplicateRezkaLabels,
      includeBobinaInNet: widget.templateOnly
          ? savedMap?.includeBobinaInNet
          : context?.includeBobinaInNet ?? savedMap?.includeBobinaInNet,
      standardPrintSide: savedMap?.standardPrintSide,
      nodes: List<ProductionMapNode>.unmodifiable(nodes),
      edges: List<ProductionMapEdge>.unmodifiable(edges),
    );
  }

  String _templateMapId(
    ProductionMapOrderContext? context,
    ProductionMapDefinition? savedMap,
  ) {
    final savedId = savedMap?.id.trim() ?? '';
    if (savedId.isNotEmpty) {
      return savedId;
    }
    final source = _firstNonEmpty([
      context?.templateId ?? '',
      context?.orderName ?? '',
      context?.productName ?? '',
      context?.itemCode ?? '',
    ]);
    return 'template-${_slug(source)}';
  }

  String _orderMapId(ProductionMapOrderContext context, String orderNumber) {
    if (RegExp(r'^\d{4}$').hasMatch(orderNumber)) {
      return 'zakaz-$orderNumber';
    }
    final source = _firstNonEmpty([
      context.templateId,
      context.orderName,
      context.productName,
      context.itemCode,
    ]);
    return 'zakaz-${_slug(source)}';
  }

  String _firstNonEmpty(List<String> values) {
    for (final value in values) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return 'zakaz';
  }

  String _slug(String value) {
    final lower = value.trim().toLowerCase();
    final buffer = StringBuffer();
    var lastDash = false;
    for (final unit in lower.codeUnits) {
      final isLetter = unit >= 97 && unit <= 122;
      final isDigit = unit >= 48 && unit <= 57;
      if (isLetter || isDigit) {
        buffer.writeCharCode(unit);
        lastDash = false;
      } else if (!lastDash) {
        buffer.write('-');
        lastDash = true;
      }
    }
    final slug = buffer.toString().replaceAll(RegExp('^-+|-+\$'), '');
    return slug.isEmpty ? 'zakaz' : slug;
  }
}
