part of '../mobile_api.dart';

typedef PreparationLayerProgress = ({
  String status,
  double ready,
  double queued,
  double remaining,
});

typedef PreparationOrderMaterialLayer = ({
  String materialName,
  int? micron,
  PreparationLayerProgress? progress,
});

PreparationLayerProgress? _layerProgress(Map layer) {
  if (layer case {
    'status': final String status,
    'ready_m': final num ready,
    'queued_m': final num queued,
    'remaining_m': final num remaining,
  } when [ready, queued, remaining].every((m) => m.isFinite && m >= 0)) {
    return (
      status: status,
      ready: ready.toDouble(),
      queued: queued.toDouble(),
      remaining: remaining.toDouble(),
    );
  }
  return null;
}

List<PreparationOrderMaterialLayer> parsePreparationOrderMaterialLayers(
  Object? raw,
) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item case {'material_name': final String name}
          when name.trim().isNotEmpty)
        (
          materialName: name.trim(),
          progress: _layerProgress(item),
          micron: switch (item['micron']) {
            final int value when value > 0 => value,
            _ => null,
          },
        ),
  ];
}

/// Display labels and planning dimensions for this material. Opening order
/// details still requires a fresh scoped read.
class PreparationOrderListRow {
  const PreparationOrderListRow({
    required this.id,
    required this.code,
    required this.orderNumber,
    required this.title,
    required this.customerName,
    required this.imageId,
    required this.position,
    this.documentOrderNumber = '',
    this.cuttingWidthMm,
    this.cuttingLengthM,
    this.cuttingMicrons = const [],
    this.remainingMetres,
    this.lastJob = 0,
    this.cutKey = '',
    this.materialLayers = const [],
  });

  final String id;
  final String code;
  final String orderNumber;
  final String title;
  final String customerName;
  final String imageId;
  final int position;
  final String documentOrderNumber;
  final double? cuttingWidthMm, cuttingLengthM;
  final List<int> cuttingMicrons;
  final Map<int, double>? remainingMetres;
  final int lastJob;
  final String cutKey;
  final List<PreparationOrderMaterialLayer> materialLayers;

  double? metresFor(int micron) =>
      remainingMetres == null ? cuttingLengthM : remainingMetres![micron];

