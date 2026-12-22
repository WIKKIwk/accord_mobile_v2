part of '../mobile_api.dart';

class ProductionReportFile {
  const ProductionReportFile._(
      this._job, this._index, this.filename, this.size, this.worker);
  final String _job;
  final int _index;
  final String filename;
  final int size;
  final String? worker;
}

class ProductionReportBusy implements Exception {}

class ProductionReportExpired implements Exception {}

extension MobileProductionReport on MobileApi {
  Uri _reportUri(String path) => Uri.parse(
      '${MobileApi.baseUrl}/v1/mobile/admin/production-maps/production-report/$path');

  Future<Map<String, dynamic>> _reportRequest(String path,
      [Map<String, Object>? payload]) async {
    final url = _reportUri(path);
    final response = await _sendAuthorized(() => payload == null
        ? _get(url, headers: _headers(requireToken()))
        : _post(url,
            headers: {
              ..._headers(requireToken()),
              'Content-Type': 'application/json'
            },
            body: jsonEncode(payload),
            invalidatesSnapshots: false,
            timeout: const Duration(seconds: 35)));
    if (response.statusCode == 429) throw ProductionReportBusy();
    if (response.statusCode != 200 && response.statusCode != 202) {
      throw _adminProductionMapException(response, 'production_report_failed');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  Future<Set<String>> productionReportOrderIds(
      Map<String, Object> filters) async {
    final result = await _reportRequest('matches', filters);
    return (result['order_ids'] as List).cast<String>().toSet();
  }

  Future<List<ProductionReportFile>> prepareProductionReport(
      Map<String, Object> request,
      {required bool Function() active}) async {
    if (!active()) return [];
    var result = await _reportRequest('exports', request);
    final id = result['id'] as String;
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw const FormatException('Invalid report identifier');
    }
    final elapsed = Stopwatch()..start();
    while (result['status'] == 'preparing') {
      if (!active()) return [];
      if (elapsed.elapsed > const Duration(minutes: 15)) {
        throw TimeoutException('Report generation timed out');
      }
      // The server waits for completion or returns a short progress response.
      result = await _reportRequest('exports/$id');
      if (result['id'] != id) throw const FormatException('Report mismatch');
    }
    if (result['status'] != 'ready') throw StateError('Report failed');
    final files = <ProductionReportFile>[];
    for (final f in (result['files'] as List).cast<Map<String, dynamic>>()) {
      final name = f['name'] as String;
      final size = f['size'] as int;
      if (name.isEmpty ||
          name.contains(RegExp(r'[/\\\x00-\x1f]')) ||
          size <= 0 ||
          f['index'] != files.length ||
          files.length >= 2) {
        throw const FormatException('Invalid report file');
      }
      files.add(ProductionReportFile._(
          id, files.length, name, size, f['worker'] as String?));
    }
    return files;
  }

  Future<Uint8List> downloadProductionReport(ProductionReportFile file) async {
    final url = _reportUri('exports/${file._job}/files/${file._index}');
    final response = await _sendAuthorized(() => _get(url,
        headers: _headers(requireToken()),
        timeout: const Duration(minutes: 2)));
    if (response.statusCode == 404) throw ProductionReportExpired();
    if (response.statusCode != 200 || response.bodyBytes.length != file.size) {
      throw const FormatException('Report download failed');
    }
    return response.bodyBytes;
  }
}
