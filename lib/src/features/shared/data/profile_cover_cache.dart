import '../models/app_models.dart';
import 'profile_image_cache_key.dart';

import 'package:flutter/foundation.dart';

class ProfileCoverCache {
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static final Map<String, Uint8List> _memory = {};

  static Future<Uint8List?> getCached(SessionProfile profile) async {
    return _memory[profileImageCacheKey(profile)];
  }

  static Future<Uint8List?> cacheFromBytes(
    SessionProfile profile,
    List<int> bytes,
  ) async {
    if (profile.ref.trim().isEmpty || bytes.isEmpty) {
      return null;
    }
    _memory[profileImageCacheKey(profile)] = Uint8List.fromList(bytes);
    _bumpRevision();
    return Uint8List.fromList(bytes);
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
    _bumpRevision();
  }

  static void _bumpRevision() {
    revision.value = revision.value + 1;
  }
}
