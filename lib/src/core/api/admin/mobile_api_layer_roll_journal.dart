part of '../mobile_api.dart';

class LayerRoll {
  LayerRoll.fromJson(Map<String, dynamic> json)
      : layer = json['layer'] as int,
        barcode = json['barcode'] as String,
        material = json['material'] as String,
        micron = json['micron'] as int;
  final int layer, micron;
  final String barcode, material;
}

class LayerRollReading {
  LayerRollReading.fromJson(Map<String, dynamic> json)
      : stage = json['stage_node_id'] as String,
        session = json['session_id'] as String,
        layer = json['layer'] as int,
        revision = json['revision'] as int,
        counterMm = json['counter_mm'] as int,
        usedMm = json['used_mm'] as int?,
        material = json['material'] as String?,
        micron = json['micron'] as int?,
        barcode = json['barcode'] as String?;
  final String session, stage;
  final int layer, revision, counterMm;
  final int? usedMm, micron;
  final String? material, barcode;
}

class LayerRollJournal {
  LayerRollJournal.fromJson(Map<String, dynamic> json)
      : session = json['session_id'] as String?,
        canMount = json['can_mount'] == true,
        canClose = json['can_close'] == true,
        rolls = (json['rolls'] as List)
            .cast<Map<String, dynamic>>()
            .map(LayerRoll.fromJson)
            .toList(),
        readings = (json['readings'] as List)
            .cast<Map<String, dynamic>>()
            .map(LayerRollReading.fromJson)
            .toList();
  final String? session;
  final bool canMount, canClose;
  final List<LayerRoll> rolls;
  final List<LayerRollReading> readings;

  LayerRollReading? latest(int layer) => readings
      .where((r) => r.session == session && r.layer == layer)
      .lastOrNull;
  int totalMm(int layer, {String? stage}) => readings
      .where((r) => r.layer == layer && (stage == null || r.stage == stage))
      .fold(0, (sum, r) => sum + (r.usedMm ?? 0));
}

extension MobileApiLayerRollJournal on MobileApi {
  Future<LayerRollJournal> layerRollJournal(
      {required String order,
      required String apparatus,
      required String stage,
      bool history = false,
      Map<String, dynamic>? mark}) async {
    if (await TestModeController.instance.isEnabled()) {
      if (mark != null) {
        throw const MobileApiException(
            code: 'layer_roll_reading_unavailable', message: 'Demo');
      }
      return LayerRollJournal.fromJson({'rolls': [], 'readings': []});
    }
    final uri = Uri.parse('${MobileApi.baseUrl}/v1/mobile/layer-roll-readings')
        .replace(queryParameters: {
      'order_id': order,
      'apparatus': apparatus,
      'stage_node_id': stage,
      if (history) 'history': 'true',
    });
    final response = await _sendAuthorized(() => mark == null
        ? _get(uri, headers: _headers(requireToken()))
        : _post(uri,
            headers: {
              ..._headers(requireToken()),
              'Content-Type': 'application/json'
            },
            body: jsonEncode(mark)));
    if (response.statusCode != 200) {
      throw _adminProductionMapException(response, 'layer_roll_reading_failed');
    }
    return LayerRollJournal.fromJson(await decodeJsonMapPayload(response.body));
  }
}