  factory PreparationOrderListRow.fromJson(Map<String, dynamic> json) {
    if (const {
          'id',
          'code',
          'order_number',
          'title',
          'customer_name',
          'image_id'
        }.any((key) => json[key] is! String) ||
        (json['id'] as String).trim().isEmpty ||
        json['position'] is! int ||
        (json['position'] as int) < 1) {
      throw _invalidPreparationOrderList();
    }
    final cutting = json['cutting'];
    if (cutting != null &&
        (cutting is! Map ||
            cutting['microns'] is! List ||
            (cutting['microns'] as List).any((v) => v is! int || v <= 0) ||
            [cutting['width_mm'], cutting['length_m']].any(
                (v) => v != null && (v is! num || !v.isFinite || v <= 0)))) {
      throw _invalidPreparationOrderList();
    }
    final remaining = cutting?['remaining_m'];
    final metres = <int, double>{};
    if (remaining != null) {
      if (remaining is! Map) throw _invalidPreparationOrderList();
      for (final entry in remaining.entries) {
        final micron = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (micron == null || micron < 0 || value is! num ||
            !value.isFinite || value < 0) {
          throw _invalidPreparationOrderList();
        }
        metres[micron] = value.toDouble();
      }
    }
    return PreparationOrderListRow(
      materialLayers: parsePreparationOrderMaterialLayers(json['material_layers']),
      remainingMetres: remaining == null ? null : Map.unmodifiable(metres),
      cutKey: json['cut_key'] as String? ?? '',
      lastJob: cutting?['last_job'] as int? ?? 0,
      id: json['id'] as String,
      code: json['code'] as String,
      orderNumber: json['order_number'] as String,
      title: json['title'] as String,
      customerName: json['customer_name'] as String,
      imageId: json['image_id'] as String,
      position: json['position'] as int,
      documentOrderNumber: json['document_order_number'] as String? ?? '',
      cuttingWidthMm: (cutting?['width_mm'] as num?)?.toDouble(),
      cuttingLengthM: (cutting?['length_m'] as num?)?.toDouble(),
      cuttingMicrons: List<int>.unmodifiable(cutting?['microns'] ?? const []),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (cutKey.isNotEmpty) 'cut_key': cutKey,
        'code': code,
        'order_number': orderNumber,
        'title': title,
        'customer_name': customerName,
        'image_id': imageId,
        'position': position,
        if (materialLayers.isNotEmpty)
          'material_layers': [
            for (final layer in materialLayers)
              {
                'material_name': layer.materialName,
                'micron': layer.micron,
                if (layer.progress case final progress?) ...{
                  'status': progress.status,
                  'ready_m': progress.ready,
                  'queued_m': progress.queued,
                  'remaining_m': progress.remaining,
                },
              },
          ],
        if (documentOrderNumber.isNotEmpty)
          'document_order_number': documentOrderNumber,
        if (cuttingWidthMm != null ||
            cuttingLengthM != null ||
            cuttingMicrons.isNotEmpty ||
            remainingMetres != null)
          'cutting': {
            'width_mm': cuttingWidthMm,
            'length_m': cuttingLengthM,
            'microns': cuttingMicrons,
            if (remainingMetres != null)
              'remaining_m': remainingMetres!.map((k, v) => MapEntry('$k', v)),
            if (lastJob > 0) 'last_job': lastJob,
          },
      };

  ProductionMapSaved toPresentationOrder() => ProductionMapSaved(
        map: ProductionMapDefinition(
          id: id,
          code: code,
          orderNumber: orderNumber,
          title: title,
          customerName: customerName,
          imageId: imageId,
          productCode: '',
          nodes: const [],
          edges: const [],
        ),
        program: ProductionMapProgram(
            mapId: id, productCode: '', operations: const []),
        documentOrderNumber: documentOrderNumber,
      );
}

class PreparationOrderListWindow {
  const PreparationOrderListWindow({
    this.phase = 'free',
    required this.scope,
    required this.epoch,
    required this.revision,
    required this.version,
    required this.rows,
    required this.total,
    this.nextCursor,
    this.search = '',
    this.materialId,
    this.selectedMaterialId = '',
    this.materials = const [],
    this.hasMaterialMetadata = false,
    this.mixedCutting = false,
    this.micron,
    this.micronCounts = const {},
  });

  final String phase;
  final String scope;
  final String epoch;
  final int revision;
  final String version;
  final List<PreparationOrderListRow> rows;
  final int total;
  final String? nextCursor;
  final String search;
  /// The combined list has no material filter.
  final String? materialId;
  final String selectedMaterialId;
  final List<PreparationResponsibility> materials;
  final bool hasMaterialMetadata;
  final bool mixedCutting;
  final int? micron;
  final Map<int, int> micronCounts;

