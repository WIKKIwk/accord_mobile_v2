import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/features/gscale/gscale_mobile_app.dart'
    show ServerPickerPage;
import 'package:accord_mobile_v2/src/features/werka/presentation/werka_qr_preview_screen.dart';
import 'package:accord_mobile_v2/src/features/werka/presentation/widgets/werka_dock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _receipt = <String, dynamic>{
  'warehouse': 'WH-1',
  'accepted_by_display_name': 'Omborchi',
  'accepted_at_unix': 1700000000,
};
WerkaWipPreview _preview({
  bool eligible = true,
  String status = 'waiting',
  String token = 'snapshot-1',
  String paddon = '',
  String qr = 'QR-wip-1',
  List<String> warehouses = const ['WH-1'],
  Map<String, dynamic>? receipt,
}) =>
    WerkaWipPreview.fromJson({
      'batch': {
        'batch_id': 'wip-1',
        'apparatus': 'apparatus:default:asset-010',
        'qr_payload': qr,
        'order_id': 'order-1',
        'label_item_name': 'Mahsulot',
        'wip_status': status,
        'finished_goods_kg': 12.125,
        'finished_goods_meter': 400,
        'current_location': receipt == null ? 'Rezka 1' : 'WH-1',
        'worker_display_name': 'Ishchi',
      },
      'warehouses': warehouses,
      'can_receive': eligible,
      if (paddon.isNotEmpty) ...{
        'paddon_code': paddon,
        'receive_blocked_reason': 'paddon_item_already_assigned',
      },
      'snapshot_token': token,
      'receipt': receipt,
    });

