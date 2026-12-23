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

  testWidgets(
      'partial opening roll on a closed order prints the same label from history',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1050);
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
      return {'ok': true, 'status': 'done'};
    });
    addTearDown(() {
      SessionBluetoothPrinter.forget();
      messenger.setMockStreamHandler(discovery, null);
      messenger.setMockMethodCallHandler(channel, null);
    });
    var writes = 0;
    const order = {
      ...input,
      'code': '001',
      'title': 'Film',
      'closed': true,
      'material': 'PE',
      'total_m': 12000
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate
          ],
          home: PreparationOpeningWipScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buyurtma va material tanlang'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yopilgan').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '13000');
      await tester.enterText(find.byType(TextFormField).last, '25');
      await tester.tap(find.text('Rulonni kiritish'));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(find.textContaining('Ko‘pi bilan'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '3000');
      await tester.tap(find.text('Rulonni kiritish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(writes, 1);
      expect(backend.writeCount, greaterThan(0));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(RpsQrReprintSheet), findsOneWidget);
      expect(find.textContaining('9\u202f000'), findsOneWidget);
      final platform = debugDefaultTargetPlatformOverride;
      try {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        Future<void> printRoll() async {
          await tester.tap(find.byKey(const ValueKey('rps-qr-reprint')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          if (find.text('XP-P323B').evaluate().isNotEmpty) {
            await tester.tap(find.text('XP-P323B'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
          }
        }

        await printRoll();
        expect(labels, hasLength(1));
        final label = labels.single;
        expect(label['epc'], barcode);
        expect(label['label_kind'], 'material_product');
        expect(label['material_name_lines'], ['HOMASHYO: PE']);
        expect(label['progress_unit'], 'M');
        expect(label['progress_qty'], 3000);
        expect(label['gross_qty'], 25);
        expect(label['manufacturer_name'], '-');
        expect(label['material_data_matrix'], true);
        expect(label['print_count'], 1);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rulonlar'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('001').first);
        await tester.pumpAndSettle();
        await printRoll();
        expect(labels, [label, label]);
        expect(writes, 1);
      } finally {
        debugDefaultTargetPlatformOverride = platform;
      }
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
                expect(body, input);
                writes++;
                return reply({'barcode': barcode});
              }
              return reply({
                'warehouses': ['Rolls'],
                'orders': [
                  {...order, 'remaining_m': 12000 - writes * 3000}
                ],
                'rolls': [
                  if (writes > 0)
                    {...order, 'barcode': barcode, 'can_cancel': true}
                ]
              });
            }));
  });
}
