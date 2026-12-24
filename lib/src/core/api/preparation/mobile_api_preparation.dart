part of '../mobile_api.dart';

bool _preparationSending = false;

typedef DirectorSettingsTarget = ({String sectionId, String masterRef});

extension MobileApiPreparation on MobileApi {
  String _preparationStorageKey() {
    final profile = AppSession.instance.operationalProfile;
    if (profile?.role != UserRole.tayyorlovMasteri ||
        profile!.ref.isEmpty ||
        !profile.hasCapability('preparation.access')) {
      throw const MobileApiException(
          code: 'forbidden', message: 'Tayyorlov masteri huquqi kerak');
    }
    return 'preparation.pending.v1:${MobileApi.baseUrl}:${profile.ref}${AppSession.instance.preparationOwnerSuffix}';
  }

  Future<PreparationPendingCommand?> preparationPendingCommand() async {
    final key = _preparationStorageKey();
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(key);
    return raw == null
        ? null
        : PreparationPendingCommand.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  String _openingKey() => '${_preparationStorageKey()}:opening-wip';

  Future<Map<String, dynamic>?> pendingOpeningRoll() async {
    final key = _openingKey();
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (key != _openingKey()) throw StateError('Akkaunt o‘zgargan');
    if (raw == null) return null;
    return PreparationPendingCommand.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    ).payload;
  }

  Future<Map<String, dynamic>> preparationOpeningWip({String? cursor}) =>
      _preparationSettingsRequest('opening-wip',
          query: cursor == null ? null : {'cursor': cursor});

  Stream<Map<String, dynamic>> preparationOpeningLive(String? cursor) =>
      _productionMapDecodedLive(() => privateLiveUri(
          '/v1/mobile/preparation/opening-wip/live',
          {if (cursor != null) 'cursor': cursor}), (frame) => frame);

  Future<String> receiveOpeningRoll(Map<String, dynamic> payload) async {
    final account = _openingKey();
    final result = await _submitPreparationCommand(
      kind: 'opening_wip',
      path: 'preparation/opening-wip',
      payload: payload,
      storageKey: () {
        if (account != _openingKey()) throw StateError('Akkaunt o‘zgargan');
        return account;
      },
      validateResult: (data) {
        if ((data['barcode'] as String?)?.isNotEmpty != true) {
          throw const FormatException('Rulon QR kodi olinmadi');
        }
      },
    );
    return result['barcode'] as String;
  }

  Future<void> cancelOpeningRoll(String barcode) async {
    await _preparationSettingsRequest('opening-wip/cancel',
        method: 'POST', settings: {'barcode': barcode});
  }

  Future<GScaleMaterialReceiptPrintResponse> openingRollLabel(
    String barcode, String printer, String printMode, {
    String? driverUrl,
  }) async => GScaleMaterialReceiptPrintResponse.fromJson(
    await _preparationSettingsRequest('opening-wip/label',
        method: 'POST', settings: {
          'barcode': barcode, 'printer': printer, 'print_mode': printMode,
          if (driverUrl != null) 'driver_url': driverUrl,
        }),
  );