  factory PreparationOrderListWindow.fromJson(Map<String, dynamic> json) {
    if (json['ok'] != true ||
        json['projection'] != 'preparation_order_list_v1' ||
        const {'scope', 'epoch', 'version'}
            .any((key) => json[key] is! String) ||
        (json['scope'] as String).isEmpty ||
        (json['epoch'] as String).isEmpty ||
        (json['version'] as String).isEmpty ||
        json['rev'] is! int ||
        (json['rev'] as int) < 0 ||
        json['total'] is! int ||
        (json['total'] as int) < 0 ||
        json['rows'] is! List ||
        json['apparatus'] is! List ||
        (json['next_cursor'] != null && json['next_cursor'] is! String)) {
      throw _invalidPreparationOrderList();
    }
    if (json['all_apparatus'] != true) {
      throw const MobileApiException(
        code: 'preparation_orders_mode_unavailable',
        message: 'Barcha buyurtmalarni yuklash uchun serverni yangilash kerak.',
      );
    }
    if (json['apparatus_id'] != '' || (json['apparatus'] as List).isNotEmpty) {
      throw _invalidPreparationOrderList();
    }
    final rows = <PreparationOrderListRow>[];
    for (final raw in json['rows'] as List) {
      if (raw is! Map) throw _invalidPreparationOrderList();
      rows.add(PreparationOrderListRow.fromJson(raw.cast<String, dynamic>()));
    }
    if (rows.map((row) => row.id).toSet().length != rows.length ||
        rows.length > (json['total'] as int)) {
      throw _invalidPreparationOrderList();
    }
    final materials = <PreparationResponsibility>[];
    final materialIds = <String>{};
    final materialId = json['material_id'];
    final selectedMaterialId = json['selected_material_id'];
    if (json.containsKey('materials')) {
      final rawMaterials = json['materials'];
      if (rawMaterials is! List ||
          (materialId == null
              ? selectedMaterialId != null
              : materialId is! String || selectedMaterialId is! String)) {
        throw _invalidPreparationOrderList();
      }
      for (final raw in rawMaterials) {
        if (raw is! Map ||
            raw['material_id'] is! String ||
            raw['material_name'] is! String) {
          throw _invalidPreparationOrderList();
        }
        final item =
            PreparationResponsibility.fromJson(raw.cast<String, dynamic>());
        if (item.materialId.isEmpty ||
            item.materialName.isEmpty ||
            !materialIds.add(item.materialId)) {
          throw _invalidPreparationOrderList();
        }
        materials.add(item);
      }
      if ((materials.isEmpty && json['total'] != 0) ||
          (materialId != null &&
              (materials.isEmpty
                  ? selectedMaterialId != ''
                  : !materialIds.contains(selectedMaterialId)))) {
        throw _invalidPreparationOrderList();
      }
    } else if (materialId != null || selectedMaterialId != null) {
      throw _invalidPreparationOrderList();
    }
    final micron = json['micron'];
    final rawCounts = json['micron_counts'];
    final mixedCutting = json['mixed_cutting'] == true;
    if ((mixedCutting && materialId != null) ||
        (micron != null && (micron is! int || micron <= 0)) ||
        (rawCounts != null && rawCounts is! Map) ||
        ((micron != null || rawCounts != null) &&
            materialId == null &&
            !mixedCutting)) {
      throw _invalidPreparationOrderList();
    }
    final micronCounts = <int, int>{};
    if (rawCounts is Map) {
      for (final entry in rawCounts.entries) {
        final key = entry.key;
        final value = entry.value;
        final thickness = key is String ? int.tryParse(key) : null;
        if (thickness == null || thickness <= 0 || value is! int || value <= 0) {
          throw _invalidPreparationOrderList();
        }
        micronCounts[thickness] = value;
      }
    }
    final phase = json['phase'] ?? 'free';
    if (phase is! String || !const {'free', 'active', 'ready', 'marked'}.contains(phase)) {
      throw _invalidPreparationOrderList();
    }
    return PreparationOrderListWindow(
      phase: phase,
      scope: json['scope'] as String,
      epoch: json['epoch'] as String,
      revision: json['rev'] as int,
      version: json['version'] as String,
      rows: List.unmodifiable(rows),
      total: json['total'] as int,
      nextCursor: json['next_cursor'] as String?,
      search: json['search'] is String
          ? (json['search'] as String).trim().toLowerCase()
          : '',
      materialId: materialId as String?,
      selectedMaterialId: selectedMaterialId as String? ?? '',
      materials: List.unmodifiable(materials),
      hasMaterialMetadata: json.containsKey('materials'),
      mixedCutting: mixedCutting,
      micron: micron as int?,
      micronCounts: Map.unmodifiable(micronCounts),
    );
  }

  Map<String, dynamic> toJson() => {
        'ok': true,
        'projection': 'preparation_order_list_v1',
        'phase': phase,
        'scope': scope,
        'epoch': epoch,
        'rev': revision,
        'version': version,
        'all_apparatus': true,
        'apparatus_id': '',
        'apparatus': const [],
        'rows': rows.map((row) => row.toJson()).toList(),
        'total': total,
        'next_cursor': nextCursor,
        'search': search,
        if (hasMaterialMetadata || materials.isNotEmpty || materialId != null)
          'materials': materials.map((item) => item.toJson()).toList(),
        if (materialId != null) ...{
          'material_id': materialId,
          'selected_material_id': selectedMaterialId,
        },
        if (mixedCutting) 'mixed_cutting': true,
        if (mixedCutting || materialId != null) ...{
          'micron': micron,
          'micron_counts':
              micronCounts.map((key, count) => MapEntry('$key', count)),
        },
      };

