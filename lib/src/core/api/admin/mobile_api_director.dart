part of '../mobile_api.dart';

extension MobileApiDirector on MobileApi {
  Future<Map<String, dynamic>> _directorRequest(
      String path, Map<String, String> params, String scope,
      {Map<String, dynamic>? section}) async {
    void check() {
      if (currentSessionReadScope() != scope ||
          AppSession.instance.profile?.role != UserRole.director ||
          !AppSession.instance.can('director.access')) {
        throw StateError('Director sessiyasi o‘zgargan');
      }
    }

    final response = await _sendAuthorized(() {
      check();
      final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path')
          .replace(queryParameters: params);
      final headers = _headers(requireToken());
      if (section == null) return _get(uri, headers: headers);
      return _post(uri,
          headers: headers..['Content-Type'] = 'application/json',
          body: jsonEncode(section));
    });
    check();
    return _preparationResponse(response);
  }

  Future<SessionProfile> qadoqWorkspace(String scope) async {
    final data = await _directorRequest('director/qadoq', const {}, scope);
    final director = AppSession.instance.profile!;
    if (data['ref'] != director.ref) throw StateError('Director mos kelmadi');
    return director.copyWith(
      role: UserRole.brigader,
      capabilities: List<String>.from(data['capabilities'] as List),
    );
  }

  Future<PreparationWorkspace> preparationWorkspace(
      String scope, String sectionId, String masterRef) async {
    final data = await _directorRequest('director/preparation/workspace',
        {'section_id': sectionId, 'master_ref': masterRef}, scope);
    final master = SessionProfile.fromJson(data);
    if (master.ref != masterRef) throw StateError('Master mos kelmadi');
    return PreparationWorkspace(sectionId, master);
  }

  Future<Map<String, dynamic>> productionSections(String scope) =>
      _directorRequest('director/sections', const {}, scope);

  Future<Map<String, dynamic>> saveProductionSection(
      String scope, Map<String, dynamic> input) async {
    final response = await _directorRequest(
        'director/sections', const {}, scope,
        section: input);
    if (response['saved'] != true) throw StateError('Bo‘lim saqlanmadi');
    return response['section'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> managementRows(String path,
      {int days = 30, bool staff = false, void Function(Map<String, String>)? onSections}) async {
    final scope = currentSessionReadScope();
    final query = {'days': '$days', if (staff) 'staff': 'true'};
    final data = path.startsWith('people/')
        ? await _peopleRequest(path, scope, query: query)
        : await _directorRequest(path, query, scope);
    if (data['sections'] case final Map values) {
      onSections?.call(Map<String, String>.from(values));
    }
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
      PreparationSnapshot.fromJson(await _directorRequest(
          'director/preparation',
          {'master_ref': master},
          currentSessionReadScope()));

  Future<List<AdminRawMaterialStockEntry>> directorStock() async {
    final scope = currentSessionReadScope();
    final items = <AdminRawMaterialStockEntry>[];
    final cursors = <String>{};
    String after = '';
    while (true) {
      final page =
          await _directorRequest('director/stock', {'after': after}, scope);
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
