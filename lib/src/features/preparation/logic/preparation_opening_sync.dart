import 'dart:async';

import '../../../core/api/mobile_api.dart';
import '../../../core/realtime/live_upgrade_failure.dart';
import '../../../core/realtime/sequence_delta.dart';
import '../../../core/realtime/worker_live_connection.dart';

typedef OpeningRow = Map<String, dynamic>;
typedef OpeningFeed = Stream<OpeningRow> Function(String? cursor);

const _invalid =
    FormatException('Opening WIP sinxronlash ma’lumoti mos kelmadi');

String _id(dynamic value) {
  if (value is! String || value.isEmpty) throw _invalid;
  return value;
}

List<OpeningRow> _rows(dynamic raw, String key) {
  if (raw is! List) throw _invalid;
  final ids = <String>{};
  return [
    for (final row in raw)
      if (row is OpeningRow &&
          ids.add(_id(row['sync_id'])) &&
          row['width_mm'] is num &&
          row['micron'] is num &&
          (key == 'orders'
              ? row['remaining_m'] is num &&
                  row['total_m'] is num &&
                  row['order_id'] is String &&
                  row['material_id'] is String &&
                  (row['roll_limit_m'] == null || row['roll_limit_m'] is num)
              : row['barcode'] is String &&
                  row['metres'] is num &&
                  row['kg'] is num &&
                  (row['astatka_m'] == null || row['astatka_m'] is num)))
        row
      else
        throw _invalid
  ];
}

List<OpeningRow> _patch(List<OpeningRow> old, OpeningRow patch, String key) {
  final byId = {for (final row in old) _id(row['sync_id']): row};
  final ids = patch['edit'] == null
      ? (patch['ids'] as List).map(_id).toList()
      : applySequenceEdit(byId.keys.toList(), patch['edit']);
  final added = _rows(patch['upserts'], key);
  for (final row in added) {
    final id = _id(row['sync_id']);
    if (byId.containsKey(id)) throw _invalid;
    byId[id] = row;
  }
  final unique = ids.toSet();
  if (unique.length != ids.length ||
      added.any((row) => !unique.contains(row['sync_id']))) {
    throw _invalid;
  }
  return [for (final id in ids) byId[id] ?? (throw _invalid)];
}

// A cursor identifies both lists and the warehouse selection together. Never
// advance it after applying only part of a frame.
OpeningRow openingWindow(OpeningRow? previous, OpeningRow frame) {
  try {
    final cursor = _id(frame['cursor']);
    if (frame['type'] == 'snapshot') {
      if (frame['astatka_limit_m'] is! num) throw _invalid;
      return {
        ...frame,
        'warehouses': List<String>.from(frame['warehouses']),
        for (final key in ['orders', 'rolls']) key: _rows(frame[key], key)
      };
    }
    if (previous == null) throw _invalid;
    if (cursor == previous['cursor'] &&
        (frame['type'] == 'unchanged' || frame['type'] == 'delta')) {
      return previous;
    }
    if (frame['type'] != 'delta' ||
        frame['base_cursor'] != previous['cursor']) {
      throw _invalid;
    }
    return {
      ...previous,
      'cursor': cursor,
      if (frame.containsKey('warehouses'))
        'warehouses': List<String>.from(frame['warehouses']),
      for (final key in ['orders', 'rolls'])
        if (frame.containsKey(key))
          key: _patch(
              previous[key] as List<OpeningRow>, frame[key] as OpeningRow, key)
    };
  } catch (_) {
    throw _invalid;
  }
}

class OpeningWipSync {
  final _cache = WorkerWindowCache('preparation-opening-wip-v1');
  final _connection = WorkerLiveConnection();
  OpeningRow? _window;
  int _generation = 0;
  bool _following = false;
  bool _denied = false;
  String? get cursor => _window?['cursor'] as String?;

  Future<OpeningRow?> restore() async {
    await _cache.restore((page) => _window = openingWindow(null, page));
    return _window;
  }

  OpeningRow accept(OpeningRow frame) {
    final next = openingWindow(_window, frame);
    if (!identical(next, _window)) {
      _window = next;
      _cache.save(next);
    }
    return next;
  }

  void stop() {
    _generation++;
    _following = false;
    _connection.stop();
  }

  void discard() {
    _window = null;
    _cache.discard();
  }

  void follow({
    required OpeningFeed source,
    required bool Function() active,
    required void Function(OpeningRow) apply,
    required void Function(bool denied) disconnected,
  }) {
    if (_following || !active() || _denied) return;
    _following = true;
    final generation = ++_generation;
    bool valid() => generation == _generation && active();
    unawaited(_connection.watch<OpeningRow>(
      active: valid,
      source: () => source(cursor).map((frame) {
        if (!valid()) throw _invalid;
        if (frame['type'] == 'error') {
          throw MobileApiException(
              code: 'opening_live',
              message: 'Ulanish rad etildi',
              statusCode: frame['status'] as int?);
        }
        return accept(frame);
      }),
      apply: apply,
      onDisconnect: (error) async {
        final status = switch (error) {
          MobileApiException e => e.statusCode,
          LiveUpgradeFailure e => e.status,
          _ => null,
        };
        _denied = status == 401 || status == 403;
        if (_denied || error is FormatException) discard();
        disconnected(_denied);
        return !_denied;
      },
    ));
  }
}
