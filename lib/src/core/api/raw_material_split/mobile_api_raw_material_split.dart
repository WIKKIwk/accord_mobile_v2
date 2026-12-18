part of '../mobile_api.dart';

bool _rawSplitSending = false;
bool _rawSplitIssueSending = false;

extension MobileApiRawMaterialSplit on MobileApi {
  String rawSplitScope() {
    final profile = AppSession.instance.profile;
    if (profile == null ||
        profile.ref.isEmpty ||
        (profile.role != UserRole.tayyorlovIshchisi &&
            (profile.role != UserRole.homashyoRezkachi ||
                !profile.hasCapability('raw_material.split')))) {
      throw StateError('Homashyo rezkachisi huquqi kerak');
    }
    return 'raw-material-split.pending.v1:${MobileApi.baseUrl}:${profile.ref}';
  }

  Future<Map<String, dynamic>?> rawSplitPending() async {
    final key = rawSplitScope();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
    return raw == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<Map<String, dynamic>?> rawSplitIssuePending() async {
    final scope = rawSplitScope();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$scope:issue');
    if (rawSplitScope() != scope) throw StateError('Akkaunt o‘zgargan');
    return raw == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  /// Issue reports have their own retry key and cannot be replayed as stock.
  Future<RawSplitIssue> rawSplitReportIssue(
      Map<String, dynamic> payload) async {
    if (_rawSplitIssueSending) throw StateError('Muammo saqlanmoqda');
    _rawSplitIssueSending = true;
    try {
      if (await TestModeController.instance.isEnabled()) {
        throw StateError('Haqiqiy akkaunt kerak');
      }
      final scope = rawSplitScope();
      final key = '$scope:issue';
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      final pending = raw == null
          ? payload
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (jsonEncode(pending) != jsonEncode(payload)) {
        throw StateError('Avval oldingi muammo natijasini tekshiring');
      }
      if (!await prefs.setString(key, jsonEncode(pending))) {
        throw StateError('Muammo so‘rovi saqlanmadi');
      }
      final response = await _sendAuthorized(() {
        if (rawSplitScope() != scope) throw StateError('Akkaunt o‘zgargan');
        return _post(
            Uri.parse(
                '${MobileApi.baseUrl}/v1/mobile/raw-material-split/issues'),
            headers: _headers(requireToken())
              ..['Content-Type'] = 'application/json',
            body: jsonEncode(pending));
      });
      String? code;
      try {
        code = (jsonDecode(response.body) as Map)['code'] as String?;
      } catch (_) {}
      if (response.statusCode >= 400 &&
          response.statusCode < 500 &&
          ['raw_split_invalid', 'raw_split_conflict', 'raw_split_scope']
              .contains(code)) {
        await prefs.remove(key);
      }
      final result = RawSplitIssue.fromJson(_rawSplitResponse(response));
      final command = pending['command'] as Map;
      final outputs = command['outputs'] as List;
      if (result.requestId != command['request_id'] ||
          result.source.barcode != command['source_barcode'] ||
          result.note != (pending['note'] as String).trim() ||
          result.enteredWaste != command['waste_kg'] ||
          result.outputs.length != outputs.length ||
          result.outputs.asMap().entries.any((entry) => entry.value.entries.any(
              (field) =>
                  (outputs[entry.key] as Map)[field.key] != field.value))) {
        throw const FormatException('Boshqa muammoning javobi olindi');
      }
      if (!await prefs.remove(key)) {
        throw StateError('Muammo natijasini qayta tekshiring');
      }
      if (rawSplitScope() != scope) throw StateError('Akkaunt o‘zgargan');
      return result;
    } finally {
      _rawSplitIssueSending = false;
    }
  }

  Future<Map<String, dynamic>> _rawSplitRead(String path,
      [Map<String, String>? query]) async {
    final key = rawSplitScope();
    final response = await _sendAuthorized(() {
      if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
      return _get(
          Uri.parse('${MobileApi.baseUrl}/v1/mobile/raw-material-split/$path')
              .replace(queryParameters: query),
          headers: _headers(requireToken()));
    });
    if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
    return _rawSplitResponse(response);
  }

  Future<RawSplitSnapshot> rawSplitSnapshot({Map<String,String>? window}) async =>
      RawSplitSnapshot.fromJson(await _rawSplitRead('snapshot',window));
  Future<RawSplitRoll> rawSplitSource(String barcode) async {
    final roll = RawSplitRoll.fromJson(
        await _rawSplitRead('source', {'barcode': barcode.trim()}));
    if (roll.revision == null || roll.revision!.isEmpty) {
      throw const FormatException('Rulon versiyasi olinmadi');
    }
    return roll;
  }

  Future<DateTime> rawSplitStart(RawSplitRoll roll, RawSplitGuidedCut? cut) async {
    final scope = rawSplitScope();
    if (await TestModeController.instance.isEnabled()) {
      throw StateError('Haqiqiy akkaunt kerak');
    }
    void checkScope() {
      if (rawSplitScope() != scope ||
          AppSession.instance.profile?.role != UserRole.tayyorlovIshchisi) {
        throw StateError('Akkaunt o‘zgargan');
      }
    }

    final response = await _sendAuthorized(() {
      checkScope();
      return _post(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/raw-material-split/start'),
        headers: _headers(requireToken())..['Content-Type'] = 'application/json',
        body: jsonEncode({
          if (roll.paused) 'resume': true,
          'stock_id': roll.stockId,
          'source_barcode': roll.barcode,
          'expected_revision': roll.revision,
          'guided_apparatus_id': cut?.apparatusId ?? roll.wire['apparatus_id'],
          if (cut?.mode != null) 'cut_mode': cut!.mode,
        }),
      );
    });
    checkScope();
    final data = _rawSplitResponse(response);
    if (data['stock_id'] != roll.stockId || data['started_at'] is! String) {
      throw const FormatException('Ish boshlangani tasdiqlanmadi');
    }
    return DateTime.parse(data['started_at'] as String);
  }

  /// The persisted payload, including its request ID, is the only retry source.
  /// An uncertain response cannot be replaced by a new command.
  Future<RawSplitResult> rawSplitSave(Map<String, dynamic> payload) async {
    if (_rawSplitSending) throw StateError('Saqlash davom etmoqda');
    _rawSplitSending = true;
    try {
      if (await TestModeController.instance.isEnabled()) {
        throw StateError('Haqiqiy akkaunt kerak');
      }
      final key = rawSplitScope();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      final pending = raw == null
          ? Map<String, dynamic>.from(payload)
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (jsonEncode(pending) != jsonEncode(payload)) {
        throw StateError('Avval oldingi operatsiya natijasini tekshiring');
      }
      if (!await prefs.setString(key, jsonEncode(pending))) {
        throw StateError('So‘rov kaliti saqlanmadi');
      }
      final response = await _sendAuthorized(() {
        if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
        return _post(
            Uri.parse(
                '${MobileApi.baseUrl}/v1/mobile/raw-material-split/split'),
            headers: _headers(requireToken())
              ..['Content-Type'] = 'application/json',
            body: jsonEncode(pending));
      });
      String? code;
      try {
        code = (jsonDecode(response.body) as Map)['code'] as String?;
      } catch (_) {}
      if (response.statusCode >= 400 &&
          response.statusCode < 500 &&
          ['raw_split_invalid', 'raw_split_conflict', 'raw_split_scope']
              .contains(code)) {
        await prefs.remove(key);
      }
      // Validate the complete stock result before discarding the durable key.
      final result = RawSplitResult.fromJson(_rawSplitResponse(response));
      if (result.partial != (pending['detach'] == true)) {
        throw const FormatException('Rulon qoldig‘i tasdiqlanmadi');
      }
      if (result.issueId != pending['issue_id']) {
        throw const FormatException('Muammo qaydi bilan saqlash tasdiqlanmadi');
      }
      if (!await prefs.remove(key)) {
        throw StateError('Operatsiya natijasini qayta tekshiring');
      }
      if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
      return result;
    } finally {
      _rawSplitSending = false;
    }
  }

  Future<void> rawSplitPrint(
      {required String splitId,
      required String barcode,
      required String driverUrl,
      required String printer,
      required String printMode}) async {
    final key = rawSplitScope();
    final response = await _sendAuthorized(() {
      if (rawSplitScope() != key) throw StateError('Akkaunt o‘zgargan');
      return _post(
          Uri.parse('${MobileApi.baseUrl}/v1/mobile/raw-material-split/print'),
          headers: _headers(requireToken())
            ..['Content-Type'] = 'application/json',
          body: jsonEncode({
            'split_id': splitId,
            'barcode': barcode,
            'driver_url': driverUrl,
            'printer': printer,
            'print_mode': printMode
          }));
    });
    final result = _rawSplitResponse(response);
    if (result['ok'] != true ||
        result['status'] != 'done' ||
        result['barcode'] != barcode) {
      throw StateError('Chop etish tasdiqlanmadi');
    }
  }
}

Map<String, dynamic> _rawSplitResponse(http.Response response) {
  Map<String, dynamic>? data;
  try {
    data = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  } catch (_) {}
  if (response.statusCode != 200 || data == null) {
    throw MobileApiException(
        code: 'raw_split_request_failed',
        statusCode: response.statusCode,
        message:
            data?['error'] as String? ?? 'Natija olinmadi. Qayta tekshiring.');
  }
  return data;
}
