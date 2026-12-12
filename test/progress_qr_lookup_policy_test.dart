import 'dart:async';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/logic/progress_qr/lookup_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  const missing =
      MobileApiException(code: 'progress_batch_not_found', message: 'missing');
  const notAccepted = MobileApiException(
      code: 'progress_batch_not_accepted', message: 'rejected');
  const forbidden = MobileApiException(
      code: 'forbidden', message: 'forbidden', statusCode: 403);

  test('URL and manual input keep the same progress QR precedence', () {
    expect(progressQrPayload('  '), '');
    expect(progressQrPayload('  A/B-023  '), 'A/B-023');
    expect(progressQrPayload('https://example.test/scan/12345'), '12345');
    expect(
        progressQrPayload(
            'https://example.test/scan?qr_payload=q&progress_qr=p&epc=e&barcode=b'),
        'q');
    expect(progressQrPayload('https://example.test/scan?epc=e&barcode=b'), 'e');
    expect(progressQrPayload('https://example.test/scan?barcode=%20AZ-12%20'),
        'AZ-12');
  });

  test('only five digits can identify a paddon', () {
    expect(isPaddonQrCandidate(' 00123 '), isTrue);
    for (final other in ['0123', '123456', '12-45']) {
      expect(isPaddonQrCandidate(other), isFalse);
    }
  });

  test('only missing or rejected batches allow WIP and raw material lookups',
      () {
    expect(canLookUpOtherProductionSources(missing), isTrue);
    expect(canLookUpOtherProductionSources(notAccepted), isTrue);
    expect(canLookUpOtherProductionSources(forbidden), isFalse);
    expect(
        canLookUpOtherProductionSources(TimeoutException('timeout')), isFalse);
  });

  test('first actionable failure survives later fallback attempts', () {
    final network = http.ClientException('offline');
    expect(preferredProgressQrError(missing, network), same(network));
    expect(preferredProgressQrError(notAccepted, forbidden), same(forbidden));
    expect(preferredProgressQrError(forbidden, network), same(forbidden));
    expect(preferredProgressQrError(missing, notAccepted), same(missing));
    expect(preferredProgressQrError(network, forbidden), same(network));
  });
}
