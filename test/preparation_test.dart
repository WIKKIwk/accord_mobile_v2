import 'dart:convert';
import 'dart:async';
import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/cards/summary_card.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/m3_segmented_list.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_navigation.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/widgets/preparation_history_operation_card.dart';
import 'package:accord_mobile_v2/src/features/preparation/models/preparation_models.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _profile = SessionProfile(
    role: UserRole.tayyorlovMasteri,
    displayName: 'Master',
    legalName: '',
    ref: 'prep-1',
    phone: '',
    avatarUrl: '',
    capabilities: ['preparation.access']);
const _payload = {
  'item_code': 'P1',
  'warehouse': 'Tayyorlov ombori',
  'kg': '60.000000'
};
final _snapshot = {
  'warehouses': ['Tayyorlov ombori'],
  'assigned_warehouses': ['Tayyorlov ombori'],
  'material_warehouses': ['Tayyorlov ombori'],
  'materials': [
    {
      'item_code': 'P1',
      'name': 'Kley',
      'balances': [
        {'warehouse': 'Tayyorlov ombori', 'kg': '60.000000'}
      ]
    }
  ],
  'orders': [
    {
      'id': 'O1',
      'code': '001',
      'title': 'Etiketka',
      'order_kg': '1000.000000',
      'saved': false
    }
  ],
  'history': <Object>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = _profile;
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  test('preparation role serialization, workspace route and permission gate',
      () {
    expect(userRoleFromJson('tayyorlov_masteri'), UserRole.tayyorlovMasteri);
    expect(userRoleToJson(UserRole.tayyorlovMasteri), 'tayyorlov_masteri');
    expect(SessionProfile.fromJson(_profile.toJson()).accessRole,
        UserRole.tayyorlovMasteri);
    expect(AppSession.instance.homeRoute, AppRoutes.preparation);
    expect(AppRouter.canOpenRoute(AppRoutes.preparation), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransfers), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransferHistory), isTrue);
    AppSession.instance.profile = _profile.copyWith(capabilities: []);
    expect(AppRouter.canOpenRoute(AppRoutes.preparation), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransfers), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransferHistory), isFalse);
    AppSession.instance.profile =
        _profile.copyWith(role: UserRole.materialTaminotchi);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransfers), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationTransferHistory), isFalse);
    final user = AdminUserListEntry.fromJson({
      'id': 'prep-1',
      'source': 'system_user',
      'principal_role': 'tayyorlov_masteri',
      'name': 'Master',
      'phone': ''
    });
    expect(user.kind, AdminUserKind.tayyorlovMasteri);
    expect(user.roleLabel, 'Tayyorlov masteri');
  });

  test('exact KG calculation shares ERP precision and rounding', () {
    expect(preparationRequiredKg('1250.5', '2,5'), '31.262500');
    expect(preparationRequiredKg('0.000001', '50'), '0.000001');
    expect(preparationRequiredKg('999999999999.999999', '100'),
        '999999999999.999999');
    for (final value in ['NaN', '-1', '0', '1e3', '1.0000001', '101']) {
      expect(() => preparationRequiredKg('100', value), throwsFormatException);
    }
    expect(() => preparationRequiredKg('0.000001', '0.000001'),
        throwsFormatException);
  });

  test('receipt retry survives lost response and keeps request id', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      expect(request.url.path, '/v1/mobile/preparation/receipts');
      expect(request.headers['Authorization'], 'Bearer token');
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (bodies.length == 1) throw http.ClientException('lost response');
      return http.Response(
          jsonEncode({'id': 'receipt-1', 'kind': 'receipt'}), 200);
    });
    await http.runWithClient(() async {
      await expectLater(
          MobileApi.instance.preparationSubmit('receipts', _payload),
          throwsA(isA<http.ClientException>()));
      final pending = await MobileApi.instance.preparationPendingCommand();
      expect(pending, isNotNull);
      await expectLater(
          MobileApi.instance
              .preparationSubmit('receipts', {..._payload, 'kg': '70'}),
          throwsA(isA<MobileApiException>()));
      await MobileApi.instance
          .preparationSubmit(pending!.kind, pending.payload);
      expect(bodies[0], bodies[1]);
      expect(await MobileApi.instance.preparationPendingCommand(), isNull);
    }, () => client);
  });

  test('GScale simple receipt uses its isolated endpoint', () async {
    Map<String, dynamic>? sent;
    await http.runWithClient(() async {
      final response =
          await MobileApi.instance.gscaleSimpleMaterialReceipt(_payload);
      expect(response['qr_printed'], false);
      expect(sent?['request_id'], isA<String>());
    },
        () => MockClient((request) async {
              expect(request.method, 'POST');
              expect(request.url.path,
                  '/v1/mobile/gscale/material-receipt/simple');
              sent = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
            jsonEncode({'id': 'receipt-1', 'qr_printed': false}), 200);
            }));
  });

  test('receipt reversal uses its dedicated preparation endpoint', () async {
    Map<String, dynamic>? sent;
    await http.runWithClient(() async {
      final response = await MobileApi.instance.preparationReverseReceipt(
        receiptId: 'receipt-1',
        reason: 'Xato miqdor',
      );
      expect(response['kind'], 'receipt_reversal');
      expect(sent?['request_id'], isA<String>());
      expect(sent?['receipt_id'], 'receipt-1');
      expect(sent?['reason'], 'Xato miqdor');
    },
        () => MockClient((request) async {
              expect(request.method, 'POST');
              expect(request.url.path,
                  '/v1/mobile/preparation/receipt-reversals');
              sent = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                  jsonEncode({'id': 'reversal-1', 'kind': 'receipt_reversal'}),
                  200);
            }));
  });

  testWidgets('receipt history long press exposes cancellation action',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PreparationHistoryOperationCard(
          date: '08.09.2026 10:54',
          slot: M3SegmentVerticalSlot.top,
          operation: const {
            'id': 'receipt-1',
            'kind': 'receipt',
            'warehouse': 'Tayyorlov ombori',
            'name': 'Kley',
            'kg': '12.500000',
            'can_reverse': true,
          },
          onReversed: () async {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Kley kirim qilindi'));
    await tester.pumpAndSettle();
    expect(find.text('Kirimni bekor qilish'), findsOneWidget);
    expect(find.text('Ishlatilmagan va orderga ulanmagan kirim'), findsOneWidget);
  });

  test('insufficient stock response is displayed and is not left pending',
      () async {
    await http.runWithClient(() async {
      await expectLater(
          MobileApi.instance.preparationSubmit('receipts', _payload),
          throwsA(isA<MobileApiException>()
              .having((e) => e.message, 'message', 'Qoldiq yetarli emas')));
      expect(await MobileApi.instance.preparationPendingCommand(), isNull);
    },
        () => MockClient((_) async => http.Response(
            jsonEncode({
              'code': 'preparation_insufficient_stock',
              'error': 'Qoldiq yetarli emas'
            }),
            409,
            headers: {'content-type': 'application/json; charset=utf-8'})));
  });

  test('pending commands are isolated by account', () async {
    await http.runWithClient(() async {
      await expectLater(
          MobileApi.instance.preparationSubmit('receipts', _payload),
          throwsA(isA<http.ClientException>()));
      AppSession.instance.profile = _profile.copyWith(ref: 'prep-2');
      expect(await MobileApi.instance.preparationPendingCommand(), isNull);
      AppSession.instance.profile = _profile;
      expect(await MobileApi.instance.preparationPendingCommand(), isNotNull);
    }, () => MockClient((_) async => throw http.ClientException('offline')));
  });

  testWidgets('refresh keeps the primary button visible while actions are locked',
      (tester) async {
    final refreshResponse = Completer<http.Response>();
    var requests = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PreparationScreen(),
      ));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('app-primary-navigation-button'));
      expect(button, findsOneWidget);
      final refresh = tester.widget<AppRefreshIndicator>(
          find.byType(AppRefreshIndicator).first).onRefresh();
      await tester.pump();
      expect(button, findsOneWidget);
      expect(tester.widget<PreparationDock>(find.byType(PreparationDock))
          .primaryFabActions!.every((action) => !action.enabled), isTrue);
      refreshResponse.complete(http.Response(jsonEncode(_snapshot), 200,
          headers: {'content-type': 'application/json; charset=utf-8'}));
      await tester.pumpAndSettle();
      await refresh;
      expect(button, findsOneWidget);
      expect(tester.widget<PreparationDock>(find.byType(PreparationDock))
          .primaryFabActions!.any((action) => action.enabled), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => MockClient((request) async {
      requests++;
      if (requests > 1) return refreshResponse.future;
      return http.Response(jsonEncode(_snapshot), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));
  });

  testWidgets('master can receive by material tap and open the orders queue',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
          locale: const Locale('uz'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PreparationScreen(),
          routes: {
            AppRoutes.supplySequence: (_) =>
                const Scaffold(body: Text('Ketma-ketlik')),
          }));
      await tester.pumpAndSettle();
      expect(find.text('Ombor qoldiqlari'), findsOneWidget);
      final omborText = tester.widget<Text>(find.text('Ombor qoldiqlari'));
      expect(omborText.style?.fontSize, 18.5);
      expect(omborText.style?.fontWeight, FontWeight.w500);
      expect(
        tester.getSize(find.ancestor(
          of: find.text('Ombor qoldiqlari'),
          matching: find.byType(SummaryCard),
        )).height,
        60.0,
        reason: 'Shared HomeShortcutCard height on master and Director homes',
      );
      expect(find.text('Buyurtmalar va bichim'), findsOneWidget);
      expect(find.text('Xomashyo kirimi'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('app-primary-navigation-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Xomashyo kirimi'), findsWidgets);
      expect(find.byKey(const ValueKey('admin-fab-menu-Buyurtmalar')),
          findsNothing);
      expect(find.text('Tarix'), findsNothing);
      await tester.tap(find.text('Xomashyo kirimi').last);
      await tester.pumpAndSettle();
      expect(find.text('Kley'), findsOneWidget);
      expect(find.text('Mavjud: 60 kg'), findsOneWidget);
      await tester.tap(find.text('Kley'));
      await tester.pumpAndSettle();
      expect(find.text('Kley — kirim'), findsOneWidget);
      expect(
        tester.getCenter(find.widgetWithText(FilledButton, 'Saqlash')).dy,
        lessThan(tester.getCenter(find.text('Bekor qilish')).dy),
      );
      final kgField = find.byType(TextFormField);
      final kgTextField = find.descendant(
        of: kgField,
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(kgTextField).keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      await tester.enterText(kgField, '12.5kg');
      expect(tester.widget<TextFormField>(kgField).controller!.text, '12.5');
      await tester.tap(find.widgetWithText(FilledButton, 'Saqlash'));
      await tester.pumpAndSettle();
      expect(requests.single['kg'], '12.500000');
      await tester.tap(find.text('Buyurtmalar va bichim'));
      await tester.pumpAndSettle();
      expect(find.text('Ketma-ketlik'), findsOneWidget);
      expect(find.text('Order tanlang'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                requests.add(jsonDecode(request.body) as Map<String, dynamic>);
                return http.Response('{"id":"r1","kind":"receipt"}', 200);
              }
              return http.Response(jsonEncode(_snapshot), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });

  testWidgets('warehouse list and detail refresh automatically after kirim',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var balance = 60.0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: PreparationScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Homashyo'), findsNothing);
      await tester.tap(find.text('Ombor qoldiqlari'));
      await tester.pumpAndSettle();
      expect(find.text('60 kg'), findsOneWidget);
      await tester.tap(find.text('Kley'));
      await tester.pumpAndSettle();
      expect(find.text('Kirimlar'), findsOneWidget);
      expect(find.text('+10 kg'), findsOneWidget);
      expect(find.text('Kirimni bekor qilish — Kley'), findsOneWidget);
      expect(find.text('-10 kg'), findsOneWidget);
      expect(find.textContaining('Sabab: Xato kirim'), findsOneWidget);
      expect(find.text('Chiqimlar'), findsOneWidget);
      expect(find.text('-30 kg'), findsOneWidget);
      await tester.tap(find.byKey(const Key('preparation-detail-kirim')));
      await tester.pumpAndSettle();
      expect(find.text('Kley — kirim'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '10');
      await tester.tap(find.widgetWithText(FilledButton, 'Saqlash'));
      await tester.pumpAndSettle();
      expect(find.text('70 kg'), findsWidgets);
      expect(find.text('60 kg'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('70 kg'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                balance += double.parse(body['kg'] as String);
                return http.Response('{"id":"r1","kind":"receipt"}', 200);
              }
              return http.Response(
                  jsonEncode({
                    'warehouses': ['Tayyorlov ombori'],
                    'assigned_warehouses': ['Tayyorlov ombori'],
                    'material_warehouses': ['Tayyorlov ombori'],
                    'materials': [
                      {
                        'item_code': 'P1',
                        'name': 'Kley',
                        'balances': [
                          {
                            'warehouse': 'Tayyorlov ombori',
                            'kg': balance.toStringAsFixed(6)
                          }
                        ]
                      }
                    ],
                    'orders': [],
                    'history': [
                      {
                        'kind': 'receipt',
                        'id': 'receipt-cancelled',
                        'warehouse': 'Tayyorlov ombori',
                        'item_code': 'P1',
                        'name': 'Kley',
                        'kg': '10.000000',
                        'created_at': '2026-09-08T10:54:36',
                        'reversed': true,
                      },
                      {
                        'kind': 'receipt_reversal',
                        'id': 'reversal-1',
                        'receipt_id': 'receipt-cancelled',
                        'warehouse': 'Tayyorlov ombori',
                        'item_code': 'P1',
                        'name': 'Kley',
                        'kg': '10.000000',
                        'reason': 'Xato kirim',
                        'created_at': '2026-09-08T10:55:36',
                      },
                      {
                        'kind': 'consumption',
                        'warehouse': 'Tayyorlov ombori',
                        'order_code': '001',
                        'order_title': 'Etiketka',
                        'order_kg': '1000.000000',
                        'created_at': '2026-09-08T11:00:00',
                        'lines': [
                          {
                            'item_code': 'P1',
                            'name': 'Kley',
                            'percent': '3.000000',
                            'kg': '30.000000',
                          }
                        ],
                      },
                    ],
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });

  test('parallel client saves are blocked and auth errors preserve retry state',
      () async {
    final started = Completer<void>(), finish = Completer<void>();
    var count = 0;
    await http.runWithClient(() async {
      final first = MobileApi.instance.preparationSubmit('receipts', _payload);
      final failed = expectLater(first, throwsA(isA<MobileApiException>()));
      await started.future;
      await expectLater(
          MobileApi.instance.preparationSubmit('receipts', _payload),
          throwsStateError);
      finish.complete();
      await failed;
      expect(count, 1);
      expect(await MobileApi.instance.preparationPendingCommand(), isNotNull);
    },
        () => MockClient((_) async {
              count++;
              started.complete();
              await finish.future;
              return http.Response('{"error":"forbidden"}', 403);
            }));
  });
}
