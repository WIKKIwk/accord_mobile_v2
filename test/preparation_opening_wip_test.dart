import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/production/preparation_orders_warm_store.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/features/gscale/material_receipt_defaults.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_opening_wip_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart' show EventChannel, MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'production_snapshot_test_backend.dart';

SessionProfile profile(
        {String ref = 'master',
        UserRole role = UserRole.tayyorlovMasteri,
        bool access = true}) =>
    SessionProfile(
        role: role,
        displayName: 'Master',
        legalName: '',
        ref: ref,
        phone: '',
        avatarUrl: '',
        capabilities: access ? const ['preparation.access'] : const []);

const path = '/v1/mobile/preparation/opening-wip';
const barcode = '303132333435363738394142';
const input = {
  'order_id': 'zakaz-1',
  'material_id': 'pe',
  'micron': 30,
  'width_mm': 800,
  'warehouse': 'Rolls',
  'metres': 3000.0,
  'kg': 25.0
};
http.Response reply(Object data) => http.Response(jsonEncode(data), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

const openingApp = MaterialApp(
    locale: Locale('uz'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate
    ],
    home: PreparationOpeningWipScreen());

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = profile();
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  test('Opening WIP requires a master with preparation access', () {
    bool allowed() => AppRouter.canOpenRoute(AppRoutes.preparationOpeningWip);
    expect(allowed(), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.adminOpeningWip), isFalse);
    AppSession.instance.profile = profile(role: UserRole.admin);
    expect(allowed(), isFalse);
    AppSession.instance.profile = profile(access: false);
    expect(allowed(), isFalse);
  });

  test('lost receipt response keeps its key only for the original account',
      () async {
    final sent = <String>[];
    await http.runWithClient(() async {
      final api = MobileApi.instance;
      await expectLater(api.receiveOpeningRoll(input), throwsA(anything));
      AppSession.instance.profile = profile(ref: 'second');
      expect(await api.pendingOpeningRoll(), isNull);
      AppSession.instance.profile = profile();
      final pending = await api.pendingOpeningRoll();
      expect(pending, input);
      expect(await api.receiveOpeningRoll(pending!), barcode);
      expect(await api.pendingOpeningRoll(), isNull);
      expect(sent, hasLength(2));
      expect(sent.first, sent.last);
    },
        () => MockClient((r) async {
              expect(r.url.path, path);
              expect(r.method, 'POST');
              sent.add(jsonDecode(r.body)['request_id'] as String);
              if (sent.length == 1) return http.Response('lost', 502);
              return reply({'barcode': barcode});
            }));
  });

  test('Wi-Fi printing requests one saved label from the selected driver',
      () async {
    const driverUrl = 'https://printer.test';
    var calls = 0;
    await http.runWithClient(() async {
      final result = await MobileApi.instance.openingRollLabel(
        barcode,
        'godex',
        'label',
        driverUrl: driverUrl,
      );
      expect(result.ok, isTrue);
      expect(result.epc, barcode);
    },
        () => MockClient((request) async {
              calls++;
              expect(request.url.path, '$path/label');
              expect(request.method, 'POST');
              expect(jsonDecode(request.body), {
                'barcode': barcode,
                'printer': 'godex',
                'print_mode': 'label',
                'driver_url': driverUrl,
              });
              return reply({'ok': true, 'epc': barcode, 'status': 'printed'});
            }));
    expect(calls, 1);
  });

  test('opening and linked Kirim use the same inclusive width limits', () {
    const range = ReceiptRollWidth(490);
    expect(range.label, '480–530 mm');
    for (final value in [480.0, 490.0, 515.5, 530.0]) {
      expect(range.allows(value), isTrue);
    }
    for (final value in [479.999999, 530.000001, double.nan]) {
      expect(range.allows(value), isFalse);
    }
  });

  testWidgets(
      'Opening WIP refreshes limits, balances and history without losing input',
      (tester) async {
    var left = 14400;
    int? limit;
    final requests = <String>[];
    var offline = false;
    final change = tester.binding.handleAppLifecycleStateChanged;
    const interval = Duration(seconds: 15);
    await http.runWithClient(() async {
      await tester.pumpWidget(openingApp);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Yangilash'), findsNothing);
      await tester.tap(find.text('Buyurtma va material tanlang'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('0313').first);
      await tester.pumpAndSettle();
      final metres = find.widgetWithText(TextFormField, 'Rulon metraji');
      final kg = find.widgetWithText(TextFormField, 'Netto vazn');
      await tester.enterText(kg, '25');
      await tester.enterText(metres, '7000');
      await tester.pumpAndSettle();
      expect(find.textContaining('Ko‘pi bilan'), findsNothing);
      limit = 6000;
      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(find.text('Ko‘pi bilan 6\u202f000 m'), findsOneWidget);
      expect(tester.widget<TextFormField>(metres).controller!.text, '7000');
      expect(tester.widget<TextFormField>(kg).controller!.text, '25');
      await tester.enterText(metres, '6000');
      final beforePause = requests.length;
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.paused);
      left = 500;
      await tester.pump(interval);
      expect(requests, hasLength(beforePause));
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(requests, hasLength(beforePause + 1));
      expect(find.text('Astatka 5\u202f500 m'), findsOneWidget);
      offline = true;
      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(find.text('Astatka 5\u202f500 m'), findsOneWidget);
      offline = false;
      left = 0;
      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(metres, findsNothing);
      expect(find.text('Qolgan metraji bor buyurtmalar topilmadi.'),
          findsOneWidget);
      await tester.tap(find.text('Rulonlar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0313'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      final afterDispose = requests.length;
      await tester.pump(interval);
      expect(requests, hasLength(afterDispose));
      expect(requests, everyElement('GET'));
    },
        () => MockClient((r) async {
              if (r.url.path != path) return reply({});
              requests.add(r.method);
              if (offline) return http.Response('offline', 503);
              final order = {
                ...input,
                'code': '0313',
                'title': 'Film',
                'material': 'PE',
                'micron': 50,
                'total_m': 42500,
                'remaining_m': left,
                if (limit != null) 'roll_limit_m': limit
              };
              return reply({
                'orders': [if (left > 0) order],
                'warehouses': ['Rolls'],
                'rolls': [
                  if (left == 0) {...order, 'barcode': barcode}
                ],
              });
            }));
  });

  for (final mode in ['manual', 'auto', 'failed']) {
    testWidgets(
        'closed order accepts actual roll width and preserves one receipt on $mode print',
        (tester) async {
      final platform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = platform);
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final backend = MemoryProductionSnapshotBackend();
      PreparationOrdersWarmStore.debugOverride = PreparationOrdersWarmStore(
          snapshots: ProductionSnapshotStore(backend: backend));
      addTearDown(() => PreparationOrdersWarmStore.debugOverride = null);
      const channel = MethodChannel('accord/bluetooth_printer');
      const discovery = EventChannel('accord/bluetooth_printer/discovery');
      final messenger = tester.binding.defaultBinaryMessenger;
      final labels = <Map>[];
      SessionBluetoothPrinter.forget();
      messenger.setMockStreamHandler(discovery,
          MockStreamHandler.inline(onListen: (_, sink) {
        sink.success(
            {'type': 'printer', 'name': 'XP-P323B', 'address': 'test-printer'});
        sink.success({'type': 'complete'});
      }));
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'printLabel');
        labels.add(call.arguments as Map);
        if (mode == 'failed' && labels.length == 1) return {'ok': false};
        return {'ok': true, 'status': 'done'};
      });
      addTearDown(() {
        SessionBluetoothPrinter.forget();
        messenger.setMockStreamHandler(discovery, null);
        messenger.setMockMethodCallHandler(channel, null);
      });
      var writes = 0;
      Completer<void>? delayed;
      var delayedReads = 0;
      final lastRoll = mode == 'manual';
      final remaining = lastRoll ? 500 : 12000;
      final order = {
        'roll_limit_m': mode == 'failed' ? null : 6000,
        ...input,
        'code': '001',
        'title': 'Film',
        'closed': true,
        'material': 'PE',
        'total_m': 12000
      };
      await http.runWithClient(() async {
        await tester.pumpWidget(openingApp);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buyurtma va material tanlang'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Yopilgan').first);
        await tester.pumpAndSettle();
        final width = find.widgetWithText(TextFormField, 'Rulon eni');
        final metres = find.widgetWithText(TextFormField, 'Rulon metraji');
        final kg = find.widgetWithText(TextFormField, 'Netto vazn');
        expect(tester.widget<TextFormField>(width).controller!.text, '800');
        expect(find.textContaining('790–840 mm'), findsOneWidget);
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pump();
          await tester.tap(target);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }

        if (mode != 'manual') {
          await tap(find.text('Printer tanlash'));
          await tap(find.byIcon(Icons.bluetooth_rounded));
          await tester.pump(const Duration(milliseconds: 400));
          await tap(find.text('XP-P323B'));
        }
        final save = find.text(
            mode == 'manual' ? 'Rulonni kiritish' : 'Kiritish va chop etish');
        if (mode != 'failed') {
          expect(find.textContaining('Bir rulon 6\u202f000 m gacha'),
              findsOneWidget);
          await tester.enterText(metres, '6000');
          await tester.pump();
          expect(find.textContaining('Ko‘pi bilan'), findsNothing);
          await tester.enterText(metres, '6000,000001');
          await tester.pump();
          expect(find.text('Ko‘pi bilan 6\u202f000 m'), findsOneWidget);
        }
        await tester.enterText(metres, '100000');
        await tester.pump();
        expect(
            find.text(mode == 'failed'
                ? 'Astatka ko‘pi bilan 40\u202f000 m'
                : 'Ko‘pi bilan 6\u202f000 m'),
            findsOneWidget);
        expect(writes, 0);
        await tester.enterText(width, '789');
        await tester.enterText(kg, '25');
        await tester.drag(find.byType(ListView).first, const Offset(0, -180));
        await tester.pumpAndSettle();
        await tap(save);
        expect(writes, 0);
        expect(labels, isEmpty);
        await tester.enterText(metres, '3000');
        await tester.pumpAndSettle();
        expect(find.textContaining('ko‘pi bilan', findRichText: true),
            findsNothing);
        expect(find.textContaining('Ko‘pi bilan'), findsNothing);
        if (lastRoll) {
          expect(find.text('Buyurtmaga 500 m'), findsOneWidget);
          expect(find.text('Astatka 2\u202f500 m'), findsOneWidget);
        }
        await tester.enterText(width, '841');
        await tap(save);
        expect(writes, 0);
        await tester.enterText(width, '815,5');
        if (mode == 'auto') {
          delayed = Completer<void>();
          await tester.pump(const Duration(seconds: 15));
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await tester.pump();
          expect(delayedReads, 1);
        }
        await tap(save);
        delayed?.complete();
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(backend.writeCount, greaterThan(0));
        if (lastRoll) {
          expect(metres, findsNothing);
          expect(find.text('Astatka'), findsOneWidget);
          expect(find.text('2\u202f500 m'), findsOneWidget);
        } else {
          expect(tester.widget<TextFormField>(width).controller!.text, '815,5');
          expect(
              tester.widget<TextFormField>(metres).controller!.text, isEmpty);
          expect(find.textContaining('9\u202f000'), findsOneWidget);
          expect(find.text('Musbat son kiriting'), findsNothing);
        }
        if (mode == 'auto') {
          expect(find.byType(RpsQrReprintSheet), findsNothing);
          expect(find.text('Kiritish va chop etish'), findsOneWidget);
        } else {
          expect(find.byType(RpsQrReprintSheet), findsOneWidget);
          if (mode == 'manual') {
            expect(labels, isEmpty);
          } else {
            expect(labels, hasLength(1));
            expect(find.textContaining('chop etilmadi'), findsWidgets);
          }
          await tap(find.byKey(const ValueKey('rps-qr-reprint')));
          if (mode == 'manual') {
            await tap(find.text('XP-P323B').last);
          }
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        expect(labels, hasLength(mode == 'failed' ? 2 : 1));
        final label = labels.first;
        expect(label['epc'], barcode);
        expect(label['label_kind'], 'material_product');
        expect(label['material_name_lines'], ['HOMASHYO: PE']);
        expect(label['progress_unit'], 'M');
        expect(label['progress_qty'], 3000);
        expect(label['gross_qty'], 25);
        expect(label['manufacturer_name'], '-');
        expect(label['material_data_matrix'], true);
        expect(label['print_count'], 1);
        if (lastRoll) {
          expect(find.text('Qolgan metraji bor buyurtmalar topilmadi.'),
              findsOneWidget);
        }
        await tap(find.text('Rulonlar'));
        if (lastRoll) {
          expect(find.textContaining('Buyurtmaga 500 m · Astatka 2\u202f500 m'),
              findsOneWidget);
        }
        await tap(find.textContaining('001').first);
        await tap(find.byKey(const ValueKey('rps-qr-reprint')));
        expect(labels, List.filled(mode == 'failed' ? 3 : 2, label));
        expect(writes, 1);
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
          () => MockClient((r) async {
                if (r.url.path == '$path/label') {
                  expect(r.method, 'POST');
                  expect(jsonDecode(r.body), {
                    'barcode': barcode,
                    'printer': 'xp-p323b',
                    'print_mode': 'label',
                  });
                  return reply({
                    'ok': true,
                    'epc': barcode,
                    'item_code': 'pe',
                    'item_name': 'PE',
                    'warehouse': 'Rolls',
                    'length_m': 3000,
                    'gross_qty': 25,
                    'net_qty': 25,
                    'unit': 'kg',
                    'print_count': 1,
                  });
                }
                if (r.url.path != path) return reply({});
                if (r.method == 'POST') {
                  final body = jsonDecode(r.body) as Map;
                  expect(body.remove('request_id'), isNotEmpty);
                  expect(body, {
                    ...input,
                    'width_mm': 815.5,
                    'expected_remaining_m': remaining
                  });
                  writes++;
                  return reply({'barcode': barcode});
                }
                final page = reply({
                  'warehouses': ['Rolls'],
                  'astatka_limit_m': 40000,
                  'orders': [
                    if (!lastRoll || writes == 0)
                      {...order, 'remaining_m': remaining - writes * 3000}
                  ],
                  'rolls': [
                    if (writes > 0)
                      {
                        ...order,
                        'width_mm': 815.5,
                        'barcode': barcode,
                        'astatka_m': lastRoll ? 2500 : 0,
                        'can_cancel': true
                      }
                  ]
                });
                if (delayed != null && writes == 0) {
                  delayedReads++;
                  await delayed!.future;
                }
                return page;
              }));
    });
  }
}