  Future<PreparationSnapshot> preparationSnapshot() async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return _get(
          Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/snapshot'),
          headers: _headers(requireToken()),
          retryTransient: true);
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    return PreparationSnapshot.fromJson(_preparationResponse(response));
  }

  Future<Map<String, dynamic>?> preparationApparatusSettings({DirectorSettingsTarget? target}) async {
    final data = await _preparationSettingsRequest('apparatus-settings', target: target);
    if (!data.containsKey('settings')) {
      throw const FormatException('Apparat sozlamalari topilmadi');
    }
    return data['settings'] as Map<String, dynamic>?;
  }

  Future<void> savePreparationApparatusSettings(
      Map<String, Object?> settings, {DirectorSettingsTarget? target}) async {
    final data = await _preparationSettingsRequest(
      'apparatus-settings',
      target: target,
      settings: settings,
    );
    if (data['ok'] != true) {
      throw const FormatException('Sozlamalar saqlangani tasdiqlanmadi');
    }
  }

  Future<
      ({
        List<String> options,
        bool paused,
        String? mode,
        Map<String, String> revisions,
        String? apparatusId,
        List<({String id, String name, List<String> modes})> machines
      })> preparationRezkaPlan(List<String> receipts, {String? pausedStockId}) async {
    final data = await _preparationSettingsRequest(
      'rezka-plan',
      method: 'POST',
      settings: {
        'receipt_names': receipts,
        if (pausedStockId != null) 'paused_stock_id': pausedStockId,
      },
    );
    final revisions = Map<String, String>.from(data['revisions'] as Map);
    final options = (data['options'] as List).cast<String>();
    final targets = pausedStockId == null ? receipts : [pausedStockId];
    final paused = data['paused'] == true;
    if ((pausedStockId != null && !paused) ||
        revisions.length != targets.length ||
        !targets.every(revisions.containsKey) ||
        !options.every(const {'halves', 'direct', 'small'}.contains)) {
      throw const FormatException(
          'Rezka usullari tanlangan rulonlarga mos emas');
    }
    return (
      paused: paused,
      apparatusId: data['apparatus_id'] as String?,
      machines: [
        for (final item in (data['machines'] as List? ?? const []).cast<Map>())
          (
            id: item['apparatus_id'] as String,
            name: item['name'] as String,
            modes: (item['modes'] as List).cast<String>()
          ),
      ],
      options: options,
      mode: data['mode'] as String?,
      revisions: revisions
    );
  }

  Future<void> savePreparationRezkaPlan(
    Map<String, String> revisions,
    String mode, {
    String? apparatusId,
    String? pausedStockId,
  }) async {
    final data = await _preparationSettingsRequest(
      'rezka-plan',
      method: 'POST',
      settings: {
        'receipt_names': pausedStockId == null ? revisions.keys.toList() : <String>[],
        if (pausedStockId != null) 'paused_stock_id': pausedStockId,
        'revisions': revisions,
        'mode': mode,
        if (apparatusId != null) 'apparatus_id': apparatusId,
      },
    );
    if (data['ok'] != true) {
      throw const FormatException('Rezka usuli saqlanmadi');
    }
  }

  Future<void> savePreparationWorkerRequirement(bool workerRequired, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({'worker_required': workerRequired}, target: target);

  Future<void> savePreparationRezkaApparatus(bool enabled, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({'rezka_apparatus_enabled': enabled}, target: target);

  Future<void> savePreparationQueuePolicy(
    String id,
    ApparatusQueuePolicy expected,
    ApparatusQueuePolicy policy, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({
        'queue_policy': {
          'apparatus_id': id,
          'expected': expected.apiValue,
          'policy': policy.apiValue,
        },
      }, target: target);

  Future<void> savePreparationMachine(Map<String, Object?> machine, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({
        (machine['stage'] == 'metalayzer' ? 'metalayzer_machine' : 'rezka_machine'): machine,
      }, target: target);

  Future<void> savePreparationCppApparatus(bool enabled, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({'cpp_apparatus_enabled': enabled}, target: target);

  Future<void> savePreparationRezkaSetup(Map<String, Object?> setup, {DirectorSettingsTarget? target}) =>
      _patchPreparationApparatusSettings({'rezka_setup': setup}, target: target);

  Future<void> _patchPreparationApparatusSettings(
      Map<String, Object?> settings, {DirectorSettingsTarget? target}) async {
    final data = await _preparationSettingsRequest(
      'apparatus-settings',
      target: target,
      settings: settings,
      method: 'PATCH',
    );
    if (data['ok'] != true) {
      throw const FormatException('Sozlamalar saqlangani tasdiqlanmadi');
    }
  }

  Future<
      ({
        List<AdminWorker> workers,
        Set<String> editableWorkerIds,
        Set<String> renameableWorkerIds,
        Set<String> loginWorkerIds,
        Map<String, PreparationMachineChoice?> apparatusByWorker,
        List<PreparationMachineChoice> machineOptions,
      })> preparationWorkers() async {
    final data = await _preparationSettingsRequest('workers');
    final assignments = data['apparatus_by_worker'] as Map<String, dynamic>?;
    final bindings = data['machine_by_worker'] as Map?;
    final machines = [
      ...PreparationRezkaMachine.parse(data['rezka_machines']),
      ...PreparationRezkaMachine.parse(data['metalayzer_machines']),
    ];
    PreparationMachineChoice generic(PreparationWorkerApparatus stage) =>
        (id: null, stage: stage, label: stage.label);
    PreparationMachineChoice? assigned(String workerId, Object? value) {
      final stage = PreparationWorkerApparatus.fromJson(value);
      if (stage == null) return null;
      for (final machine in machines) {
        if (machine.id == bindings?[workerId] && machine.stage == stage) {
          return machine.choice;
        }
      }
      return generic(stage);
    }

    return (
      workers: (data['workers'] as List)
          .map((row) => AdminWorker.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      editableWorkerIds: (data['editable_worker_ids'] as List? ?? const [])
          .whereType<String>()
          .toSet(),
      loginWorkerIds: (data['login_worker_ids'] as List? ?? const [])
          .whereType<String>()
          .toSet(),
      renameableWorkerIds: (data['renameable_worker_ids'] as List? ?? const [])
          .whereType<String>()
          .toSet(),
      apparatusByWorker: {
        for (final entry in (assignments ?? const <String, dynamic>{}).entries)
          entry.key: assigned(entry.key, entry.value),
      },
      machineOptions: [
        generic(PreparationWorkerApparatus.preparation),
        if (data['rezka_configured'] == true && data['rezka_machines'] == null) ...[
          generic(PreparationWorkerApparatus.large),
          generic(PreparationWorkerApparatus.small),
        ],
        for (final machine in machines)
          if (machine.active && (machine.stage == PreparationWorkerApparatus.metalayzer ||
              data['rezka_configured'] == true)) machine.choice,
      ],
    );
  }

  Future<void> preparationAssignWorkerApparatus(
    String workerId,
    PreparationWorkerApparatus apparatus, {
    String? apparatusId,
  }) async {
    final response = await _preparationSettingsRequest(
      'workers/${Uri.encodeComponent(workerId)}/apparatus',
      method: 'PATCH',
      settings: {
        'apparatus': apparatus.name,
        if (apparatusId != null) 'apparatus_id': apparatusId
      },
    );
    if (response['apparatus'] != apparatus.name) {
      throw const FormatException('Apparat biriktirilgani tasdiqlanmadi');
    }
  }

  Future<PreparationWorkerApparatus?> preparationWorkerApparatus() async {
    final response =
        await _preparationSettingsRequest('worker-apparatus', worker: true);
    return PreparationWorkerApparatus.fromJson(response['apparatus']);
  }

  Future<({String name, String level, String phone, bool enabled, String? code})>
      preparationWorkerLogin(
    String workerId, {
    Map<String, Object?>? change,
  }) async {
    final response = await _preparationSettingsRequest(
      'workers/${Uri.encodeComponent(workerId)}/login',
      settings: change,
      method: 'PATCH',
    );
    final profile = response['profile'] as Map<String, dynamic>;
    return (
      name: profile['name'] as String,
      level: profile['level'] as String,
      phone: profile['phone'] as String,
      enabled: profile['login_enabled'] as bool,
      code: response['code'] as String?,
    );
  }

  Future<void> preparationCreateWorker({
    required String requestId,
    required String name,
    required String level,
  }) async {
    await _preparationSettingsRequest(
      'workers',
      method: 'POST',
      settings: {'request_id': requestId, 'name': name, 'level': level},
    );
  }

  Future<void> preparationUpdateWorker(
    String workerId, {
    String? name,
    String? level,
  }) async {
    await _preparationSettingsRequest(
      'workers/${Uri.encodeComponent(workerId)}',
      method: 'PATCH',
      settings: {
        if (name != null) 'name': name,
        if (level != null) 'level': level,
      },
    );
  }

  Future<Map<String, dynamic>> _preparationSettingsRequest(
    String path, {
    Map<String, Object?>? settings,
    Map<String, String>? query,
    String method = 'PUT',
    bool worker = false,
    DirectorSettingsTarget? target,
  }) async {
    String sessionKey() {
      if (target != null) {
        final session = AppSession.instance;
        if (path != 'apparatus-settings' || session.profile?.role != UserRole.director ||
            !session.can('director.access') || !session.isLoggedIn) {
          throw StateError('Director sessiyasi o‘zgargan');
        }
        return currentSessionReadScope();
      }
      if (!worker) return _preparationStorageKey();
      final session = AppSession.instance;
      if (!session.isLoggedIn || session.profile?.role != UserRole.tayyorlovIshchisi) {
        throw const MobileApiException(
            code: 'forbidden', message: 'Tayyorlov ishchisi huquqi kerak');
      }
      return currentSessionReadScope();
    }

    final key = sessionKey();
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/$path')
        .replace(queryParameters: target == null ? query : {
          'master_ref': target.masterRef, 'section_id': target.sectionId,
        });
    final response = await _sendAuthorized(() {
      if (sessionKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      final headers = _headers(requireToken());
      if (settings == null) return _get(uri, headers: headers);
      headers['Content-Type'] = 'application/json';
      final body = jsonEncode(settings);
      return switch (method) {
        'POST' => _post(uri, headers: headers, body: body),
        'PATCH' => _patch(uri, headers: headers, body: body),
        _ => _put(uri, headers: headers, body: body),
      };
    });
    if (sessionKey() != key) throw StateError('Akkaunt o‘zgargan');
    return _preparationResponse(response);
  }

  /// Persist one immutable command per account/server. A lost response or app
  /// restart must never turn the same save into a second stock movement.
  Future<Map<String, dynamic>> preparationSubmit(
      String kind, Map<String, dynamic> payload) async {
    if (!const ['materials', 'receipts', 'consumptions'].contains(kind)) {
      throw ArgumentError.value(kind);
    }
    return _submitPreparationCommand(
      kind: kind,
      path: 'preparation/$kind',
      payload: payload,
    );
  }

  Future<void> preparationAcceptTransfer(String transferId) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse(
      '${MobileApi.baseUrl}/v1/mobile/preparation/transfers/'
      '${Uri.encodeComponent(transferId)}/accept',
    );
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return _post(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    _preparationResponse(response);
  }

  Future<Map<String, dynamic>> preparationReverseReceipt({
    required String receiptId,
    required String reason,
  }) {
    return _submitPreparationCommand(
      kind: 'receipt_reversals',
      path: 'preparation/receipt-reversals',
      payload: {
        'receipt_id': receiptId,
        'reason': reason,
      },
    );
  }

  /// Tarozi kirimida Tayyorlov masterining o'z (exclusive) omboriga QR'siz
  /// kirim. Bu alohida GScale endpointi bo'lib, oddiy preparation kirimi
  /// picker/qoidalarini o'zgartirmaydi.
  Future<Map<String, dynamic>> gscaleSimpleMaterialReceipt(
      Map<String, dynamic> payload) {
    return _submitPreparationCommand(
      kind: 'gscale_simple_receipt',
      path: 'gscale/material-receipt/simple',
      payload: payload,
    );
  }

  Future<Map<String, dynamic>> _submitPreparationCommand({
    required String kind,
    required String path,
    required Map<String, dynamic> payload,
    String Function()? storageKey,
    void Function(Map<String, dynamic>)? validateResult,
  }) async {
    if (_preparationSending) throw StateError('Saqlash davom etmoqda');
    if (payload.containsKey('request_id')) {
      throw ArgumentError('request_id is managed by the client');
    }
    _preparationSending = true;
    try {
      if (await TestModeController.instance.isEnabled()) {
        throw const MobileApiException(
            code: 'test_mode',
            message: 'Tayyorlov ombori uchun haqiqiy akkaunt kerak');
      }
      final resolveKey = storageKey ?? _preparationStorageKey;
      final key = resolveKey();
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(key);
      final pending = raw == null
          ? PreparationPendingCommand(
              kind: kind,
              payload: payload,
              requestId: newPreparationRequestId())
          : PreparationPendingCommand.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map));
      if (pending.kind != kind ||
          jsonEncode(pending.payload) != jsonEncode(payload)) {
        throw const MobileApiException(
            code: 'pending_preparation',
            message: 'Avval oldingi operatsiya natijasini tekshiring');
      }
      if (!await preferences.setString(key, jsonEncode(pending.toJson()))) {
        throw StateError('Saqlash kaliti qurilmada saqlanmadi');
      }
      final response = await _sendAuthorized(() {
        if (resolveKey() != key) {
          throw StateError('Akkaunt o‘zgargan');
        }
        return _post(
            Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path'),
            headers: _headers(requireToken())
              ..['Content-Type'] = 'application/json',
            body: jsonEncode(
                {...pending.payload, 'request_id': pending.requestId}));
      });
      // Only a definitive domain rejection proves no commit occurred. A proxy
      // error or expired/revoked login must not discard an uncertain retry key.
      String? rejectedCode;
      try {
        rejectedCode = (jsonDecode(response.body) as Map)['code'] as String?;
      } catch (_) {}
      if (response.statusCode >= 400 &&
          response.statusCode < 500 &&
          const [
            'preparation_invalid',
            'preparation_conflict',
            'preparation_scope',
            'preparation_receipt_requires_qr',
            'preparation_warehouse_not_exclusive',
            'preparation_material_not_in_warehouse',
            'preparation_insufficient_stock'
          ].contains(rejectedCode)) {
        await preferences.remove(key);
      }
      final result = _preparationResponse(response);
      validateResult?.call(result);
      if (!await preferences.remove(key)) {
        throw StateError('Operatsiya natijasini qayta tekshiring');
      }
      if (resolveKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return result;
    } finally {
      _preparationSending = false;
    }
  }

  /// Tayyorlov formula cardlari: bitta tayyor mahsulot kodi + bitta
  /// homashyo (calculate-material oilasi) uchun bir nechta nomli formula.
  /// Cardlar nom bo'yicha alifboda. Homashyo majburiy scope.
  /// savedOnly faqat mavjud formulalarni boshqaradi, jumladan eski bo‘sh scope.
  Future<List<PreparationFormula>> preparationFormulas(
    String productCode, {
    required String materialId,
    bool savedOnly = false,
    String variantId = '',
  }) async {
    final details = await preparationFormulaDetails(
      productCode, materialId: materialId, savedOnly: savedOnly,
      variantId: variantId,
    );
    return details.formulas;
  }

  Future<({
    List<PreparationFormula> formulas,
    List<PreparationFormulaLine> additives,
    String? name,
    String? recipeKey,
  })>
      preparationFormulaDetails(
    String productCode, {
    required String materialId,
    bool savedOnly = false,
    String variantId = '',
    String orderId = '',
  }) async {
    final code = productCode.trim();
    final material = materialId.trim();
    if (code.isEmpty) {
      throw const MobileApiException(
          code: 'preparation_invalid', message: 'Mahsulot kodi topilmadi');
    }
    if (material.isEmpty && !savedOnly) {
      throw const MobileApiException(
          code: 'preparation_invalid', message: 'Homashyo tanlanmadi');
    }
    final key = _preparationStorageKey();
    final uri = Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/preparation/formulas${savedOnly ? '/saved' : ''}')
        .replace(queryParameters: {
      'product_code': code,
      'material_id': material,
      if (variantId.isNotEmpty) 'variant_id': variantId,
      if (!savedOnly && orderId.isNotEmpty) 'order_id': orderId,
    });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return _get(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    return (
      formulas: PreparationFormula.listFromJson(data),
      additives: PreparationFormulaLine.listFromJson(data['additives']),
      name: data['variant_name'] as String?,
      recipeKey: data['recipe_key'] as String?,
    );
  }

  Future<List<PreparationFormulaCatalogEntry>> preparationFormulaCatalog({
    String productCode = '',
    String materialId = '',
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-catalog')
        .replace(queryParameters: {
          if (productCode.trim().isNotEmpty) 'product_code': productCode.trim(),
          if (materialId.trim().isNotEmpty) 'material_id': materialId.trim(),
          if (orderId.trim().isNotEmpty) 'order_id': orderId.trim(),
        });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
      }
      return _get(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) {
      throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
    }
    final data = _preparationResponse(response);
    if (data['formulas'] is! List) {
      throw const MobileApiException(code: 'preparation_invalid_response', message: 'Formulalar yuklanmadi');
    }
    return (data['formulas'] as List).map((entry) => PreparationFormulaCatalogEntry.fromJson(
        Map<String, dynamic>.from(entry as Map))).toList();
  }

  Future<void> preparationUpdateFormulaMaterials({
    required String variantId,
    required Set<String> additionalMaterialIds,
  }) async {
    final key = _preparationStorageKey();
    final scope = currentSessionReadScope();
    void checkScope() {
      if (key != _preparationStorageKey() || scope != currentSessionReadScope()) {
        throw StateError('Akkaunt o‘zgargan');
      }
    }

    final response = await _sendAuthorized(() {
      checkScope();
      return _patch(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants/materials'),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({
          'variant_id': variantId,
          'additional_material_ids': additionalMaterialIds.toList()..sort(),
        }),
      );
    });
    checkScope();
    final data = _preparationResponse(response);
    final saved = data['additional_material_ids'];
    if (data['variant_id'] != variantId || saved is! List ||
        saved.length != additionalMaterialIds.length ||
        !setEquals(saved.toSet(), additionalMaterialIds)) {
      throw const MobileApiException(
        code: 'preparation_invalid_response',
        message: 'Xomashyolar saqlangani tasdiqlanmadi. Ro‘yxatni yangilang.',
      );
    }
  }

  Future<List<PreparationFormulaSet>> preparationFormulaSets() async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
      }
      return _get(Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-sets'),
          headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) {
      throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
    }
    final data = _preparationResponse(response);
    return (data['sets'] as List).map((entry) => PreparationFormulaSet.fromJson(
      Map<String, dynamic>.from(entry as Map))).toList();
  }

  /// Either tab can bootstrap the shared library. Older servers return just
  /// the requested list and the caller fills the other list once.
  Future<Map<String, dynamic>> preparationFormulaLibrary({
    required bool saved,
  }) async {
    final key = _preparationStorageKey();
    final scope = currentSessionReadScope();
    void verifyScope() {
      if (scope != currentSessionReadScope() || key != _preparationStorageKey()) {
        throw const MobileApiException(
          code: 'account_changed',
          message: 'Akkaunt o‘zgargan. Sahifani qayta oching',
        );
      }
    }

    final response = await _sendAuthorized(() {
      verifyScope();
      final endpoint = saved ? 'formula-catalog' : 'formula-sets';
      final uri = Uri.parse(
          '${MobileApi.baseUrl}/v1/mobile/preparation/$endpoint?library=true');
      return _get(uri, headers: _headers(requireToken()));
    });
    verifyScope();
    return _preparationResponse(response);
  }

  Stream<Map<String, dynamic>> preparationFormulaLibraryLive(
          String epoch, int revision) =>
      _productionMapDecodedLive(
        () => privateLiveUri('/v1/mobile/preparation/formulas/live', {
          'epoch': epoch,
          'revision': '$revision',
        }),
        (event) => event,
      );

  Future<String> preparationRenameFormulaSet({
    required String setId,
    required String name,
  }) async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
      }
      return _patch(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-sets'),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({'set_id': setId, 'name': name.trim()}),
      );
    });
    if (_preparationStorageKey() != key) {
      throw const MobileApiException(code: 'account_changed', message: 'Akkaunt o‘zgargan. Sahifani qayta oching');
    }
    final data = _preparationResponse(response);
    final savedName = data['name'];
    if (data['set_id'] != setId || savedName is! String || savedName.trim().isEmpty) {
      throw const MobileApiException(code: 'preparation_invalid_response', message: 'Komplekt nomi o‘zgargani tasdiqlanmadi. Ro‘yxatni yangilang');
    }
    return savedName;
  }

  Future<PreparationFormula> preparationUpsertFormula(
    String productCode,
    List<Map<String, Object>> lines, {
    String? name,
    required String materialId,
    bool savedOnly = false,
    String variantId = '',
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return (savedOnly ? _patch : _post)(
          Uri.parse(
              '${MobileApi.baseUrl}/v1/mobile/preparation/formulas${savedOnly ? '/saved' : ''}')
              .replace(queryParameters: {
                if (variantId.isNotEmpty) 'variant_id': variantId,
                if (!savedOnly && orderId.isNotEmpty) 'order_id': orderId,
              }),
          headers: _headers(requireToken())
            ..['Content-Type'] = 'application/json',
          body: jsonEncode({
            'product_code': productCode.trim(),
            'material_id': materialId.trim(),
            if (name != null) 'name': name.trim(),
            'lines': lines,
          }));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    return PreparationFormula.fromJson(_preparationResponse(response));
  }

  Future<bool> preparationDeleteCatalogVariant(String variantId) async {
    final scope = _preparationStorageKey();
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants')
        .replace(queryParameters: {'variant_id': variantId});
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != scope) throw StateError('Akkaunt o‘zgargan');
      return _delete(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != scope) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    final archived = data['archived'];
    if (data['variant_id'] != variantId || archived is! bool || data['deleted'] != !archived) {
      throw const MobileApiException(
        code: 'preparation_invalid_response',
        message: 'Formula o‘chirilgani tasdiqlanmadi. Ro‘yxatni yangilang',
      );
    }
    return archived;
  }

  Future<void> preparationDeleteFormula(
    String productCode,
    String name, {
    required String materialId,
    bool savedOnly = false,
    String variantId = '',
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/preparation/formulas${savedOnly ? '/saved' : ''}')
        .replace(queryParameters: {
      'product_code': productCode.trim(),
      'name': name.trim(),
      'material_id': materialId.trim(),
      if (variantId.isNotEmpty) 'variant_id': variantId,
      if (!savedOnly && orderId.isNotEmpty) 'order_id': orderId,
    });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return _delete(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    if (savedOnly && data['deleted'] != true) {
      throw const MobileApiException(
          code: 'preparation_invalid_response',
          message: 'Formula o‘chirilgani tasdiqlanmadi. Ro‘yxatni yangilang');
    }
  }

  Future<List<PreparationFormulaLine>> preparationUpdateRecipeAdditives({
    required String productCode,
    required String materialId,
    required String variantId,
    required String orderId,
    required List<PreparationFormulaLine> additives,
  }) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse(
      '${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants/additives',
    ).replace(queryParameters: {
      'product_code': productCode.trim(),
      'material_id': materialId.trim(),
      'variant_id': variantId,
      if (orderId.isNotEmpty) 'order_id': orderId,
    });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _patch(
        uri,
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({'additives': additives.map((line) => line.toJson()).toList()}),
      );
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final raw = _preparationResponse(response)['additives'];
    final saved = PreparationFormulaLine.listFromJson(raw);
    final expected = {for (final line in additives) line.itemCode: line.percent};
    if (raw is! List || saved.length != expected.length ||
        saved.map((line) => line.itemCode).toSet().length != expected.length ||
        saved.any((line) => expected[line.itemCode] != line.percent)) {
      throw const MobileApiException(
        code: 'preparation_invalid_response',
        message: 'Qo‘shimchalar saqlangani tasdiqlanmadi. Ro‘yxatni yangilang',
      );
    }
    return saved;
  }

  Future<List<PreparationFormula>> preparationUpdateFormulaShares({
    required String productCode,
    required String materialId,
    required List<Map<String, String>> shares,
    bool savedOnly = false,
    String variantId = '',
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _patch(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formulas${savedOnly ? '/saved' : ''}/shares')
            .replace(queryParameters: {
                if (variantId.isNotEmpty) 'variant_id': variantId,
                if (!savedOnly && orderId.isNotEmpty) 'order_id': orderId,
              }),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({'product_code': productCode.trim(), 'material_id': materialId.trim(), 'shares': shares}),
      );
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    final formulas = PreparationFormula.listFromJson(data);
    final expected = {for (final share in shares) share['name']: share['percent']};
    if (data['product_code'] != productCode.trim() || data['material_id'] != materialId.trim()
        || formulas.length != shares.length || formulas.map((f) => f.name).toSet().length != expected.length
        || !preparationFormulaSharesComplete(formulas)
        || formulas.any((f) => f.sharePercent != expected[f.name])) {
      throw const MobileApiException(code: 'preparation_invalid_response',
          message: 'Shnek ulushlari saqlangani tasdiqlanmadi. Ro‘yxatni yangilang');
    }
    return formulas;
  }

  Future<List<PreparationFormulaVariant>> preparationFormulaVariants({
    required String productCode, required String materialId, bool savedOnly = false,
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants').replace(queryParameters: {
      'product_code': productCode.trim(), 'material_id': materialId.trim(),
      if (savedOnly) 'saved_only': 'true',
      if (orderId.trim().isNotEmpty) 'order_id': orderId.trim(),
    });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _get(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    if (data['variants'] is! List) {
      throw const MobileApiException(code: 'preparation_invalid_response', message: 'Shnek variantlari yuklanmadi');
    }
    return (data['variants'] as List).map((v) => PreparationFormulaVariant.fromJson(
        Map<String, dynamic>.from(v as Map))).toList();
  }

  Future<PreparationFormulaVariant> preparationSelectFormulaVariant({
    required String productCode,
    required String materialId,
    required String variantId,
    required String orderId,
    String? recipeKey,
  }) =>
      _writePreparationFormulaVariant(
        productCode: productCode, materialId: materialId, variantId: variantId,
        orderId: orderId, recipeKey: recipeKey,
      );

  Future<PreparationFormulaVariant> preparationRenameFormulaVariant({
    required String productCode,
    required String materialId,
    required String variantId,
    required String name,
    String orderId = '',
  }) =>
      _writePreparationFormulaVariant(
        productCode: productCode, materialId: materialId, variantId: variantId,
        orderId: orderId, name: name,
      );

  Future<PreparationFormulaVariant> _writePreparationFormulaVariant({
    required String productCode,
    required String materialId,
    required String variantId,
    required String orderId,
    String? recipeKey,
    String? name,
  }) async {
    final scope = _preparationStorageKey();
    final path = name == null ? 'formula-variants/order' : 'formula-variants';
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/$path')
        .replace(queryParameters: {
      'product_code': productCode.trim(),
      'material_id': materialId.trim(),
      'variant_id': variantId,
      if (orderId.isNotEmpty) 'order_id': orderId,
      if (recipeKey != null) 'recipe_key': recipeKey,
    });
    void checkScope() {
      if (_preparationStorageKey() != scope) {
        throw const MobileApiException(
          code: 'account_changed',
          message: 'Akkaunt o‘zgargan. Sahifani qayta oching',
        );
      }
    }

    final response = await _sendAuthorized(() {
      checkScope();
      final headers = _headers(requireToken());
      if (name == null) return _post(uri, headers: headers);
      return _patch(
        uri,
        headers: headers..['Content-Type'] = 'application/json',
        body: jsonEncode({'name': name}),
      );
    });
    checkScope();
    final data = _preparationResponse(response);
    if (data['id'] != variantId ||
        data['name'] is! String ||
        (data['name'] as String).isEmpty ||
        (orderId.isNotEmpty && data['revision_id'] is! num)) {
      throw const MobileApiException(
        code: 'preparation_invalid_response',
        message: 'Shnek formulasi saqlangani tasdiqlanmadi. Ro‘yxatni yangilang',
      );
    }
    return PreparationFormulaVariant.fromJson(data);
  }

  Future<PreparationFormulaVariant> preparationCreateFormulaVariant({
    required String productCode, required String materialId,
    required String name, required String requestId,
  }) async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _post(Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants'),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({'product_code': productCode.trim(), 'material_id': materialId.trim(),
          'name': name, 'request_id': requestId}));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    if (data['id'] is! String || (data['id'] as String).isEmpty || data['name'] != name
        || data['product_code'] != productCode.trim() || data['material_id'] != materialId.trim()) {
      throw const MobileApiException(code: 'preparation_invalid_response', message: 'Shnek varianti saqlangani tasdiqlanmadi. Ro‘yxatni yangilang');
    }
    return PreparationFormulaVariant.fromJson(data);
  }

  Future<PreparationFormulaVariant> preparationReuseFormulaVariant({
    required String productCode,
    required String materialId,
    required String sourceVariantId,
    String orderId = '',
  }) async {
    final key = _preparationStorageKey();
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _post(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants/reuse')
            .replace(queryParameters: {
              if (orderId.trim().isNotEmpty) 'order_id': orderId.trim(),
            }),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({
          'product_code': productCode.trim(),
          'material_id': materialId.trim(),
          'source_variant_id': sourceVariantId.trim(),
        }),
      );
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    if (data['id'] is! String || (data['id'] as String).isEmpty ||
        data['name'] is! String || (data['name'] as String).trim().isEmpty ||
        data['product_code'] != productCode.trim() ||
        data['material_id'] != materialId.trim()) {
      throw const MobileApiException(
        code: 'preparation_invalid_response',
        message: 'Shnek varianti qo‘shilgani tasdiqlanmadi. Ro‘yxatni yangilang',
      );
    }
    return PreparationFormulaVariant.fromJson(data);
  }

  Future<void> preparationRemoveFormulaVariantFromOrder({
    required String orderId,
    required String productCode,
    required String materialId,
    required String variantId,
  }) async {
    final key = _preparationStorageKey();
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/preparation/formula-variants/order')
        .replace(queryParameters: {
          'order_id': orderId.trim(), 'product_code': productCode.trim(),
          'material_id': materialId.trim(), 'variant_id': variantId.trim(),
        });
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
      return _delete(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    if (data['removed'] != true || data['order_id'] != orderId.trim() ||
        data['variant_id'] != variantId.trim()) {
      throw const MobileApiException(code: 'preparation_invalid_response',
          message: 'Shnek varianti olib tashlangani tasdiqlanmadi. Ro‘yxatni yangilang');
    }
  }

  /// Order qatlamlaridagi homashyolar — faqat o'ziga biriktirilganlari qaytadi.
  /// Formula tugmasi uchun: bu orderning qaysi homashyosi so'raladi.
  Future<List<PreparationResponsibility>> preparationOrderMaterials(
    String orderId,
  ) async {
    final id = orderId.trim();
    if (id.isEmpty) {
      throw const MobileApiException(
          code: 'preparation_invalid', message: 'Order topilmadi');
    }
    final key = _preparationStorageKey();
    final uri = Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/preparation/order-materials')
        .replace(queryParameters: {'order_id': id});
    final response = await _sendAuthorized(() {
      if (_preparationStorageKey() != key) {
        throw StateError('Akkaunt o‘zgargan');
      }
      return _get(uri, headers: _headers(requireToken()));
    });
    if (_preparationStorageKey() != key) throw StateError('Akkaunt o‘zgargan');
    final data = _preparationResponse(response);
    final raw = data['materials'];
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          PreparationResponsibility.fromJson(
              Map<String, dynamic>.from(e)),
    ];
  }

  /// Bola ombor ochish: ota ombor ostiga yangi ichki ombor.
  /// Qaytgach snapshot yangilanadi — yangi ombor filtrda chiqadi.
  Future<String> preparationCreateWarehouse({
    required String name,
    required String parent,
  }) async {
    return _preparationWarehouseMutation('POST', {
      'name': name.trim(), 'parent_warehouse': parent.trim(),
    });
  }

  /// Admin: tayyorlov masterining javobgar homashyolari ro'yxati.
  /// Faqat admin roliga — tayyorlov masteri o'z snapshot'idan ko'radi.
  Future<List<PreparationResponsibility>> preparationResponsibilities(
    String principalRef,
  ) async {
    final ref = principalRef.trim();
    if (ref.isEmpty) {
      throw const MobileApiException(
          code: 'preparation_invalid', message: 'Foydalanuvchi topilmadi');
    }
    final response = await _sendAuthorized(() => _get(
        Uri.parse(
                '${MobileApi.baseUrl}/v1/mobile/admin/preparation/responsibilities')
            .replace(queryParameters: {'principal_ref': ref}),
        headers: _headers(requireToken())));
    final data = _preparationResponse(response);
    final raw = data['materials'];
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          PreparationResponsibility.fromJson(
              Map<String, dynamic>.from(e)),
    ];
  }

  /// Admin: tayyorlov masteriga homashyo (calculate-material id) biriktirish.
  Future<PreparationResponsibility> preparationAssignResponsibility({
    required String principalRef,
    required String materialId,
  }) async {
    final response = await _sendAuthorized(() => _post(
        Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/admin/preparation/responsibilities'),
        headers: _headers(requireToken())
          ..['Content-Type'] = 'application/json',
        body: jsonEncode({
          'principal_ref': principalRef.trim(),
          'material_id': materialId.trim(),
        })));
    final data = _preparationResponse(response);
    return PreparationResponsibility(
      materialId: (data['material_id'] as String? ?? '').trim(),
      materialName: (data['material_name'] as String? ?? '').trim(),
    );
  }

  /// Admin: tayyorlov masteridan homashyo biriktirishni olib tashlash.
  Future<void> preparationUnassignResponsibility({
    required String principalRef,
    required String materialId,
  }) async {
    final response = await _sendAuthorized(() => _delete(
        Uri.parse(
                '${MobileApi.baseUrl}/v1/mobile/admin/preparation/responsibilities')
            .replace(queryParameters: {
          'principal_ref': principalRef.trim(),
          'material_id': materialId.trim(),
        }),
        headers: _headers(requireToken())));
    _preparationResponse(response);
  }
}

Map<String, dynamic> _preparationResponse(http.Response response) {
  Map<String, dynamic>? data;
  try {
    data = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  } catch (_) {/* Keep retry key on a corrupt success response. */}
  if (response.statusCode != 200 || data == null) {
    throw MobileApiException(
        code: 'preparation_request_failed',
        statusCode: response.statusCode,
        message: data?['error'] as String? ??
            'Tayyorlov ma’lumotlari olinmadi. Qayta urinib ko‘ring');
  }
  return data;
}