Future<void> _show(
  WidgetTester tester, {
  WerkaWipPreview? preview,
  Future<WerkaQrPreview> Function(String)? load,
  Future<Map<String, dynamic>> Function(WerkaWipPreview, String)? receive,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.runAsync(() async {
    await GlobalMaterialLocalizations.delegate.load(const Locale('uz'));
    await GlobalCupertinoLocalizations.delegate.load(const Locale('uz'));
  });
  await tester.binding.setSurfaceSize(const Size(430, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('uz'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate
    ],
    home: WerkaWipPreviewScreen(
        code: preview?.batch.qrPayload ?? 'QR-wip-1',
        initialPreview: preview ?? _preview(),
        loadPreview: load,
        receive: receive),
  ));
  await tester.pumpAndSettle();
}

Finder get _accept => find.byKey(const ValueKey('werka-wip-receive'));
Finder get _confirm => find.byKey(const ValueKey('werka-wip-confirm'));
Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(_accept);
  await tester.tap(_accept);
  await tester.pumpAndSettle();
  await tester.tap(_confirm);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'long press reprints a palletized roll without receiving it and reuses the printer',
      (tester) async {
    const qr = '400118F24A5321B1D3C111DD';
    const channel = MethodChannel('accord/bluetooth_printer');
    const discovery = EventChannel('accord/bluetooth_printer/discovery');
    const device = {'name': 'XP-P323B', 'address': 'AA:BB:CC:DD:EE:FF'};
    final messenger = tester.binding.defaultBinaryMessenger;
    final labels = <String>[];
    final requests = <http.Request>[];
    var connected = true;
    var receipts = 0;
    AppSession.instance.token = 'werka-token';
    SessionBluetoothPrinter.forget();
    messenger.setMockStreamHandler(discovery,
        MockStreamHandler.inline(onListen: (_, sink) {
      sink.success({'type': 'printer', ...device});
      sink.success({'type': 'complete'});
    }));
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'pairedPrinters') return connected ? [device] : [];
      expect(call.method, 'printLabel');
      labels.add(call.arguments['epc'] as String);
      return {'ok': true};
    });
    addTearDown(() {
      AppSession.instance.token = null;
      SessionBluetoothPrinter.forget();
      messenger.setMockStreamHandler(discovery, null);
      messenger.setMockMethodCallHandler(channel, null);
    });

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await http.runWithClient(() async {
      await _show(tester,
          preview: _preview(eligible: false, paddon: '00925', qr: qr),
          receive: (_, __) async {
        receipts++;
        return _receipt;
      });
      final card = find.byKey(const ValueKey('werka-wip-product'));
      final sheet = find.byType(RpsQrReprintSheet);
      final printButton = find.text('Qayta chop etish');
      expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await tester.longPress(card);
      await tester.pumpAndSettle();
      expect(tester.widget<RpsQrReprintSheet>(sheet).payload, qr);
      expect(find.descendant(of: sheet, matching: find.text('Ishchi')),
          findsOneWidget);
      await tap(printButton);
      expect(requests, isEmpty);
      await tap(find.byIcon(Icons.bluetooth_rounded));
      await tester.pump(const Duration(milliseconds: 400));
      await tap(find.text('XP-P323B'));
      await tester.pumpAndSettle();
      expect(labels, [qr]);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.longPress(find.text('12.125 kg • 400 m'));
      await tester.pumpAndSettle();
      await tap(printButton);
      await tester.pumpAndSettle();
      expect(find.byType(ServerPickerPage), findsNothing);
      expect(labels, [qr, qr]);
      connected = false;
      await tap(printButton);
      expect(find.byType(ServerPickerPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      for (final request in requests) {
        expect(request.url.path, endsWith('/progress-qr/reprint'));
        final body = jsonDecode(request.body);
        expect(body['progress_batch_id'], 'wip-1');
        expect(body['qr_payload'], qr);
        expect(body['print_count'], 1);
      }
      expect(receipts, 0);
    },
        () => MockClient((request) async {
              if (request.method != 'POST') return http.Response('', 404);
              requests.add(request);
              return http.Response(
                  jsonEncode({
                    'ok': true,
                    'batch': {
                      'batch_id': 'wip-1',
                      'qr_payload': qr,
                      'apparatus': 'apparatus:default:asset-010'
                    },
                    'print': {
                      'ok': true,
                      'qr_payload': qr,
                      'label_kind': 'progress',
                      'item_name': 'Mahsulot',
                      'qty': 400,
                      'unit': 'm',
                      'print_count': 1
                    },
                  }),
                  200);
            }));
  });

  testWidgets('opening WIP and cancelling confirmation performs no write',
      (tester) async {
    var writes = 0;
    await _show(tester, receive: (_, __) async {
      writes++;
      return _receipt;
    });
    expect(writes, 0);
    expect(find.text('12.125 kg • 400 m'), findsOneWidget);
    expect(find.text('Buyurtma: order-1'), findsOneWidget);
    await tester.tap(_accept);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(tester.widget<FilledButton>(_accept).onPressed, isNotNull);
  });

  testWidgets('double taps use one snapshot and one receipt', (tester) async {
    final completion = Completer<Map<String, dynamic>>();
    var writes = 0;
    await _show(tester, receive: (preview, warehouse) {
      writes++;
      expectSync(preview.snapshotToken, 'snapshot-1');
      expectSync(warehouse, 'WH-1');
      return completion.future;
    });
    final action = tester.widget<FilledButton>(_accept).onPressed!;
    action();
    action();
    await tester.pumpAndSettle();
    expect(_confirm, findsOneWidget);
    await tester.tap(_confirm);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    action();
    expect(writes, 1);
    expect(find.byKey(const ValueKey('werka-wip-error')), findsNothing,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '));
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
    expect(
        tester
            .widget<PopScope>(find.byKey(const ValueKey('werka-wip-pop-guard')))
            .canPop,
        isFalse);
    expect(find.byType(WerkaDock), findsNothing);
    completion.complete(_receipt);
    await tester.pumpAndSettle();
    expect(find.byType(WerkaDock), findsOneWidget);
    expect(find.byKey(const ValueKey('werka-wip-received')), findsOneWidget);
    expect(_accept, findsNothing);
    action();
    expect(writes, 1);
  });

  for (final status in ['in_use', 'processed']) {
    testWidgets('$status WIP remains read-only', (tester) async {
      await _show(tester, preview: _preview(status: status, eligible: false));
      expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
      expect(
          find.text(status == 'in_use'
              ? 'WIP hozir ishlatilmoqda. Kirim mumkin emas.'
              : 'WIP avval ishlatilgan. Kirim mumkin emas.'),
          findsOneWidget);
    });
  }

  testWidgets('received WIP displays receipt and no second receive',
      (tester) async {
    await _show(tester,
        preview:
            _preview(receipt: _receipt, eligible: false, status: 'processed'));
    expect(find.byKey(const ValueKey('werka-wip-received')), findsOneWidget);
    expect(find.text('Ombor: WH-1'), findsOneWidget);
    expect(_accept, findsNothing);
  });

  testWidgets('missing snapshot token disables receive', (tester) async {
    await _show(tester, preview: _preview(token: ''));
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
  });

  testWidgets(
      'warehouse must be explicitly selected when more than one assigned',
      (tester) async {
    await _show(tester, preview: _preview(warehouses: ['WH-1', 'WH-2']));
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WH-2').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(_accept).onPressed, isNotNull);
  });

  testWidgets(
      'lost receipt response requires GET recovery and never repeats POST',
      (tester) async {
    var writes = 0, reads = 0;
    await _show(tester, receive: (_, __) async {
      writes++;
      throw TimeoutException('response lost');
    }, load: (code) async {
      reads++;
      expectSync(code, 'QR-wip-1');
      return WerkaQrPreview(
          code: code,
          wip: _preview(
              eligible: false, receipt: _receipt, status: 'processed'));
    });
    await _submit(tester);
    expect(writes, 1);
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('werka-wip-reload')));
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(writes, 1);
    expect(find.byKey(const ValueKey('werka-wip-received')), findsOneWidget);
    expect(_accept, findsNothing);
  });

  testWidgets(
      'conflict then failed refresh stays disabled until fresh snapshot',
      (tester) async {
    var writes = 0, reads = 0;
    await _show(tester, receive: (p, _) async {
      writes++;
      if (writes == 1) {
        throw const MobileApiException(
            code: 'wip_receipt_conflict', message: '');
      }
      expectSync(p.snapshotToken, 'snapshot-2');
      return _receipt;
    }, load: (code) async {
      if (++reads == 1) {
        throw const MobileApiException(code: 'forbidden', message: '');
      }
      return WerkaQrPreview(code: code, wip: _preview(token: 'snapshot-2'));
    });
    await _submit(tester);
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('werka-wip-reload')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(_accept).onPressed, isNull);
    expect(find.text('Bu amalga yoki omborga ruxsat yo‘q.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('werka-wip-reload')));
    await tester.pumpAndSettle();
    expect(writes, 1);
    await _submit(tester);
    expect(writes, 2);
  });

  testWidgets('leaving while receipt is pending never applies a late update',
      (tester) async {
    final completion = Completer<Map<String, dynamic>>();
    var writes = 0;
    await _show(tester, receive: (_, __) {
      writes++;
      return completion.future;
    });
    await tester.tap(_accept);
    await tester.pumpAndSettle();
    await tester.tap(_confirm);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    completion.complete(_receipt);
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(tester.takeException(), isNull);
  });
}