  PreparationOrderListWindow copyWith({
    String? search,
    int? revision,
    String? version,
    List<PreparationOrderListRow>? rows,
    List<PreparationResponsibility>? materials,
    int? total,
    String? nextCursor,
    bool clearNextCursor = false,
  }) =>
      PreparationOrderListWindow(
        phase: phase,
        scope: scope,
        epoch: epoch,
        revision: revision ?? this.revision,
        version: version ?? this.version,
        rows: rows == null ? this.rows : List.unmodifiable(rows),
        total: total ?? this.total,
        nextCursor: clearNextCursor ? null : nextCursor ?? this.nextCursor,
        search: search ?? this.search,
        materialId: materialId,
        selectedMaterialId: selectedMaterialId,
        materials:
            materials == null ? this.materials : List.unmodifiable(materials),
        hasMaterialMetadata: materials != null || hasMaterialMetadata,
        mixedCutting: mixedCutting,
        micron: micron,
        micronCounts: micronCounts,
      );

  /// A checkpoint validates existing display rows without another HTTP read.
  PreparationOrderListWindow applyLiveCheckpoint(Map<String, dynamic> event) {
    if (event['epoch'] != epoch ||
        event['scope'] != scope ||
        event['version'] != version ||
        (event['apparatus_id'] != null && event['apparatus_id'] != '') ||
        event['rev'] is! int ||
        (event['rev'] as int) < revision) {
      throw _preparationOrdersResync();
    }
    return copyWith(revision: event['rev'] as int);
  }

