part of 'mobile_api.dart';

enum _JsonMethod { get, put, post }

/// Transport for mobile endpoints with a 200 JSON response. Keep paths,
/// model conversion, test data and domain errors in their owning extensions.
extension _MobileJsonRequests on MobileApi {
  Future<List<T>> _getJsonList<T>(
    String path, {
    required T Function(Map<String, dynamic>) decode,
    required String failure,
  }) async {
    final response = await _sendAuthorized(() => _get(
          Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path'),
          headers: _headers(requireToken()),
        ));
    if (response.statusCode != 200) throw Exception(failure);
    final items = await decodeJsonListPayload(response.body);
    return items.map((item) => decode(item as Map<String, dynamic>)).toList();
  }

  Future<T> _requestJsonObject<T>(
    _JsonMethod method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    required T Function(Map<String, dynamic>) decode,
    required Exception Function(http.Response) onError,
  }) async {
    final response = await _sendAuthorized(() {
      // Rebuild headers on a session refresh, including bodyless POSTs.
      final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/$path')
          .replace(queryParameters: query);
      final headers = _headers(requireToken());
      final encoded = body == null ? null : jsonEncode(body);
      if (encoded != null) headers['Content-Type'] = 'application/json';
      return switch (method) {
        _JsonMethod.get => _get(uri, headers: headers),
        _JsonMethod.put => _put(uri, headers: headers, body: encoded),
        _JsonMethod.post => _post(uri, headers: headers, body: encoded),
      };
    });
    if (response.statusCode != 200) throw onError(response);
    return decode(jsonDecode(response.body) as Map<String, dynamic>);
  }
}
