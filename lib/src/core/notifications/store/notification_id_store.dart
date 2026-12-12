import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../features/shared/models/app_models.dart';
import '../../session/session.dart';

/// Each kind of notification state has its own preference and in-memory map.
abstract class NotificationIdStore extends ChangeNotifier {
  NotificationIdStore(this._prefsKey);

  final String _prefsKey;
  final Map<String, Set<String>> _ids = {};
  bool _loaded = false;

  String? _userKey(SessionProfile? profile) {
    final current = profile ?? AppSession.instance.profile;
    if (current == null) return null;
    return '${current.accessRole?.name ?? 'custom'}:${current.ref}';
  }

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    if (_loaded) return;
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final entry in decoded.entries) {
        _ids[entry.key] = (entry.value as List<dynamic>).cast<String>().toSet();
      }
    }
    _loaded = true;
  }

  @protected
  Set<String> snapshot(SessionProfile? profile) =>
      {...?_ids[_userKey(profile)]};

  @protected
  bool hasIds(SessionProfile? profile) =>
      _ids[_userKey(profile)]?.isNotEmpty ?? false;

  @protected
  Future<void> addIds(SessionProfile? profile, Iterable<String> ids) async {
    final key = _userKey(profile);
    if (key == null) return;
    await load();
    final current = _ids.putIfAbsent(key, () => <String>{});
    final count = current.length;
    current.addAll(_normalized(ids));
    if (current.length != count) await _persist();
  }

  @protected
  Future<Set<String>> removeIds(SessionProfile? profile, Iterable<String> ids,
      {bool retain = false}) async {
    final key = _userKey(profile);
    if (key == null) return <String>{};
    await load();
    final current = _ids[key];
    if (current == null || current.isEmpty) return <String>{};
    final requested = _normalized(ids).toSet();
    final removed = retain
        ? current.difference(requested)
        : current.intersection(requested);
    if (removed.isNotEmpty) {
      current.removeAll(removed);
      if (current.isEmpty) _ids.remove(key);
      await _persist();
    }
    return removed;
  }

  Iterable<String> _normalized(Iterable<String> ids) =>
      ids.map((id) => id.trim()).where((id) => id.isNotEmpty);

  Future<void> clearAll() async {
    _ids.clear();
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      for (final entry in _ids.entries) entry.key: entry.value.toList()..sort(),
    };
    await prefs.setString(_prefsKey, jsonEncode(payload));
    notifyListeners();
  }
}
