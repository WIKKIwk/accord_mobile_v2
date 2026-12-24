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
