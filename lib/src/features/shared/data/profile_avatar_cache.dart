import 'dart:async';
import '../../shared/models/app_models.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import 'profile_image_cache_key.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ProfileAvatarCache {
  static const Duration _downloadTimeout = Duration(seconds: 8);
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static http.Client? debugHttpClient;
  static final Map<String, _CachedAvatar> _memory = {};
  static final Map<String, Future<Uint8List?>> _inflight = {};

  static Future<Uint8List?> getCached(SessionProfile profile) async {
    final cached = _memory[profileImageCacheKey(profile)];
    return cached?.url == profile.avatarUrl ? cached?.bytes : null;
  }

  static Future<Uint8List?> cacheFromBytes(
    SessionProfile profile,
    List<int> bytes,
    String filename,
  ) async {
    if (profile.ref.trim().isEmpty || bytes.isEmpty) {
      return null;
    }
    final cachedBytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    _memory[profileImageCacheKey(profile)] = _CachedAvatar(
      url: profile.avatarUrl,
      bytes: cachedBytes,
    );
    _bumpRevision();
    return cachedBytes;
  }

  static Future<Uint8List?> ensureCached(SessionProfile profile) async {
    if (profile.avatarUrl.trim().isEmpty) {
      return null;
    }
    final cached = await getCached(profile);
    if (cached != null) {
      return cached;
    }

    final requestKey = '${profileImageCacheKey(profile)}|${profile.avatarUrl}';
    final current = _inflight[requestKey];
    if (current != null) {
      return current;
    }
    final future = refreshFromUrl(profile);
    _inflight[requestKey] = future;
    future.whenComplete(() {
      if (identical(_inflight[requestKey], future)) {
        _inflight.remove(requestKey);
      }
    });
    return future;
  }

  static Future<Uint8List?> refreshFromUrl(SessionProfile profile) async {
    if (profile.avatarUrl.trim().isEmpty) return null;
    final session = AppSession.instance;
    final token = session.token;
    final scope = currentSessionReadScope();
    bool current() =>
        token == session.token && scope == currentSessionReadScope();
    var bytes = await _download(profile.avatarUrl);
    if (bytes == null &&
        current() &&
        token != null &&
        session.profile?.role == profile.role &&
        session.profile?.ref == profile.ref) {
      try {
        final fresh =
            await MobileApi.instance.profile(onlyWhenApparatusChanged: true);
        if (!current() ||
            fresh.role != profile.role ||
            fresh.ref != profile.ref ||
            fresh.avatarUrl.trim().isEmpty) {
          return null;
        }
        bytes = await _download(fresh.avatarUrl);
      } catch (_) {
        return null;
      }
    }
    if (bytes == null || !current()) return null;
    return cacheFromBytes(profile, bytes, profile.avatarUrl);
  }

  static Future<Uint8List?> _download(String url) async {
    try {
      final uri = Uri.parse(url);
      final response = await (debugHttpClient?.get(uri) ?? http.get(uri))
          .timeout(_downloadTimeout);
      return response.statusCode == 200 && response.bodyBytes.isNotEmpty
          ? response.bodyBytes
          : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearForProfile(SessionProfile profile) async {
    if (profile.ref.trim().isEmpty) {
      return;
    }
    _memory.remove(profileImageCacheKey(profile));
    _bumpRevision();
  }

  static Future<void> clearAll() async {
    if (_memory.isEmpty) {
      return;
    }
    _memory.clear();
    _inflight.clear();
    _bumpRevision();
  }

  static void _bumpRevision() {
    revision.value = revision.value + 1;
  }
}

class _CachedAvatar {
  const _CachedAvatar({required this.url, required this.bytes});

  final String url;
  final Uint8List bytes;
}
