import 'dart:async';

import 'package:http/http.dart' as http;

import '../../../../core/api/mobile_api.dart';

bool canLookUpOtherProductionSources(Object error) {
  if (error is! MobileApiException) {
    return false;
  }
  return error.code == 'progress_batch_not_found' ||
      error.code == 'progress_batch_not_accepted';
}

Object preferredProgressQrError(Object current, Object fallback) {
  if (!canLookUpOtherProductionSources(current)) {
    return current;
  }
  if (fallback is TimeoutException ||
      fallback is http.ClientException ||
      fallback is FormatException ||
      fallback is TypeError) {
    return fallback;
  }
  if (fallback is MobileApiException &&
      (fallback.statusCode == 401 ||
          fallback.statusCode == 403 ||
          (fallback.statusCode ?? 0) >= 500 ||
          fallback.code == 'unauthorized' ||
          fallback.code == 'forbidden')) {
    return fallback;
  }
  return current;
}

bool isPaddonQrCandidate(String qrPayload) {
  return RegExp(r'^\d{5}$').hasMatch(qrPayload.trim());
}

String progressQrPayload(String rawValue) {
  final trimmed = rawValue.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  final uri = Uri.tryParse(trimmed);
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.pathSegments.isNotEmpty) {
    final queryPayload = (uri.queryParameters['qr_payload'] ??
            uri.queryParameters['progress_qr'] ??
            uri.queryParameters['epc'] ??
            uri.queryParameters['barcode'] ??
            '')
        .trim();
    if (queryPayload.isNotEmpty) {
      return queryPayload;
    }
    return uri.pathSegments.last.trim();
  }
  return trimmed;
}