  /// Only an exact visible baseline may accept a patch. Cached labels never
  /// grant detail access; the screen separately tracks server validation.
  PreparationOrderListWindow applyLiveDelta(Map<String, dynamic> event) {
    if (event['base_version'] != version ||
        event['scope'] != scope ||
        event['epoch'] != epoch ||
        event['all_apparatus'] != true ||
        event['apparatus_id'] != '' ||
        event['rev'] is! int ||
        (event['rev'] as int) < revision ||
        (event['same_order'] == true
            ? event.containsKey('order_ids')
            : event['order_ids'] is! List) ||
        (event.containsKey('patches') && event['patches'] is! List) ||
        event['upserts'] is! List ||
        event['removed_ids'] is! List) {
      throw _preparationOrdersResync();
    }
    List<String> ids(Object? raw) {
      if (raw is! List || raw.any((id) => id is! String || id.isEmpty)) {
        throw _preparationOrdersResync();
      }
      final result = raw.cast<String>();
      if (result.toSet().length != result.length) {
        throw _preparationOrdersResync();
      }
      return result;
    }

    final orderIds = event['same_order'] == true
        ? rows.map((row) => row.id).toList()
        : ids(event['order_ids']);
    final removed = ids(event['removed_ids']);
    final orderIdSet = orderIds.toSet();
    final removedSet = removed.toSet();
    final byId = {for (final row in rows) row.id: row};
    if (removed.any((id) => !byId.containsKey(id) || orderIdSet.contains(id)) ||
        byId.keys.any(
            (id) => !orderIdSet.contains(id) && !removedSet.contains(id))) {
      throw _preparationOrdersResync();
    }
    for (final id in removed) {
      byId.remove(id);
    }
    final upserts = <String>{};
    for (final raw in event['upserts'] as List) {
      if (raw is! Map) throw _preparationOrdersResync();
      final row = PreparationOrderListRow.fromJson(raw.cast<String, dynamic>());
      if (!upserts.add(row.id) || !orderIdSet.contains(row.id)) {
        throw _preparationOrdersResync();
      }
      byId[row.id] = row;
    }
    for (final patch in (event['patches'] as List?) ?? const []) {
      if (patch is! Map || patch['id'] is! String || patch['ops'] is! List) {
        throw _preparationOrdersResync();
      }
      final id = patch['id'] as String;
      final before = byId[id];
      if (before == null || !upserts.add(id) || (patch['ops'] as List).isEmpty) {
        throw _preparationOrdersResync();
      }
      // Use the admin page patcher on a copy. Never mutate a cached baseline.
      Object? wire = before.toJson();
      for (final op in patch['ops'] as List) {
        if (op is! Map || op['path'] is! List ||
            (op['path'] as List).isEmpty || (op['path'] as List).first == 'id' ||
            !const {'set', 'remove'}.contains(op['op']) ||
            (op['op'] == 'set' && !op.containsKey('value'))) {
          throw _preparationOrdersResync();
        }
        wire = _patchOrderPageValue(
            wire, op['path'], 0, op['op'] as String, op['value']);
      }
      if (wire is! Map<String, dynamic> || wire['id'] != id) {
        throw _preparationOrdersResync();
      }
      byId[id] = PreparationOrderListRow.fromJson(wire);
    }
    if (orderIds.any((id) => !byId.containsKey(id))) {
      throw _preparationOrdersResync();
    }
    final metadata = PreparationOrderListWindow.fromJson({
      ...event,
      'ok': true,
      'search': search,
      'rows': const [],
    });
    if (metadata.phase != phase || metadata.materialId != materialId ||
        metadata.mixedCutting != mixedCutting ||
        metadata.selectedMaterialId != selectedMaterialId ||
        metadata.micron != micron ||
        orderIds.length > metadata.total) {
      throw _preparationOrdersResync();
    }
    return metadata.copyWith(rows: [for (final id in orderIds) byId[id]!]);
  }
}

MobileApiException _preparationOrdersResync() => const MobileApiException(
    code: 'preparation_orders_resync',
    statusCode: 409,
    message: 'Buyurtmalar o‘zgardi. Qayta yuklang.');

MobileApiException _invalidPreparationOrderList() => const MobileApiException(
    code: 'preparation_orders_invalid',
    message: 'Buyurtmalar yuklanmadi. Qayta urinib ko‘ring.');

extension MobileApiPreparationOrders on MobileApi {
  Future<void> markPreparationOrdersCut(
    Map<String, String> orders, {String? materialId, bool undo = false}
  ) async {
    final owner = _preparationStorageKey();
    final scope = currentSessionReadScope();
    final action = undo ? 'unmark-cut' : 'mark-cut';
    final ids = orders.keys.toList()..sort();
    final payload = {
      if (materialId != null) 'material_id': materialId,
      'orders': {for (final id in ids) id: orders[id]},
    };
    // The same confirmed specifications produce the same retry after a lost response.
    final requestId = sha256.convert(utf8.encode(jsonEncode(payload))).toString();
    void checkSession() {
      if (scope != currentSessionReadScope() || owner != _preparationStorageKey()) {
        throw _invalidPreparationOrderList();
      }
    }
    if (await TestModeController.instance.isEnabled()) {
      throw const MobileApiException(code: 'test_mode', message: 'Haqiqiy akkaunt kerak');
    }
    final response = await _sendAuthorized(() {
      checkSession();
      return _post(Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/orders/$action'),
          headers: _headers(requireToken())..['Content-Type'] = 'application/json',
          body: jsonEncode({...payload, 'request_id': requestId}));
    });
    checkSession();
    final result = _preparationResponse(response);
    final confirmed = result[undo ? 'restored_order_ids' : 'confirmed_order_ids'];
    if (result['ok'] != true || confirmed is! List ||
        confirmed.length != ids.length || !confirmed.toSet().containsAll(ids)) {
      throw _invalidPreparationOrderList();
    }
  }

