part of '../mobile_api.dart';

class RawSplitResync implements Exception {
  const RawSplitResync();
}

extension RawSplitLive on MobileApi {
  Stream<RawSplitSnapshot> rawSplitLive(RawSplitSnapshot baseline) {
    var current = baseline;
    return _productionMapDecodedLive(() {
      if (AppSession.instance.profile?.role != UserRole.tayyorlovIshchisi ||
          !baseline.supportsDelta) {
        throw const MobileApiException(
            code: 'forbidden', message: 'Rezka navbati yopiq', statusCode: 403);
      }
      return privateLiveUri('/v1/mobile/raw-material-split/live', {
        'epoch': baseline.epoch,
        'scope': baseline.scope,
        'rev': baseline.revision.toString(),
      });
    }, (event) {
      try {
        return current = current.applyLiveEvent(event);
      } on MobileApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) rethrow;
        throw const RawSplitResync();
      } catch (_) {
        throw const RawSplitResync();
      }
    });
  }
}

extension RawSplitDelta on RawSplitSnapshot {
  RawSplitSnapshot applyLiveEvent(Map<String, dynamic> event) {
    if (event['status'] == 401 || event['status'] == 403) {
      throw MobileApiException(
          code: 'raw_split_live_denied',
          message: 'Rezka navbati yopiq',
          statusCode: event['status'] as int);
    }
    if (!supportsDelta || event['protocol'] != 'state_delta_v2') {
      throw const RawSplitResync();
    }
    if (event['type'] == 'state_ready') {
      final ready = AdminProductionMapLiveStateReady.fromJson(event);
      if (!ready.resync &&
          ready.recovered &&
          ready.epoch == epoch &&
          ready.scope == scope &&
          ready.revision == revision) {
        return this;
      }
      throw const RawSplitResync();
    }
    if (event['type'] != 'state_delta') throw const RawSplitResync();
    final delta = AdminProductionMapLiveStateDelta._decode(event,
        fields: const {'queue', 'history', 'sequences'});
    if (delta.epoch != epoch ||
        delta.scope != scope ||
        delta.baseRevision != revision ||
        delta.revision <= revision) {
      throw const RawSplitResync();
    }
    final orders = _applyProductionMapSequencePatch({
      'queue': queue!.map((row) => row.stockId).toList(),
      'history': history.map((row) => row.id).toList(),
    }, delta.patch['sequences'], compact: true);
    if (orders.length != 2) throw const RawSplitResync();

    List<T> update<T>(String field, List<T> before, String Function(T) id,
        T Function(Map<String, dynamic>) decode) {
      final ids = orders[field];
      final rows = _applyProductionMapFieldPatch<T>(
          {for (final row in before) id(row): row},
          delta.patch[field],
          (value) => decode(_productionMapPatchObject(value)));
      if (ids == null ||
          rows.length != ids.length ||
          ids.toSet().length != ids.length ||
          ids.any(
              (key) => !rows.containsKey(key) || id(rows[key] as T) != key)) {
        throw const RawSplitResync();
      }
      return [for (final key in ids) rows[key] as T];
    }

    return RawSplitSnapshot.updated(this,
        revision: delta.revision,
        queue: update<RawSplitRoll>(
            'queue', queue!, (row) => row.stockId, RawSplitRoll.fromJson),
        history: update<RawSplitResult>(
            'history', history, (row) => row.id, RawSplitResult.fromJson));
  }
}
