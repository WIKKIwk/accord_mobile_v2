import 'dart:async';
import 'dart:convert';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/core/widgets/paddon_widgets.dart';
import 'package:accord_mobile_v2/src/core/widgets/forms/app_search_field.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_storage_screen.dart';
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_products_screen.dart'
    show QolipCodeRow, QolipProductContainerCard;
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_code_details_sheet.dart';
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_home_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'order_image_test_data.dart';

Map<String, dynamic> pallet(
        {bool archived = false, bool locked = true, int revision = 4}) =>
    {
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'location': 'A1',
      'note': '',
      'locked': locked,
      'archived': archived,
      'revision': revision,
      'item_count': 1,
    };
Map<String, dynamic> mold() => {
      'qolip_code': 'Q-ONE',
      'qolip_set_id': '9501',
      'warehouse': 'Qolip ombori',
      'item_name': 'Shared mold',
      'size': 40,
      'quantity': 1
    };
Map<String, dynamic> detail(
        {bool archived = false, bool locked = true, int revision = 4}) =>
    {
      'ok': true,
      'paddon': pallet(archived: archived, locked: locked, revision: revision),
      'items': [mold()],
      'history': [],
    };
http.Response jsonResponse(Map<String, dynamic> data, [int code = 200]) =>
    http.Response(jsonEncode(data), code,
        headers: {'content-type': 'application/json'});
Widget app(Widget home) => MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate
    ],
    home: home);

Finder paddonProduct(String key) =>
    find.byKey(ValueKey('qolip-paddon-product-$key'));
