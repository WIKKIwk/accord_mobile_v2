part of '../mobile_api.dart';

class AdminReactivationRecloseControl {
  AdminReactivationRecloseControl._(
      {required this.returnMaterials,
      required this.sessionId,
      required this.stageNodeId,
      required this.token,
      required this.workerRole,
      required this.workerRef})
      : _readScope = currentSessionReadScope();

  final List<Map<String, dynamic>> returnMaterials;
  final String sessionId;
  final String stageNodeId;
  final String token;
  final String workerRole;
  final String workerRef;
  final String _readScope;

  static AdminReactivationRecloseControl? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final role = raw['worker_role'];
    if (role is! String ||
        !const {'aparatchi', 'rezka_master'}.contains(role)) {
      return null;
    }
    for (final key in ['session_id', 'stage_node_id', 'token', 'worker_ref']) {
      if (raw[key] is! String || (raw[key] as String).trim().isEmpty) {
        return null;
      }
    }
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(raw['token'] as String) ||
        (raw['session_id'] as String).length > 4096 ||
        (raw['stage_node_id'] as String).length > 512) {
      return null;
    }
    final materials = <Map<String, dynamic>>[];
    final items = raw.containsKey('return_materials')
        ? raw['return_materials']
        : const [];
    if (items is! List) return null;
    final ids = <String>{};
    for (final row in items) {
      if (row is! Map<String, dynamic>) return null;
      for (final key in ['barcode', 'item_code', 'stock_id', 'uom']) {
        if (row[key] is! String || (row[key] as String).trim().isEmpty) {
          return null;
        }
      }
      final qty = row['source_qty'];
      if (row['item_name'] is! String ||
          qty is! num ||
          !qty.isFinite ||
          qty <= 0 ||
          !ids.add(row['stock_id'] as String)) {
        return null;
      }
      materials.add(Map.unmodifiable(row));
    }
    return AdminReactivationRecloseControl._(
        returnMaterials: List.unmodifiable(materials),
        sessionId: raw['session_id'] as String,
        stageNodeId: raw['stage_node_id'] as String,
        token: raw['token'] as String,
        workerRole: role,
        workerRef: raw['worker_ref'] as String);
  }

  bool belongsTo(SessionProfile? profile) =>
      _readScope == currentSessionReadScope() &&
      profile != null &&
      profile.role.isApparatusOperator &&
      profile.ref == workerRef &&
      userRoleToJson(profile.role) == workerRole;
}

extension MobileApiReactivationReclose on MobileApi {
  Future<void> adminRecloseReactivatedWork(
      {required String apparatus,
      required String orderId,
      required AdminReactivationRecloseControl control,
      String? confirmedReturnComment}) async {
    final scope = currentSessionReadScope();
    _requireCanonicalApparatusId(apparatus);
    if (control.returnMaterials.isNotEmpty !=
            (confirmedReturnComment != null) ||
        (confirmedReturnComment?.runes.length ?? 0) > 500 ||
        !control.belongsTo(AppSession.instance.profile) ||
        orderId.trim().isEmpty ||
        orderId.startsWith('training-') ||
        await TestModeController.instance.isEnabled()) {
      throw const MobileApiException(
          code: 'queue_action_not_allowed', message: '');
    }
    final uri = Uri.parse(
        '${MobileApi.baseUrl}/v1/mobile/admin/production-maps/reactivation/reclose');
    final body = jsonEncode({
      'apparatus': apparatus,
      'order_id': orderId,
      'session_id': control.sessionId,
      'stage_node_id': control.stageNodeId,
      'token': control.token,
      if (confirmedReturnComment != null)
        'return_confirmation': {
          'materials': control.returnMaterials,
          'comment': confirmedReturnComment.trim(),
        }
    });
    final response = await _sendAuthorized(() {
      if (scope != currentSessionReadScope() ||
          !control.belongsTo(AppSession.instance.profile)) {
        throw const MobileApiException(
            code: 'session_scope_changed', message: '');
      }
      return _post(uri,
          headers: _headers(requireToken())
            ..['Content-Type'] = 'application/json',
          body: body);
    });
    if (scope != currentSessionReadScope()) {
      throw const MobileApiException(
          code: 'session_scope_changed', message: '');
    }
    if (response.statusCode != 200) {
      throw _adminProductionMapException(response, 'queue_action_not_allowed');
    }
    final payload = jsonDecode(response.body);
    if (payload is! Map || payload['ok'] != true) {
      throw const MobileApiException(
          code: 'queue_action_not_allowed', message: '');
    }
  }
}

class PendingMaterialReturn {
  final String _scope;
  final String id, orderId, apparatus, barcode, itemName, worker, comment, uom;
  final double quantity;

  PendingMaterialReturn._(Map<String, dynamic> row, this._scope)
      : id = row['return_id'] as String,
        orderId = row['order_id'] as String,
        apparatus = row['apparatus'] as String,
        barcode = row['barcode'] as String,
        itemName = row['item_name'] as String,
        worker = row['worker'] as String,
        comment = row['comment'] as String,
        uom = row['uom'] as String,
        quantity = (row['qty'] as num).toDouble() {
    if (id.trim().isEmpty ||
        barcode.trim().isEmpty ||
        !quantity.isFinite ||
        quantity <= 0) {
      throw const FormatException('Invalid material return');
    }
  }
}

extension MobileApiMaterialReturns on MobileApi {
  Future<List<PendingMaterialReturn>> pendingMaterialReturns() async {
    final scope = currentSessionReadScope();
    final value = await _materialReturns(scope, null);
    return [
      for (final row in value['returns'] as List)
        PendingMaterialReturn._(row as Map<String, dynamic>, scope)
    ];
  }

  Future<void> acceptMaterialReturn(PendingMaterialReturn row) async {
    final data = await _materialReturns(row._scope, row.id);
    if (data['ok'] != true) {
      throw const FormatException('Invalid return acknowledgement');
    }
  }

  Future<Map<String, dynamic>> _materialReturns(
      String scope, String? id) async {
    void check() {
      if (scope != currentSessionReadScope() ||
          AppSession.instance.profile?.role != UserRole.materialTaminotchi) {
        throw const MobileApiException(
            code: 'session_scope_changed', message: '');
      }
    }

    check();
    if (await TestModeController.instance.isEnabled()) {
      throw const MobileApiException(
          code: 'queue_action_not_allowed', message: '');
    }
    final url = Uri.parse(
        '${MobileApi.baseUrl}/v1/mobile/admin/production-maps/material-returns${id == null ? '' : '/accept'}');
    final response = await _sendAuthorized(() {
      check();
      final headers = _headers(requireToken());
      if (id == null) return _get(url, headers: headers);
      return _post(url,
          headers: headers..['Content-Type'] = 'application/json',
          body: jsonEncode({'return_id': id}));
    });
    check();
    if (response.statusCode != 200) {
      throw _adminProductionMapException(response, 'queue_action_not_allowed');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