  Future<PreparationOrderListWindow> preparationOrders({
    String? phase,
    String search = '',
    String? materialId,
    int? micron,
    int limit = 30,
    String? cursor,
    PreparationOrderListWindow? baseline,
    bool refresh = false,
  }) async {
    final normalizedSearch = search.trim().toLowerCase();
    final conditional = cursor == null &&
            (phase == null || baseline?.phase == phase) &&
            baseline?.search == normalizedSearch &&
            baseline?.materialId == materialId &&
            baseline?.micron == micron
        ? baseline
        : null;
    final owner = _preparationStorageKey();
    final scope = currentSessionReadScope();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != owner ||
          scope != currentSessionReadScope()) {
        throw _invalidPreparationOrderList();
      }
      return _get(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/orders')
            .replace(queryParameters: {
          'limit': '$limit',
          'all_apparatus': 'true',
          if (phase != null) 'phase': phase,
          if (materialId != null) 'material_id': materialId,
          if (materialId == null) 'cpp_cutting': 'true',
          if (micron != null) 'micron': '$micron',
          if (normalizedSearch.isNotEmpty) 'search': normalizedSearch,
          if (cursor != null) 'cursor': cursor,
          if (conditional != null && conditional.rows.length > limit)
            'length': '${conditional.rows.length.clamp(limit, 10000)}',
          if (conditional != null && !refresh)
            'if_version': conditional.version,
          if (refresh) 'refresh': 'true',
        }),
        headers: _headers(requireToken()),
      );
    });
    if (_preparationStorageKey() != owner ||
        scope != currentSessionReadScope()) {
      throw _invalidPreparationOrderList();
    }
    if (response.statusCode == 304) {
      if (conditional == null || refresh) throw _invalidPreparationOrderList();
      final epoch = response.headers['x-production-epoch'];
      final serverScope = response.headers['x-preparation-scope'];
      final version = response.headers['x-preparation-version'];
      final revision =
          int.tryParse(response.headers['x-production-revision'] ?? '');
      if ((epoch != null && epoch != conditional.epoch) ||
          (serverScope != null && serverScope != conditional.scope) ||
          (version != null && version != conditional.version) ||
          (revision != null && revision < conditional.revision)) {
        throw _preparationOrdersResync();
      }
      return conditional.copyWith(revision: revision);
    }
    if (response.statusCode != 200) {
      throw _adminProductionMapException(response, 'preparation_orders_failed');
    }
    final window = PreparationOrderListWindow.fromJson(
        await decodeJsonMapPayload(response.body));
    if ((phase != null && window.phase != phase) ||
        window.materialId != materialId || window.micron != micron) {
      throw _preparationOrdersResync();
    }
    return window.copyWith(search: normalizedSearch);
  }

  Future<AdminApparatusQueueSnapshot> preparationOrderDetail(
      String orderId) async {
    final owner = _preparationStorageKey();
    final scope = currentSessionReadScope();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != owner ||
          scope != currentSessionReadScope()) {
        throw _invalidPreparationOrderList();
      }
      return _get(
        Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/preparation/orders/${Uri.encodeComponent(orderId)}'),
        headers: _headers(requireToken()),
      );
    });
    final snapshot = response.statusCode == 200
        ? await decodeProductionMapQueueSnapshotPayload(response.body)
        : throw _adminProductionMapException(
            response, 'preparation_order_detail_failed');
    if (_preparationStorageKey() != owner ||
        scope != currentSessionReadScope() ||
        snapshot.maps.length != 1 ||
        snapshot.maps.single.map.id != orderId ||
        snapshot.epoch.isEmpty ||
        snapshot.revision == null ||
        snapshot.scope.isEmpty) {
      throw _invalidPreparationOrderList();
    }
    return snapshot;
  }

  Stream<Map<String, dynamic>> preparationOrdersLive(
          PreparationOrderListWindow window,
          {String search = '',
          String? watchOrderId,
          int? length}) =>
      _productionMapDecodedLive(() {
        return privateLiveUri('/v1/mobile/preparation/orders/live', {
            'all_apparatus': 'true',
            'phase': window.phase,
            'field_delta': 'true',
            if (watchOrderId != null) 'watch_order_id': watchOrderId,
            if (window.materialId case final materialId?) 'material_id': materialId,
            if (window.materialId == null) 'cpp_cutting': 'true',
            if (window.micron != null) 'micron': '${window.micron}',
            'search': search,
            'limit': '30',
            'epoch': window.epoch,
            'rev': '${window.revision}',
            'scope': window.scope,
            'version': window.version,
            'length': '${length ?? window.rows.length}',
        });
      }, (event) => event);
}
