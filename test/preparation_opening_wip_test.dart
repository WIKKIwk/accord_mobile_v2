import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/realtime/sequence_delta.dart';
import 'package:accord_mobile_v2/src/core/production/preparation_orders_warm_store.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/features/gscale/material_receipt_defaults.dart';
import 'package:accord_mobile_v2/src/features/preparation/logic/preparation_opening_sync.dart';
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

Widget openingApp({OpeningFeed? live, ThemeData? theme}) => MaterialApp(
    theme: theme,
    locale: const Locale('uz'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate
    ],
    home: PreparationOpeningWipScreen(live: live));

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
      'compact receipt controls fit a small phone and allow warehouse selection',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ProductionSnapshotStore.debugOverride =
        ProductionSnapshotStore(backend: MemoryProductionSnapshotBackend());
    addTearDown(() => ProductionSnapshotStore.debugOverride = null);
    await http.runWithClient(() async {
      await tester.pumpWidget(openingApp(theme: AppTheme.light()));
      await tester.pumpAndSettle();
      final order = find.ancestor(
          of: find.text('Buyurtma va material tanlang'),
          matching: find.bySubtype<FilledButton>());
      final warehouse = find.byKey(const ValueKey('opening-wip-warehouse'));
      final printer = find.byTooltip('Printer tanlash');
      expect(find.ancestor(of: printer, matching: find.byType(AppBar)), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Printer tanlash'), findsNothing);
      final controls = [order, warehouse].map(tester.getRect).toList();
      expect(controls.first.height, greaterThanOrEqualTo(64));
      expect(
        tester.widget<FilledButton>(order).style?.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
      expect(
        tester.widget<FilledButton>(warehouse).style?.backgroundColor?.resolve({}),
        AppTheme.light().colorScheme.surfaceContainerLowest,
      );
      expect(
        tester.widget<FilledButton>(warehouse).style?.foregroundColor?.resolve({}),
        AppTheme.light().colorScheme.onSurface,
      );
      expect(controls[1].height, greaterThanOrEqualTo(64));
      expect(controls[1].width, controls.first.width);
      expect(
        tester.widget<FilledButton>(warehouse).style?.minimumSize?.resolve({}),
        tester.widget<FilledButton>(order).style?.minimumSize?.resolve({}),
      );
      expect(
        tester.widget<FilledButton>(warehouse).style?.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
      for (var i = 1; i < controls.length; i++) {
        expect(
            controls[i].top - controls[i - 1].bottom, inInclusiveRange(4, 8));
      }
      await tester.tap(warehouse);
      await tester.pumpAndSettle();
      expect(find.text('Tayyor rulonlar ombori'), findsOneWidget);
      expect(find.text('Ombor A'), findsOneWidget);
      await tester.tap(find.text('Ombor B'));
      await tester.pumpAndSettle();
      expect(find.text('Ombor B'), findsOneWidget);
      await tester.tap(warehouse);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Ombor B'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((_) async => reply({
              'warehouses': ['Ombor A', 'Ombor B'],
              'orders': [
                {
                  ...input,
                  'code': '001',
                  'title': 'Film',
                  'material': 'PE',
                  'total_m': 12000,
                  'remaining_m': 6000
                }
              ],
              'rolls': [],
            })));
  });

  testWidgets('Opening WIP replays the cursor, updates limits and never polls',
      (tester) async {
    final snapshots =
        ProductionSnapshotStore(backend: MemoryProductionSnapshotBackend());
    ProductionSnapshotStore.debugOverride = snapshots;
    addTearDown(() => ProductionSnapshotStore.debugOverride = null);
    final cursors = <String?>[];
    late StreamController<Map<String, dynamic>> socket;
    Stream<Map<String, dynamic>> live(String? cursor) {
      cursors.add(cursor);
      socket = StreamController<Map<String, dynamic>>();
      if (cursor != null) socket.add({'type': 'unchanged', 'cursor': cursor});
      return socket.stream;
    }

    var gets = 0;
    Map<String, dynamic> order(String id, int limit, int left) => {
          ...input,
          'sync_id': id,
          'code': '0313',
          'title': 'Film',
          'material': 'PE',
          'micron': 50,
          'total_m': 42500,
          'remaining_m': left,
          'roll_limit_m': limit
        };
    final initial = {
      'type': 'snapshot',
      'cursor': 'a',
      'orders': [order('one', 14400, 14400)],
      'rolls': [],
      'warehouses': ['Rolls'],
      'astatka_limit_m': 40000
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(openingApp(live: live));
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
      final beforeIdle = cursors.length;
      await tester.pump(const Duration(minutes: 2));
      expect(cursors, hasLength(beforeIdle));
      expect(gets, 1);
      final limit = {
        'type': 'delta',
        'base_cursor': 'a',
        'cursor': 'b',
        'orders': {
          'ids': ['two'],
          'upserts': [order('two', 6000, 14400)]
        }
      };
      socket.add(limit);
      socket.add(limit);
      await tester.pumpAndSettle();
      expect(find.text('Ko‘pi bilan 6\u202f000 m'), findsOneWidget);
      expect(tester.widget<TextFormField>(metres).controller!.text, '7000');
      expect(tester.widget<TextFormField>(kg).controller!.text, '25');
      await tester.enterText(metres, '6000');
      await socket.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(cursors.last, 'b');
      socket.add({
        'type': 'delta',
        'base_cursor': 'b',
        'cursor': 'c',
        'orders': {
          'ids': ['three'],
          'upserts': [order('three', 6000, 500)]
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('Astatka 5\u202f500 m'), findsOneWidget);
      final change = tester.binding.handleAppLifecycleStateChanged;
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.paused);
      await tester.pump();
      expect(socket.hasListener, isFalse);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
      change(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(cursors.last, 'c');
      socket.add({
        'type': 'delta',
        'base_cursor': 'c',
        'cursor': 'd',
        'orders': {'ids': [], 'upserts': []},
        'rolls': {
          'ids': ['roll'],
          'upserts': [
            {...order('roll', 6000, 0), 'barcode': barcode}
          ]
        }
      });
      await tester.pumpAndSettle();
      expect(metres, findsNothing);
      expect(find.text('Qolgan metraji bor buyurtmalar topilmadi.'),
          findsOneWidget);
      await tester.tap(find.text('Rulonlar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0313'), findsOneWidget);
      await snapshots.flush();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(socket.hasListener, isFalse);
      await tester.pumpWidget(openingApp(live: live));
      await tester.pumpAndSettle();
      expect(cursors.last, 'd');
      expect(gets, 1);
      socket.add({'type': 'delta', 'cursor': 'gap', 'base_cursor': 'wrong'});
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(cursors.last, isNull);
      socket.add(initial);
      await tester.pumpAndSettle();
      expect(find.text('Buyurtma va material tanlang'), findsOneWidget);
      socket.add({'type': 'error', 'status': 403});
      await tester.pumpAndSettle();
      expect(find.text('Buyurtma va material tanlang'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((r) async {
              if (r.url.path != path) return reply({});
              gets++;
              return reply(initial);
            }));
  });

  test('compact sequence edit is atomic and missing rows require recovery', () {
    final before = openingWindow(null, {
      'type': 'snapshot',
      'cursor': 'a',
      'orders': [],
      'warehouses': ['A'],
      'astatka_limit_m': 40000,
      'rolls': [
        for (final id in ['x', 'y']) {...input, 'sync_id': id, 'barcode': id}
      ]
    });
    final frame = {
      'type': 'delta',
      'base_cursor': 'a',
      'cursor': 'b',
      'warehouses': ['B'],
      'rolls': {
        'upserts': [],
        'edit': {
          'base_len': 2,
          'base_hash': sequenceFingerprint(['x', 'y']),
          'len': 1,
          'hash': sequenceFingerprint(['y']),
          'ops': [
            [0, 1, 1]
          ],
        }
      }
    };
    final next = openingWindow(before, frame);
    expect(next['warehouses'], ['B']);
    expect(next['rolls'].single['barcode'], 'y');
    expect(identical(openingWindow(next, frame), next), isTrue);
    expect(
        () => openingWindow(before, {
              ...frame,
              'orders': {
                'ids': ['missing'],
                'upserts': []
              }
            }),
        throwsFormatException);
    expect(before['cursor'], 'a');
    expect(before['warehouses'], ['A']);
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
      ProductionSnapshotStore.debugOverride =
          ProductionSnapshotStore(backend: MemoryProductionSnapshotBackend());
      addTearDown(() => ProductionSnapshotStore.debugOverride = null);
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
        await tester.pumpWidget(openingApp(live: (cursor) {
          final feed = StreamController<Map<String, dynamic>>();
          feed.add({'type': 'unchanged', 'cursor': cursor});
          return feed.stream;
        }));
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
          await tap(find.byTooltip('Printer tanlash'));
          await tap(find.byIcon(Icons.bluetooth_rounded));
          await tester.pump(const Duration(milliseconds: 400));
          await tap(find.text('XP-P323B'));
          if (mode == 'auto') {
            await tap(find.byTooltip('Printer tanlash'));
            expect(find.text('XP-P323B'), findsOneWidget);
            await tap(find.text('Avtomatik chop etishni o‘chirish'));
            expect(find.text('Rulonni kiritish'), findsOneWidget);
            await tap(find.byTooltip('Printer tanlash'));
            await tap(find.byIcon(Icons.bluetooth_rounded));
            await tester.pump(const Duration(milliseconds: 400));
            await tap(find.text('XP-P323B'));
          }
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
        await tap(save);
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
                if (writes == 0) {
                  expect(r.url.queryParameters.containsKey('cursor'), isFalse);
                  return reply({
                    'type': 'snapshot',
                    'cursor': 'start',
                    'warehouses': ['Rolls'],
                    'astatka_limit_m': 40000,
                    'orders': [
                      {...order, 'sync_id': 'first', 'remaining_m': remaining}
                    ],
                    'rolls': [],
                  });
                }
                expect(r.url.queryParameters['cursor'], 'start');
                return reply({
                  'type': 'delta',
                  'base_cursor': 'start',
                  'cursor': 'posted',
                  'orders': {
                    'ids': [if (!lastRoll) 'second'],
                    'upserts': [
                      if (!lastRoll)
                        {
                          ...order,
                          'sync_id': 'second',
                          'remaining_m': remaining - 3000
                        }
                    ],
                  },
                  'rolls': {
                    'ids': ['roll'],
                    'upserts': [
                      {
                        ...order,
                        'sync_id': 'roll',
                        'width_mm': 815.5,
                        'barcode': barcode,
                        'astatka_m': lastRoll ? 2500 : 0,
                        'can_cancel': true
                      }
                    ]
                  },
                });
              }));
    });
  }
}
