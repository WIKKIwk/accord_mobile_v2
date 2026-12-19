import 'dart:collection';
import 'dart:convert';

import 'package:deltasync/deltasync.dart';
import 'package:deltasync/patch.dart';

/// The outer Accord cursor has already been checked. This local cursor only
/// tracks immutable status pages within one apparatus or order.
class _StatusMap extends MapBase<String, String> {
  _StatusMap(this._view, this._positions);

  final DeltaView _view;
  final Map<String, int> _positions;

  factory _StatusMap.snapshot(Map<String, String> values) {
    final positions = <String, int>{};
    final rows = <RowData>[];
    values.forEach((id, state) {
      positions[id] = rows.length;
      rows.add({'id': id, 'state': state});
    });
    return _StatusMap(
        DeltaView.decode(jsonEncode({
          'v': 1,
          'cursor': {
            'epoch': [0, 0, 0, 0],
            'rev': 1
          },
          'rows': rows,
        })),
        positions);
  }

  Map<String, String> updateStates(
      Object? raw, String Function(Object?) decode) {
    // A membership change also changes iteration order. Build a new index
    // only at that boundary, sharing it across ordinary status changes.
    if (raw is! Map ||
        raw['remove'] is! List ||
        (raw['remove'] as List).isNotEmpty ||
        raw['upsert'] is! Map ||
        !(raw['upsert'] as Map).keys.every(_positions.containsKey)) {
      return _index(applyMapPatch(this, raw, decode));
    }
    final edits = applyMapPatch<String>(const {}, raw, decode);
    if (edits.isEmpty) return this;
    final next = DeltaView.decode(
        jsonEncode({
          'v': 1,
          'base': _view.revision,
          'cursor': {..._view.cursor, 'rev': _view.revision + 1},
          'changes': [
            {
              'set': {
                for (final e in edits.entries) e.key: {'state': e.value}
              }
            }
          ],
        }),
        previous: _view);
    return _StatusMap(next, _positions);
  }

  @override
  Iterable<String> get keys => _positions.keys;
  @override
  int get length => _positions.length;
  @override
  String? operator [](Object? key) {
    final i = _positions[key];
    return i == null ? null : _view.rows[i]['state'] as String;
  }

  @override
  void operator []=(String key, String value) =>
      throw UnsupportedError('Immutable status view');
  @override
  void clear() => throw UnsupportedError('Immutable status view');
  @override
  String? remove(Object? key) =>
      throw UnsupportedError('Immutable status view');
}

// Include even the smallest worker window (5). Tiny stage maps need no index.
Map<String, String> _index(Map<String, String> values) =>
    values.length < 5 ? values : _StatusMap.snapshot(values);

Map<String, Map<String, String>> applyStatusPatch(
    Map<String, Map<String, String>> before,
    Object? raw,
    String Function(Object?) decode) {
  if (raw == null) return before;
  if (raw is! Map || raw['scopes'] is! Map || raw['remove'] is! List) {
    throw const FormatException('invalid nested state patch');
  }
  final next = Map.of(before);
  for (final scope in raw['remove'] as List) {
    if (scope is! String || scope.isEmpty) {
      throw const FormatException('invalid removed scope');
    }
    next.remove(scope);
  }
  for (final entry in (raw['scopes'] as Map).entries) {
    final scope = entry.key;
    if (scope is! String || scope.isEmpty) {
      throw const FormatException('invalid updated scope');
    }
    final old = before[scope] ?? const <String, String>{};
    next[scope] = old is _StatusMap
        ? old.updateStates(entry.value, decode)
        : _index(applyMapPatch(old, entry.value, decode));
  }
  return next;
}
