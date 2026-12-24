part of '../mobile_api.dart';

extension MobileApiDirector on MobileApi {
  Future<Map<String, dynamic>> _directorRead(
      String path, Map<String, String> params, String scope) async {
    void check() {
      if (currentSessionReadScope() != scope ||
          AppSession.instance.profile?.role != UserRole.director ||
          !AppSession.instance.can('director.access')) {
        throw StateError('Director sessiyasi o‘zgargan');
      }
    }

    final response = await _sendAuthorized(() {
      check();
      return _get(
          Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path')
              .replace(queryParameters: params),
          headers: _headers(requireToken()));
    });
    check();
    return _preparationResponse(response);
  }

  Future<List<Map<String, dynamic>>> managementRows(String path,
      {int days = 30}) async {
    final scope = currentSessionReadScope();
    final query = {'days': '$days'};
    final data = path.startsWith('people/')
        ? await _peopleRequest(path, scope, query: query)
        : await _directorRead(path, query, scope);
    return (data['items'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> _peopleRequest(String path, String scope,
      {Map<String, String>? query, Map<String, dynamic>? body}) async {
    void check() {
      final session = AppSession.instance;
      final allowed =
          session.profile?.role == UserRole.hr && session.can('hr.access') ||
              body == null &&
                  session.profile?.role == UserRole.director &&
                  session.can('director.access');
      if (!allowed || currentSessionReadScope() != scope) {
        throw StateError('Sessiya o‘zgargan');
      }
    }

    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path')
        .replace(queryParameters: query);
    final res = await _sendAuthorized(() {
      check();
      final headers = _headers(requireToken());
      if (body == null) return _get(uri, headers: headers);
      return _post(uri,
          headers: headers..['Content-Type'] = 'application/json',
          body: jsonEncode(body));
    });
    check();
    if (res.statusCode == 409) {
      throw StateError('Ma’lumot o‘zgargan. Ro‘yxatni yangilang.');
    }
    return _preparationResponse(res);
  }

  Future<void> savePeopleRecord(String scope, Map<String, dynamic> data,
      {bool incident = false}) async {
    final result = await _peopleRequest(
        incident ? 'people/incident' : 'people/card', scope,
        body: data);
    if (result['saved'] != true) throw StateError('Saqlash tasdiqlanmadi');
  }

  Future<PreparationSnapshot> directorPreparation(String master) async =>
      PreparationSnapshot.fromJson(await _directorRead('director/preparation',
          {'master_ref': master}, currentSessionReadScope()));

  Future<List<AdminRawMaterialStockEntry>> directorStock() async {
    final scope = currentSessionReadScope();
    final items = <AdminRawMaterialStockEntry>[];
    final cursors = <String>{};
    String after = '';
    while (true) {
      final page =
          await _directorRead('director/stock', {'after': after}, scope);
      final rows = page['items'] as List;
      for (final row in rows) {
        items.add(
            AdminRawMaterialStockEntry.fromJson(row as Map<String, dynamic>));
      }
      if (page['has_more'] != true) return items;
      if (rows.isEmpty ||
          items.last.id.isEmpty ||
          !cursors.add(items.last.id)) {
        throw const FormatException('Ombor sahifasi noto‘g‘ri');
      }
      after = items.last.id;
    }
  }
}
