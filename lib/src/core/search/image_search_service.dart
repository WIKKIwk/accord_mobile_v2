import 'package:image_picker/image_picker.dart';

import '../api/mobile_api.dart';

enum ImageSearchFailure { notConfigured, noResult, invalidImage, server }

class ImageSearchException implements Exception {
  const ImageSearchException(this.failure, [this.detail = '']);

  final ImageSearchFailure failure;
  final String detail;
}

class ImageSearchSuggestion {
  const ImageSearchSuggestion({
    required this.displayQuery,
    required this.backgroundQueries,
    required this.visibleText,
  });

  final String displayQuery;
  final List<String> backgroundQueries;
  final String visibleText;

  factory ImageSearchSuggestion.fromPayload(Map<String, dynamic> payload) {
    final backgroundQueries = _readBackgroundQueries(
      payload['background_queries'],
    );
    final displayQuery = _sanitizeText(payload['display_query']);
    final suggestion = ImageSearchSuggestion(
      displayQuery: displayQuery.isNotEmpty
          ? displayQuery
          : (backgroundQueries.isNotEmpty ? backgroundQueries.first : ''),
      backgroundQueries: backgroundQueries,
      visibleText: _sanitizeText(payload['visible_text']),
    );
    if (suggestion.displayQuery.isEmpty &&
        suggestion.backgroundQueries.isEmpty) {
      throw const ImageSearchException(ImageSearchFailure.noResult);
    }
    return suggestion;
  }

  static List<String> _readBackgroundQueries(Object? raw) {
    if (raw is! List) {
      return const <String>[];
    }
    final values = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      final value = _sanitizeText(entry);
      if (value.isEmpty) {
        continue;
      }
      final key = value.toLowerCase();
      if (!seen.add(key)) {
        continue;
      }
      values.add(value);
    }
    return values;
  }

  static String _sanitizeText(Object? raw) {
    if (raw is! String) {
      return '';
    }
    return raw.trim();
  }
}

class ImageSearchService {
  ImageSearchService._();

  static final ImageSearchService instance = ImageSearchService._();

  final ImagePicker _picker = ImagePicker();

  Future<ImageSearchSuggestion?> pickAndInferSuggestion(
      ImageSource source) async {
    XFile? image;
    try {
      image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      throw const ImageSearchException(ImageSearchFailure.invalidImage);
    }
    if (image == null) {
      return null;
    }

    try {
      final payload = await MobileApi.instance.werkaAiSearchSuggestion(
        bytes: await image.readAsBytes(),
        filename: _normalizedFileName(image.name),
      );
      return ImageSearchSuggestion.fromPayload(payload);
    } on MobileApiException catch (error) {
      throw switch (error.code) {
        'not_configured' =>
          const ImageSearchException(ImageSearchFailure.notConfigured),
        'no_result' => const ImageSearchException(ImageSearchFailure.noResult),
        'invalid_image' =>
          const ImageSearchException(ImageSearchFailure.invalidImage),
        _ => ImageSearchException(ImageSearchFailure.server, error.message),
      };
    }
  }

  String _normalizedFileName(String raw) {
    final value = raw.trim();
    return value.isEmpty ? 'werka-ai-search.jpg' : value;
  }
}