Finder expandPaddonProduct(String key) =>
    find.byKey(ValueKey('qolip-paddon-product-expand-$key'));

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ServerEndpointStore.instance.clearOverride();
    AppSession.instance.token = 'storage-test';
    AppSession.instance.profile = const SessionProfile(
        role: UserRole.qolipchi,
        ref: 'qolipchi',
        displayName: 'Worker',
        legalName: '',
        phone: '',
        avatarUrl: '',
        capabilities: ['qolip.manage'],
        assignedWarehouses: ['Qolip ombori']);
    AppSession.instance.revision.value++;
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    QolipCatalogStore.instance.reset();
  });

  testWidgets('a locked paddon can save and reopen its own information',
      (tester) async {
    const path = '/v1/mobile/qolip/paddons/information';
    const notes = 'Keep this paddon at rack A1.';
    var revision = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      final open = find.widgetWithText(OutlinedButton, 'View information');
      await tapVisible(tester, open);
      await tester.tap(find.text('Edit information'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), notes);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(revision, 1);

      await tapVisible(tester, open);
      expect(find.widgetWithText(SelectableText, notes), findsOneWidget);
    }, () => MockClient((request) async {
      if (request.url.path == '/v1/mobile/qolip/paddons/detail') {
        return jsonResponse(detail());
      }
      expect(request.url.path, path);
      expect(request.url.queryParameters, {'id': 'QP-00012'});
      if (request.method == 'PUT') {
        expect(utf8.decode(request.bodyBytes), contains(notes));
        revision++;
      } else {
        expect(request.method, 'GET');
      }
      return jsonResponse({
        'ok': true,
        'information': {
          'revision': revision,
          'details': revision == 0 ? '' : notes,
        },
      });
    }));
  });

  testWidgets('pallet contents display the linked products catalog images',
      (tester) async {
    final png = await tester.runAsync(() => orderImageTestPng(48, 48));
    final pending = Completer<http.Response>();
    final imageRequests = <String>[];
    final response = detail(locked: false);
    response['items'] = [
      {
        ...mold(),
        'products': [
          {'code': 'ITEM-A', 'name': 'Alpha'},
          {'code': 'ITEM-B', 'name': 'Beta'},
        ]
      },
      {...mold(), 'qolip_code': 'Q-LOOSE'},
    ];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      final first = paddonProduct('product:item-a');
      final second = paddonProduct('product:item-b');
      expect(tester.widget<QolipProductContainerCard>(first).imageUrl,
          contains('order_id=paddon-alpha-image'));
      expect(tester.widget<QolipProductContainerCard>(second).imageUrl, '');
      expect(tester.widget<QolipProductContainerCard>(paddonProduct('unlinked'))
          .imageUrl, '');
      await tapVisible(tester, expandPaddonProduct('product:item-a'));
      final firstWidget = tester.widget<QolipProductContainerCard>(first);
      pending.complete(jsonResponse({
        'ok': true,
        'items': [
          {
            'id': qolipCatalogId('ITEM-B'),
            'name': 'Beta',
            'order_image_order_id': 'paddon-beta-image',
          },
        ],
        'has_more': false,
      }));
      await tester.pumpAndSettle();
      expect(tester.widget<QolipProductContainerCard>(second).imageUrl,
          contains('order_id=paddon-beta-image'));
      expect(tester.widget<QolipProductContainerCard>(first), same(firstWidget));
      expect(find.byKey(const ValueKey('qolip-paddon-mold-Q-ONE')),
          findsOneWidget);
      bool hasImage(Finder card) => tester
          .widgetList<RawImage>(
              find.descendant(of: card, matching: find.byType(RawImage)))
          .any((image) => image.image?.width == 48);
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
        if (hasImage(first) && hasImage(second)) break;
      }
      expect(imageRequests, containsAll(['paddon-alpha-image', 'paddon-beta-image']));
      expect(hasImage(first), isTrue);
      expect(hasImage(second), isTrue);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/products/page')) {
            if (request.url.queryParameters.containsKey('cursor')) {
              return pending.future;
            }
            return jsonResponse({
              'ok': true,
              'items': [
                {
                  'id': qolipCatalogId('ITEM-A'),
                  'name': 'Alpha',
                  'order_image_order_id': 'paddon-alpha-image',
                },
              ],
              'has_more': true,
              'next_cursor': 'next',
            });
          }
          if (request.url.path.endsWith('/order-image/view')) {
            imageRequests.add(request.url.queryParameters['order_id']!);
            return http.Response.bytes(png!, 200,
                headers: {'content-type': 'image/png'});
          }
          return jsonResponse(response);
        }));
  });

  testWidgets('pallet ignores late image data after an account switch',
      (tester) async {
    final pending = Completer<http.Response>();
    var imageReads = 0;
    final response = detail();
    response['items'] = [
      {
        ...mold(),
        'products': [
          {'code': 'ITEM-A', 'name': 'Alpha'},
        ],
      },
    ];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'different',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      AppSession.instance.revision.value++;
      pending.complete(jsonResponse({
        'ok': true,
        'items': [
          {
            'id': qolipCatalogId('ITEM-A'),
            'name': 'Alpha',
            'order_image_order_id': 'old-account-paddon-image',
          },
        ],
        'has_more': false,
      }));
      await tester.pumpAndSettle();
      expect(find.textContaining('Account or permissions changed'), findsWidgets);
      expect(find.byType(QolipProductContainerCard), findsNothing);
      expect(imageReads, 0);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/products/page')) {
            return pending.future;
          }
          if (request.url.path.endsWith('/order-image/view')) imageReads++;
          return jsonResponse(response);
        }));
  });

  testWidgets('pallet groups shared molds by product and removes one mold',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final shared = {
      ...mold(),
      'products': [
        {'code': 'ITEM-A', 'name': 'Alpha'},
        {'code': 'ITEM-B', 'name': 'Beta'},
      ],
    };
    final alpha = {
      ...mold(),
      'qolip_code': 'Q-TWO',
      'products': [
        {'code': 'ITEM-A', 'name': 'Alpha'},
      ],
    };
    final unlinked = {...mold(), 'qolip_code': 'Q-LOOSE'};
    var removed = false;
    var reads = 0;
    final writes = <Map<String, dynamic>>[];
    Map<String, dynamic> current() {
      final items = [if (!removed) shared, alpha, unlinked];
      return {
        ...detail(locked: false, revision: removed ? 5 : 4),
        'paddon': {
          ...pallet(locked: false, revision: removed ? 5 : 4),
          'item_count': items.length,
        },
        'items': items,
      };
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      expect(find.text('Molds: 3'), findsOneWidget);
      expect(find.byType(QolipProductContainerCard), findsNWidgets(3));
      expect(find.text('Q-ONE'), findsNothing);
      final otherProduct = tester.widget<QolipProductContainerCard>(
          paddonProduct('product:item-b'));
      final readsBeforeExpansion = reads;

      await tapVisible(tester, expandPaddonProduct('product:item-a'));
      expect(tester.widget<QolipProductContainerCard>(
          paddonProduct('product:item-b')), same(otherProduct));
      expect(find.text('Q-ONE'), findsOneWidget);
      expect(find.text('Q-TWO'), findsOneWidget);
      await tapVisible(tester, expandPaddonProduct('product:item-b'));
      expect(find.text('Q-ONE'), findsNWidgets(2));
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      expect(find.text('Q-LOOSE'), findsOneWidget);
      expect(find.textContaining('Shared mold'), findsOneWidget);
      expect(reads, readsBeforeExpansion);

      final sharedRow = find.descendant(
          of: paddonProduct('product:item-a'),
          matching: find.byKey(const ValueKey('qolip-paddon-mold-Q-ONE')));
      final remove = find.descendant(
          of: sharedRow,
          matching: find.byIcon(Icons.remove_circle_outline_rounded));
      await tapVisible(tester, remove);
      expect(writes, isEmpty);
      expect(find.textContaining('Q-ONE'), findsWidgets);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(writes, hasLength(1));
      expect(writes.single['action'], 'remove');
      expect(writes.single['expected_revision'], 4);
      expect(writes.single['qolip_codes'], ['Q-ONE']);
      expect(find.text('Molds: 2'), findsOneWidget);
      expect(find.text('Q-ONE'), findsNothing);
      expect(paddonProduct('product:item-b'), findsNothing);
      expect(find.text('Q-TWO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes.add(Map<String, dynamic>.from(jsonDecode(request.body)));
                removed = true;
              } else {
                reads++;
              }
              return jsonResponse(current());
            }));
  });

  for (final archived in [false, true]) {
    testWidgets('locked or archived pallet does not offer mold removal: $archived',
        (tester) async {
      await http.runWithClient(() async {
        await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
        await tester.pumpAndSettle();
        await tapVisible(tester, expandPaddonProduct('unlinked'));
        expect(find.byKey(const ValueKey('qolip-paddon-mold-Q-ONE')),
            findsOneWidget);
        expect(find.byIcon(Icons.remove_circle_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => jsonResponse(
          detail(archived: archived, locked: !archived))));
    });
  }

  test('typed pallet QR cannot collide with an existing mold code', () {
    expect(qolipPaddonCodeFromQr('qolip-paddon:QP-00012'), 'QP-00012');
    expect(qolipPaddonCodeFromQr('QP-00012'), isNull);
    expect(qolipPaddonCodeFromQr('Q-ONE'), isNull);
    expect(qolipPaddonCodeFromQr('qolip-paddon:Q-ONE'), isNull);
  });
  test('retry keys retain identical intent but change for revised contents',
      () {
    final intent = QolipStorageIntent();
    final body = {
      'action': 'archive',
      'code': 'QP-00012',
      'expected_revision': 4
    };
    final id = intent.keyFor(body);
    expect(intent.keyFor(Map<String, dynamic>.from(body)), id);
    expect(intent.keyFor({...body, 'expected_revision': 5}), isNot(id));
    intent.complete();
    expect(intent.keyFor(body), isNot(id));
  });
  test('physical candidates cannot be selected while held or unavailable', () {
    for (final blocked in [
      {'paddon_code': 'QP-00012'},
      {'archived': true},
      {'is_in_use': true},
      {'is_in_rework': true},
      {'is_transferring': true},
      {'is_custody_mismatch': true}
    ]) {
      expect(
          QolipStorageMold.fromJson({...mold(), ...blocked}).available, false);
    }
    expect(QolipStorageMold.fromJson(mold()).available, true);
  });
  test('mold reprinting sends the selected mold QR to the printer', () async {
    await TestModeController.instance.setEnabled(false);
    var requests = 0;
    await http.runWithClient(() async {
      await printQolipCodeQrWithOption(
        const QolipProduct(
            code: 'ITEM', name: 'Mold', itemGroup: '', qolipCode: 'Q-ONE'),
        const QolipPrinterOption(
            server: null,
            driverUrl: 'http://printer',
            printerKind: 'godex',
            printerLabel: ''),
        scope: currentSessionReadScope(),
      );
      expect(requests, 1);
    }, () => MockClient((request) async {
          requests++;
          expect(request.method, 'POST');
          expect(request.url.path, '/v1/mobile/qolip/code-qr/print');
          expect(jsonDecode(request.body), containsPair('qolip_code', 'Q-ONE'));
          return jsonResponse({
            'qolip_qr': {
              'qolip_code': 'Q-ONE',
              'qr_payload': 'Q-ONE',
              'item_code': 'ITEM',
              'item_name': 'Mold',
              'item_group': '',
              'size': 40,
            },
          });
        }));
  });
  test('mold reprinting cannot start after an account switch', () async {
    final scope = currentSessionReadScope();
    AppSession.instance.profile = const SessionProfile(
        role: UserRole.qolipchi,
        ref: 'different',
        displayName: 'Other',
        legalName: '',
        phone: '',
        avatarUrl: '');
    AppSession.instance.revision.value++;
    var requests = 0;
    await http.runWithClient(() async {
      await expectLater(
        printQolipCodeQrWithOption(
          const QolipProduct(
              code: 'ITEM', name: 'Mold', itemGroup: '', qolipCode: 'Q-ONE'),
          const QolipPrinterOption(
              server: null,
              driverUrl: 'http://printer',
              printerKind: 'godex',
              printerLabel: ''),
          scope: scope,
        ),
        throwsA(isA<RpsQrReprintCancelled>()),
      );
      expect(requests, 0);
    }, () => MockClient((request) async {
          requests++;
          return jsonResponse({});
        }));
  });
  test('API sends revision and request id and honors pagination', () async {
    await http.runWithClient(() async {
      final page = await MobileApi.instance
          .qolipStorageMolds(query: 'Q-ONE', offset: 100);
      expect(page.items.single.code, 'Q-ONE');
      expect(page.nextOffset, 200);
      final restored = await MobileApi.instance.qolipPaddonAction({
        'action': 'restore',
        'code': 'QP-00012',
        'expected_revision': 4,
        'request_id': 'stable-retry'
      });
      expect(restored.paddon.locked, true);
      expect(restored.paddon.archived, false);
    },
        () => MockClient((request) async {
              if (request.method == 'GET') {
                expect(request.url.queryParameters['offset'], '100');
                expect(request.url.queryParameters['q'], 'Q-ONE');
                return jsonResponse({
                  'ok': true,
                  'molds': [mold()],
                  'has_more': true,
                  'next_offset': 200
                });
              }
              expect(jsonDecode(request.body), {
                'action': 'restore',
                'code': 'QP-00012',
                'expected_revision': 4,
                'request_id': 'stable-retry'
              });
              return jsonResponse(detail(revision: 5));
            }));
  });
  test('an account switch discards a late successful read', () async {
    final response = Completer<http.Response>();
    await http.runWithClient(() async {
      final read = MobileApi.instance.qolipPaddonDetail('QP-00012');
      await Future<void>.delayed(Duration.zero);
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'other',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      response.complete(jsonResponse(detail()));
      await expectLater(
          read,
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'session_scope_changed')));
    }, () => MockClient((_) => response.future));
  });
  test('malformed successful mutation never reports a valid pallet', () async {
    await http.runWithClient(() async {
      await expectLater(
          MobileApi.instance
              .qolipPaddonAction({'action': 'lock', 'request_id': 'x'}),
          throwsA(anything));
    },
        () => MockClient((_) async => jsonResponse({
              'ok': true,
              'paddon': {'code': 'QP-00012'}
            })));
  });
  testWidgets('archived locked pallet restores without unlocking or editing',
      (tester) async {
    var archived = true;
    final writes = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget);
      expect(find.text('Add molds'), findsNothing);
      expect(find.text('Unlock'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Restore'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(writes.single['action'], 'restore');
      expect(writes.single['expected_revision'], 4);
      expect(find.text('Locked'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);
      expect(find.text('Add molds'), findsNothing);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes.add(
                    Map<String, dynamic>.from(jsonDecode(request.body) as Map));
                archived = false;
              }
              return jsonResponse(
                  detail(archived: archived, revision: archived ? 4 : 5));
            }));
  });
  testWidgets('cancel archive confirmation sends no mutation', (tester) async {
    var writes = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(find.text('Locked'), findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') writes++;
              return jsonResponse(detail());
            }));
  });
  testWidgets('old pallet archive visit cannot restore a newer visit',
      (tester) async {
    var writes = 0;
    final entry = QolipArchiveEntry.fromJson({
      'id': 'old-visit',
      'kind': 'paddon',
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'archived_at': '2026-10-28T10:00:00Z',
      'snapshot': {
        'items': [mold()]
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(app(QolipArchiveDetailScreen(entry: entry)));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Restore'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(find.textContaining('state changed on another device'),
          findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') writes++;
              final response = detail(archived: true, revision: 10);
              (response['paddon'] as Map)['archive_entry_id'] = 'new-visit';
              return jsonResponse(response);
            }));
  });
  testWidgets('committed mutation refreshes canonical state after old replay',
      (tester) async {
    var written = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Unlock'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget);
      expect(find.text('Add molds'), findsNothing);
      expect(find.text('Restore'), findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                written = true;
                return jsonResponse(detail(locked: false, revision: 5));
              }
              return jsonResponse(
                  detail(archived: written, revision: written ? 7 : 4));
            }));
  });
  testWidgets('switching accounts hides already loaded pallet contents',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      expect(find.text('Q-ONE'), findsOneWidget);
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'other',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      AppSession.instance.revision.value++;
      await tester.pumpAndSettle();
      expect(find.text('Q-ONE'), findsNothing);
      expect(find.textContaining('Account or permissions changed'),
          findsOneWidget);
    }, () => MockClient((_) async => jsonResponse(detail())));
  });
  test('archive filter sends calendar dates without UTC conversion', () async {
    await http.runWithClient(() async {
      await MobileApi.instance.qolipArchive(
          warehouse: 'Qolip ombori',
          from: DateTime(2026, 10, 1),
          to: DateTime(2026, 10, 28),
          status: 'all');
    },
        () => MockClient((request) async {
              expect(request.url.queryParameters['warehouse'], 'Qolip ombori');
              expect(request.url.queryParameters['from'], '2026-10-01');
              expect(request.url.queryParameters['to'], '2026-10-28');
              expect(request.url.queryParameters['status'], 'all');
              return jsonResponse(
                  {'ok': true, 'entries': [], 'has_more': false});
            }));
  });
  test(
      'complete set lookup includes later pages and rejects any unavailable member',
      () async {
    final offsets = <String>[];
    await http.runWithClient(() async {
      await expectLater(
          MobileApi.instance.qolipStorageSet('9501', warehouse: 'Qolip ombori'),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'qolip_set_unavailable')
              .having((e) => e.details, 'blocked', ['Q-TWO'])));
      expect(offsets, ['0', '100']);
    },
        () => MockClient((request) async {
              final offset = request.url.queryParameters['offset']!;
              offsets.add(offset);
              return jsonResponse({
                'ok': true,
                'molds': [
                  offset == '0'
                      ? mold()
                      : {...mold(), 'qolip_code': 'Q-TWO', 'is_in_use': true}
                ],
                'has_more': offset == '0',
                'next_offset': 100
              });
            }));
  });
  test('complete set includes every distinct code across pages', () async {
    await http.runWithClient(() async {
      final selected = await MobileApi.instance.qolipStorageSet('9501');
      expect(selected.map((m) => m.code), ['Q-ONE', 'Q-TWO']);
    },
        () => MockClient((request) async {
              final first = request.url.queryParameters['offset'] == '0';
              return jsonResponse({
                'ok': true,
                'molds': [
                  mold(),
                  if (!first) {...mold(), 'qolip_code': 'Q-TWO'}
                ],
                'has_more': first,
                'next_offset': 100
              });
            }));
  });
  test('archive mutation resets names as well as cached mold details',
      () async {
    final store = QolipCatalogStore.instance;
    store.window('').loaded = true;
    await http.runWithClient(() async {
      await MobileApi.instance.qolipPaddonAction(
          {'action': 'archive', 'request_id': 'archive-reset'});
      expect(store.window('').loaded, false);
    },
        () => MockClient((_) async => jsonResponse({
              ...detail(archived: true),
              'catalog_delta': {'reset': true}
            })));
  });
  testWidgets(
      'archive filters stay scrollable with keyboard and expire on account change',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen(archive: true)));
      await tester.pumpAndSettle();
      expect(find.text('Archive dates'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(AppSearchField),
          matching: find.byType(EditableText)));
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'different',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      AppSession.instance.revision.value++;
      await tester.pumpAndSettle();
      expect(find.text('Archive dates'), findsNothing);
      expect(find.textContaining('Account or permissions changed'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((_) async =>
            jsonResponse({'ok': true, 'entries': [], 'has_more': false})));
  });
  testWidgets('archive top bar searches and clears the server query',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final queries = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen(archive: true)));
      await tester.pumpAndSettle();
      final search = find.byType(AppSearchField);
      expect(find.descendant(of: find.byType(AppBar), matching: search),
          findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Search archive'), findsOneWidget);

      final input =
          find.descendant(of: search, matching: find.byType(EditableText));
      await tester.enterText(input, 'Q-ONE');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(queries.last, 'Q-ONE');
      expect(find.byTooltip('Refresh'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('qolip-archive-search-close')));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(input).controller.text, 'Q-ONE');
      expect(find.byTooltip('Refresh'), findsOneWidget);
      await tester.tap(find.descendant(
          of: search, matching: find.byIcon(Icons.close_rounded)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(queries.last, isEmpty);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async {
          queries.add(request.url.queryParameters['q'] ?? '');
          return jsonResponse({'ok': true, 'entries': [], 'has_more': false});
        }));
  });

  testWidgets('archive filters and badges distinguish pallets and molds',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final queries = <Map<String, String>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen(archive: true)));
      await tester.pumpAndSettle();
      final palletBadge = find.byKey(const ValueKey('qolip-archive-paddon-pa'));
      final moldBadge = find.byKey(const ValueKey('qolip-archive-kind-mo'));
      expect(find.descendant(of: palletBadge, matching: find.text('QP-00012')),
          findsOneWidget);
      expect(find.descendant(of: moldBadge, matching: find.text('Mold')),
          findsOneWidget);

      await tapVisible(tester,
          find.byKey(const ValueKey('qolip-archive-kind-filter')));
      await tapVisible(tester,
          find.byKey(const ValueKey('qolip-archive-kind-option-Pallets')));
      expect(palletBadge, findsOneWidget);
      expect(moldBadge, findsNothing);
      await tapVisible(tester,
          find.byKey(const ValueKey('qolip-archive-kind-filter')));
      await tapVisible(tester,
          find.byKey(const ValueKey('qolip-archive-kind-option-Molds')));
      expect(palletBadge, findsNothing);
      expect(find.byType(QolipProductContainerCard), findsOneWidget);

      await tapVisible(tester,
          find.byKey(const ValueKey('qolip-archive-warehouse-filter')));
      await tapVisible(
          tester,
          find.byKey(
              const ValueKey('qolip-archive-warehouse-option-Qolip ombori')));
      expect(queries.last['warehouse'], 'Qolip ombori');
      expect(find.text('Warehouse: Qolip ombori'), findsOneWidget);

      await tapVisible(
          tester, find.byKey(const ValueKey('qolip-archive-date-filter')));
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '01/01/2020');
      await tester.enterText(find.byType(TextField).at(1), '01/31/2020');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(queries.last['from'], '2020-01-01');
      expect(queries.last['to'], '2020-01-31');
      final dateFilter =
          find.byKey(const ValueKey('qolip-archive-date-filter'));
      expect(tester.widget<FilterChip>(dateFilter).selected, isTrue);
      await tester.binding.setSurfaceSize(const Size(320, 700));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tapVisible(tester, find.descendant(
          of: dateFilter, matching: find.byTooltip('Clear date filter')));
      expect(queries.last.containsKey('from'), isFalse);
      expect(queries.last.containsKey('to'), isFalse);
      expect(queries.last['warehouse'], 'Qolip ombori');

      await tapVisible(tester, find.text('Clear filters'));
      expect(queries.last.containsKey('warehouse'), isFalse);
      expect(queries.last.containsKey('from'), isFalse);
      expect(queries.last.containsKey('to'), isFalse);
      expect(palletBadge, findsOneWidget);
      expect(moldBadge, findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/blocks')) {
            return jsonResponse({
              'ok': true,
              'warehouses': ['Qolip ombori', 'Other'],
              'blocks': [],
            });
          }
          queries.add(request.url.queryParameters);
          return jsonResponse({
            'ok': true,
            'entries': [
              {
                'id': 'pa',
                'kind': 'paddon',
                'code': 'QP-00012',
                'warehouse': 'Qolip ombori',
                'archived_at': '2026-10-29T10:00:00Z',
                'snapshot': <String, dynamic>{},
              },
              {
                'id': 'mo',
                'kind': 'qolip',
                'code': 'Q-ONE',
                'warehouse': 'Qolip ombori',
                'archived_at': '2026-10-29T10:00:00Z',
                'snapshot': <String, dynamic>{},
              },
            ],
            'has_more': false,
          });
        }));
  });
  test('QR mold lookup requests exact code rather than fuzzy first page',
      () async {
    await http.runWithClient(() async {
      final result = await MobileApi.instance.qolipStorageMolds(code: 'Q-ONE');
      expect(result.items.single.code, 'Q-ONE');
    },
        () => MockClient((request) async {
              expect(request.url.queryParameters['code'], 'Q-ONE');
              expect(request.url.queryParameters['q'], '');
              return jsonResponse({
                'ok': true,
                'molds': [mold()],
                'has_more': false
              });
            }));
  });
  testWidgets(
      'definitive restore conflict rereads same archive visit with new revision',
      (tester) async {
    var revision = 4;
    final writes = <Map<String, dynamic>>[];
    final entry = QolipArchiveEntry.fromJson({
      'id': 'same-visit',
      'kind': 'paddon',
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'archived_at': '2026-10-28T10:00:00Z',
      'snapshot': {
        'items': [mold()]
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(app(QolipArchiveDetailScreen(entry: entry)));
      for (var attempt = 0; attempt < 2; attempt++) {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Restore'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
        await tester.pumpAndSettle();
      }
      expect(writes.map((e) => e['expected_revision']), [4, 5]);
      expect(writes[0]['request_id'], isNot(writes[1]['request_id']));
      expect(find.text('Restored'), findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes.add(
                    Map<String, dynamic>.from(jsonDecode(request.body) as Map));
                if (writes.length == 1) {
                  revision = 5;
                  return jsonResponse({'error': 'qolip_paddon_changed'}, 409);
                }
                return jsonResponse(detail(revision: 6));
              }
              final response = detail(archived: true, revision: revision);
              (response['paddon'] as Map)['archive_entry_id'] = 'same-visit';
              return jsonResponse(response);
            }));
  });
  testWidgets(
      'uncertain restore failure preserves original request and does not retarget visit',
      (tester) async {
    var reads = 0;
    final writes = <Map<String, dynamic>>[];
    final entry = QolipArchiveEntry.fromJson({
      'id': 'same-visit',
      'kind': 'paddon',
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'archived_at': '2026-10-28T10:00:00Z',
      'snapshot': {
        'items': [mold()]
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(app(QolipArchiveDetailScreen(entry: entry)));
      for (var attempt = 0; attempt < 2; attempt++) {
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Restore'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
        await tester.pumpAndSettle();
      }
      expect(reads, 1);
      expect(writes[0], writes[1]);
      expect(find.text('Restored'), findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes.add(
                    Map<String, dynamic>.from(jsonDecode(request.body) as Map));
                if (writes.length == 1) {
                  return jsonResponse({'error': 'temporary_failure'}, 500);
                }
                return jsonResponse(detail(revision: 5));
              }
              reads++;
              final response = detail(archived: true);
              (response['paddon'] as Map)['archive_entry_id'] = 'same-visit';
              return jsonResponse(response);
            }));
  });
  testWidgets('leaving archive detail during restore lookup sends no write',
      (tester) async {
    final pending = Completer<http.Response>();
    var writes = 0;
    final entry = QolipArchiveEntry.fromJson({
      'id': 'same-visit',
      'kind': 'paddon',
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'archived_at': '2026-10-28T10:00:00Z',
      'snapshot': {
        'items': [mold()]
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(app(QolipArchiveDetailScreen(entry: entry)));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Restore'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pump();
      await tester.pumpWidget(app(const SizedBox()));
      final response = detail(archived: true);
      (response['paddon'] as Map)['archive_entry_id'] = 'same-visit';
      pending.complete(jsonResponse(response));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes++;
                return jsonResponse(detail());
              }
              return pending.future;
            }));
  });
  testWidgets(
      'discarding pending mold archive gives reselected codes a new intent',
      (tester) async {
    final writes = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen()));
      for (var attempt = 0; attempt < 2; attempt++) {
        await tester.pumpAndSettle();
        await tester
            .tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Molds: Archive'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(
            const ValueKey('qolip-picker-product-expand-unlinked')));
        await tester.drag(find.byKey(const ValueKey('qolip-picker-list')),
            const Offset(0, -180));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(
            const ValueKey('qolip-picker-product-expand-unlinked')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(QolipCodeRow));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(QolipCodeRow));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('qolip-picker-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
        await tester.pumpAndSettle();
        if (attempt == 0) {
          await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
          await tester.pumpAndSettle();
        }
      }
      expect(writes.length, 2);
      expect(writes[0]['qolip_codes'], writes[1]['qolip_codes']);
      expect(writes[0]['request_id'], isNot(writes[1]['request_id']));
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                writes.add(
                    Map<String, dynamic>.from(jsonDecode(request.body) as Map));
                return jsonResponse({'error': 'temporary_failure'}, 500);
              }
              return jsonResponse(request.url.path.endsWith('/molds')
                  ? {
                      'ok': true,
                      'molds': [mold()],
                      'has_more': false
                    }
                  : {'ok': true, 'paddons': [], 'has_more': false});
            }));
  });
  testWidgets('pallet top bar searches, unfocuses and clears the server query',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final queries = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen()));
      await tester.pumpAndSettle();
      final search = find.byType(AppSearchField);
      expect(find.descendant(of: find.byType(AppBar), matching: search),
          findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Search pallets'), findsOneWidget);
      expect(find.byKey(const ValueKey('qolip-paddon-card-QP-00013')),
          findsOneWidget);

      final input =
          find.descendant(of: search, matching: find.byType(EditableText));
      await tester.enterText(input, 'QP-00012');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(queries.last, 'QP-00012');
      expect(find.byKey(const ValueKey('qolip-paddon-card-QP-00012')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('qolip-paddon-card-QP-00013')),
          findsNothing);
      expect(find.byTooltip('Refresh'), findsNothing);

      await tester
          .tap(find.byKey(const ValueKey('qolip-paddons-search-close')));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(input).controller.text, 'QP-00012');
      expect(find.byTooltip('Refresh'), findsOneWidget);
      await tester.tap(find.descendant(
          of: search, matching: find.byIcon(Icons.close_rounded)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(queries.last, isEmpty);
      expect(find.byKey(const ValueKey('qolip-paddon-card-QP-00013')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              final query = request.url.queryParameters['q'] ?? '';
              queries.add(query);
              return jsonResponse({
                'ok': true,
                'paddons': [
                  pallet(),
                  if (query.isEmpty)
                    {...pallet(locked: false), 'code': 'QP-00013'},
                ],
              });
            }));
  });

  testWidgets('pallet search leading opens its drawer at the root',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen()));
      await tester.pumpAndSettle();
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      expect(nav.canPop(), isFalse);
      await tester.tap(find.descendant(
          of: find.byType(AppSearchField),
          matching: find.byIcon(Icons.menu_rounded)));
      await tester.pumpAndSettle();
      expect(nav.canPop(), isTrue);
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(nav.canPop(), isFalse);
      expect(find.byType(AppSearchField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () =>
            MockClient((_) async => jsonResponse({'ok': true, 'paddons': []})));
  });

  testWidgets('pallet search leading returns to the previous page',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(app(Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const QolipStorageScreen())),
                  child: const Text('Open'))))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(AppSearchField),
          matching: find.byIcon(Icons.arrow_back_rounded)));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      expect(find.byType(AppSearchField), findsNothing);
      expect(tester.takeException(), isNull);
    },
        () =>
            MockClient((_) async => jsonResponse({'ok': true, 'paddons': []})));
  });

  testWidgets('pallet list shares production cards and opens create from dock',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var writes = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipStorageScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(PaddonListCard), findsNWidgets(2));
      expect(
          find.byKey(const ValueKey('qolip-paddons-summary')), findsOneWidget);
      expect(find.text('Molds: 3'), findsOneWidget);
      expect(find.text('New pallet'), findsNothing);
      await tester
          .tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New pallet'));
      // Creation stays busy while its review dialog is open.
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(writes, 0);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(writes, 0);
      await tester
          .tap(find.byKey(const ValueKey('qolip-paddon-card-QP-00012')));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('qolip-paddon-summary')), findsOneWidget);
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      expect(find.text('Q-ONE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.method != 'GET') writes++;
              if (request.url.path.endsWith('/paddons/detail')) {
                return jsonResponse(detail());
              }
              if (request.url.path.endsWith('/qolip/blocks')) {
                return jsonResponse({
                  'warehouses': ['Qolip ombori'],
                  'blocks': []
                });
              }
              return jsonResponse({
                'ok': true,
                'paddons': [
                  pallet(),
                  {
                    ...pallet(locked: false),
                    'code': 'QP-00013',
                    'item_count': 2
                  },
                ]
              });
            }));
  });

  testWidgets('dock add reviews selected molds before writing on small screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var added = false;
    var writes = 0;
    Map<String, dynamic> current() => {
          ...detail(locked: false, revision: added ? 5 : 4),
          'paddon': {
            ...pallet(locked: false, revision: added ? 5 : 4),
            'item_count': added ? 1 : 0
          },
          'items': [if (added) mold()],
        };
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add molds'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(
          const ValueKey('qolip-picker-product-expand-unlinked')));
      await tester.drag(find.byKey(const ValueKey('qolip-picker-list')),
          const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(
          const ValueKey('qolip-picker-product-expand-unlinked')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(QolipCodeRow));
      await tester.drag(find.byType(ListView).last, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(QolipCodeRow));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('qolip-picker-confirm')));
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('Q-ONE'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(writes, 1);
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      expect(find.byKey(const ValueKey('qolip-paddon-mold-Q-ONE')),
          findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Lock'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/paddons/molds')) {
                return jsonResponse({
                  'ok': true,
                  'molds': [mold()]
                });
              }
              if (request.method == 'POST') {
                final body = jsonDecode(request.body) as Map;
                expect(body['action'], 'add');
                expect(body['code'], 'QP-00012');
                expect(body['expected_revision'], 4);
                expect(body['qolip_codes'], ['Q-ONE']);
                writes++;
                added = true;
              }
              return jsonResponse(current());
            }));
  });

  testWidgets('pallet opens the shared mold QR details with storage data',
      (tester) async {
    var mileageReads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tapVisible(tester, expandPaddonProduct('product:item-1'));
      await tester.tap(find.text('Q-ONE'));
      await tester.pumpAndSettle();

      final sheet = tester.widget<RpsQrReprintSheet>(
          find.byType(RpsQrReprintSheet));
      expect(sheet.payload, 'Q-ONE');
      expect(sheet.itemName, 'First product, Second product');
      expect(sheet.details.map((detail) => detail.value), containsAll([
        'ITEM-1, ITEM-2',
        '40',
        '9501',
        'Qolip ombori',
        '#FFFFFF',
        'QP-00012',
      ]));
      expect(sheet.details.map((detail) => detail.label), isNot(contains('Quantity')));
      expect(sheet.onReprint, isNotNull);
      expect(find.byKey(const ValueKey('qolip-code-qr-preview-Q-ONE')),
          findsOneWidget);
      expect(find.text('Mileage and rework history'), findsOneWidget);
      expect(mileageReads, 1);
    }, () => MockClient((request) async {
          expect(request.method, 'GET');
          if (request.url.path.endsWith('/mileage')) {
            mileageReads++;
            return jsonResponse({
              'mileage': {
                'qolip_code': 'Q-ONE',
                'tracking_enabled': false,
                'cycles': [],
              }
            });
          }
          final response = detail();
          response['items'] = [
            {
              ...mold(),
              'color': '#FFFFFF',
              'paddon_code': 'QP-00012',
              'products': [
                {'code': 'ITEM-1', 'name': 'First product'},
                {'code': 'ITEM-2', 'name': 'Second product'},
              ],
            }
          ];
          return jsonResponse(response);
        }));
  });

  testWidgets('archive mold details use the saved snapshot without live reads',
      (tester) async {
    var reads = 0;
    final entry = QolipArchiveEntry.fromJson({
      'id': 'historical-visit',
      'kind': 'paddon',
      'code': 'QP-00012',
      'warehouse': 'Qolip ombori',
      'archived_at': '2026-10-28T10:00:00Z',
      'snapshot': {
        'items': [
          {...mold(), 'item_code': 'SNAPSHOT-ITEM', 'item_name': 'Old name'}
        ]
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(app(QolipArchiveDetailScreen(entry: entry)));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(
          const ValueKey('qolip-archive-product-expand-unlinked')));
      final moldRow = find.text('Q-ONE');
      await Scrollable.ensureVisible(tester.element(moldRow), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(moldRow.hitTestable());
      await tester.pumpAndSettle();

      final sheet = tester.widget<RpsQrReprintSheet>(
          find.byType(RpsQrReprintSheet));
      expect(sheet.payload, 'Q-ONE');
      expect(sheet.itemName, 'Old name');
      expect(sheet.details.map((detail) => detail.value),
          contains('SNAPSHOT-ITEM'));
      expect(sheet.onReprint, isNull);
      expect(reads, 0);
    }, () => MockClient((request) async {
          reads++;
          return jsonResponse({});
        }));
  });

  testWidgets('switching accounts before details open prevents mileage reads',
      (tester) async {
    var mileageReads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      await tester.tap(find.text('Q-ONE'));
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'different',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      AppSession.instance.revision.value++;
      await tester.pumpAndSettle();
      expect(mileageReads, 0);
      expect(find.text('Q-ONE'), findsNothing);
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/mileage')) mileageReads++;
          return jsonResponse(detail());
        }));
  });

  testWidgets('mold details overlay hides captured data after account switch',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(app(const QolipPaddonScreen(code: 'QP-00012')));
      await tester.pumpAndSettle();
      await tapVisible(tester, expandPaddonProduct('unlinked'));
      await tester.tap(find.text('Q-ONE'));
      await tester.pumpAndSettle();
      expect(find.text('Q-ONE'), findsWidgets);
      AppSession.instance.profile = const SessionProfile(
          role: UserRole.qolipchi,
          ref: 'different',
          displayName: 'Other',
          legalName: '',
          phone: '',
          avatarUrl: '');
      AppSession.instance.revision.value++;
      await tester.pumpAndSettle();
      expect(find.text('Q-ONE'), findsNothing);
      expect(
          find.textContaining('Account or permissions changed'), findsWidgets);
    }, () => MockClient((_) async => jsonResponse(detail())));
  });
}
