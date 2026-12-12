import 'dart:async';

import 'package:http/http.dart' as http;

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';

String progressQrErrorMessage(Object? error, AppLocalizations l10n) {
  if (error is TimeoutException) {
    return l10n.productionText('worker.error.network_timeout');
  }
  if (error is http.ClientException) {
    return l10n.productionText('worker.qr.connection');
  }
  if (error is FormatException || error is TypeError) {
    return l10n.productionText('worker.qr.invalid_response');
  }
  if (error is MobileApiException) {
    final code = error.code.trim().toLowerCase();
    if (code == 'order_frozen' && error.orderTitle.trim().isNotEmpty) {
      return l10n.productionText('worker.freeze.named',
          values: {'order': error.orderTitle.trim()});
    }
    final key = switch (code) {
      'unauthorized' => 'worker.qr.session_expired',
      'forbidden' => 'worker.qr.forbidden',
      'order_freeze_requested' => 'worker.qr.freeze_requested',
      'progress_batch_in_use' => 'worker.error.wip_in_use',
      'progress_batch_already_used' => 'worker.error.wip_used',
      'progress_qr_invalid_response' ||
      'progress_qr_validation_missing' ||
      'progress_input_invalid' =>
        'worker.qr.invalid_response',
      'order_not_found' || 'map_not_found' => 'worker.qr.order_unavailable',
      _ => '',
    };
    if (key.isNotEmpty) return l10n.productionText(key);
    if (error.statusCode == 401) {
      return l10n.productionText('worker.qr.session_expired');
    }
    if (error.statusCode == 403) {
      return l10n.productionText('worker.qr.forbidden');
    }
    if ((error.statusCode ?? 0) >= 500) {
      return l10n.productionText('worker.qr.server');
    }
    final specific = l10n.productionErrorMessage(code);
    if (specific.isNotEmpty) return specific;
  }
  return l10n.productionText('worker.qr.lookup_failed');
}
