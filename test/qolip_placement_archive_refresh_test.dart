import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_home_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Map<String, Object?> body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );

void main() {
  for (final sourceHasCell in [false, true]) {
    final action = sourceHasCell ? 'Move from another cell' : 'Unplaced molds';
    testWidgets('$action drops archived molds from the open list',
        (tester) async {
      _setUpQolipSession(tester, 'location-archive-$sourceHasCell');
      final watch = <String, Completer<http.Response>>{};
      final archiveRead = Completer<void>();
      var revision = 'locations.0';
      var archived = false;

      await http.runWithClient(() async {
        await _pumpQolipHome(tester);
        final cell = find.byKey(const ValueKey('qolip-grid-cell-A1'));
        await tester.tap(cell);
        await tester.pumpAndSettle();
        await tester.tap(find.text('$action (2)'));
        await tester.pumpAndSettle();
        final candidate = find.widgetWithText(ListTile, 'Archive test mold');
        final remaining = find.widgetWithText(ListTile, 'Available mold');
        expect(candidate, findsOneWidget);
        expect(remaining, findsOneWidget);

        archived = true;
        revision = 'locations.1';
        watch['locations.0']!.complete(_json({'storage_revision': revision}));
        await tester.pump();
        await tester.pump();
        expect(candidate, findsNothing);

        archiveRead.complete();
        await tester.pumpAndSettle();
        expect(candidate, findsNothing);
        expect(remaining, findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(cell);
        await tester.pumpAndSettle();
        expect(find.text('$action (1)'), findsOneWidget);
        await tester.tap(find.text('$action (1)'));
        await tester.pumpAndSettle();
        expect(candidate, findsNothing);
        expect(remaining, findsOneWidget);

        archived = false;
        revision = 'locations.2';
        watch['locations.1']!.complete(_json({'storage_revision': revision}));
        await tester.pumpAndSettle();
        expect(candidate, findsOneWidget);
        expect(remaining, findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        watch['locations.2']!.complete(_json({'storage_revision': 'closed'}));
        await tester.pumpAndSettle();
      },
          () => MockClient((request) async {
                switch (request.url.path) {
                  case '/v1/mobile/qolip/blocks':
                    return _blocks(revision);
                  case '/v1/mobile/qolip/locations':
                    final wasArchived = archived;
                    if (wasArchived) await archiveRead.future;
                    return _json({
                      'locations': [
                        _location('Q-TARGET', 'Target mold', 1),
                        if (!wasArchived)
                          _location('Q-ARCH', 'Archive test mold',
                              sourceHasCell ? 2 : null),
                        _location('Q-AVAILABLE', 'Available mold',
                            sourceHasCell ? 3 : null),
                      ],
                    });
                  case '/v1/mobile/qolip/storage/revision':
                    final after = request.url.queryParameters['after']!;
                    return (watch[after] = Completer<http.Response>()).future;
                  default:
                    return _json({'ok': true, 'items': [], 'entries': []});
                }
              }));
    });
  }

  for (final robiFirst in [false, true]) {
    testWidgets(
        'shared molds match both products once (Robi first: $robiFirst)',
        (tester) async {
      _setUpQolipSession(tester, 'shared-placement-$robiFirst');
      const robi = 'Robi pechene qulupnayli 90 gr yashil';
      const mego = 'Mego Chatt Patta';
      final names = robiFirst ? [robi, mego] : [mego, robi];
      final watch = Completer<http.Response>();
      var reads = 0;
      Map<String, Object?> mold(String name, int index) => {
            'qolip_set_id': '950100000668',
            'code': name == robi ? 'ITEM-A' : 'ITEM-B',
            'name': name,
            'item_group': 'Tayyor mahsulot',
            'qolip_code': '7274-$index',
            'size': 40,
            'warehouse': 'Molds A',
            'has_qolip_spec': true,
          };

      await http.runWithClient(() async {
        await _pumpQolipHome(tester);
        await tester.tap(find.byKey(const ValueKey('qolip-grid-cell-A1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Search by mold code or product name'));
        await tester.pumpAndSettle();

        final results = find.ancestor(
          of: find.textContaining('7274-1 •'),
          matching: find.byType(ListView),
        );
        Finder productTitles(String name) =>
            find.descendant(of: results, matching: find.text(name));

        Future<void> search(String query) async {
          await tester.enterText(find.byType(EditableText).last, query);
          await tester.pump(const Duration(milliseconds: 250));
          await tester.pumpAndSettle();
          expect(find.textContaining(' • 40 • '), findsNWidgets(6));
          for (var i = 1; i <= 6; i++) {
            expect(find.textContaining('7274-$i •'), findsOneWidget);
          }
        }

        await search('robi');
        expect(productTitles(robi), findsNWidgets(6));
        await tester.longPress(find.textContaining('7274-1 •'));
        await tester.pumpAndSettle();
        await search(mego);
        expect(productTitles(mego), findsNWidgets(6));
        expect(
            tester
                .widgetList<Checkbox>(find.byType(Checkbox))
                .where((box) => box.value == true),
            hasLength(1));
        await tester.tap(find.textContaining('7274-1 •'));
        await tester.pumpAndSettle();
        expect(find.byType(Checkbox), findsNothing);
        await search('7274');
        await search('');
        expect(reads, 1);
        await tester.pumpWidget(const SizedBox.shrink());
        watch.complete(_json({'storage_revision': 'closed'}));
        await tester.pumpAndSettle();
      },
          () => MockClient((request) async {
                switch (request.url.path) {
                  case '/v1/mobile/qolip/blocks':
                    return _blocks('shared.0');
                  case '/v1/mobile/qolip/storage/revision':
                    return watch.future;
                  case '/v1/mobile/qolip/locations':
                    return _json({
                      'locations': [_location('7274-9', robi, 2)]
                    });
                  case '/v1/mobile/qolip/products':
                    expect(request.url.queryParameters['placement_warehouse'],
                        'Molds A');
                    reads++;
                    return _json({
                      'placement_filtered': robiFirst,
                      'storage_revision': 'shared.0',
                      'products': [
                        for (final name in names) ...[
                          for (var i = 1; i <= 6; i++) mold(name, i),
                          {...mold(name, 7), 'is_in_use': true},
                          {...mold(name, 8), 'warehouse': 'Molds B'},
                          if (!robiFirst) mold(name, 9),
                        ],
                      ],
                    });
                  default:
                    return _json({'ok': true, 'items': [], 'entries': []});
                }
              }));
    });
  }

  testWidgets('open placement search drops a remotely archived mold',
      (tester) async {
    _setUpQolipSession(tester, 'placement-archive-test');

    final watch = <String, Completer<http.Response>>{};
    var revision = 'test.0';
    var isArchived = false;
    var placementReads = 0;
    var locationReads = 0;

    await http.runWithClient(() async {
      await _pumpQolipHome(tester);
      final initialLocationReads = locationReads;
      expect(watch.keys, ['test.0']);
      await tester.tap(find.byKey(const ValueKey('qolip-grid-cell-A1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search by mold code or product name'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, 'Q-ARCH');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Archive test mold'), findsOneWidget);
      expect(placementReads, 1);
      expect(locationReads, initialLocationReads);

      isArchived = true;
      revision = 'test.1';
      watch['test.0']!.complete(_json({'storage_revision': revision}));
      await tester.pumpAndSettle();
      expect(find.text('Archive test mold'), findsNothing);
      expect(find.text('Q-ARCH'), findsOneWidget);
      expect(placementReads, 2);
      expect(watch.keys, ['test.0', 'test.1']);

      isArchived = false;
      revision = 'test.2';
      watch['test.1']!.complete(_json({'storage_revision': revision}));
      await tester.pumpAndSettle();
      expect(find.text('Archive test mold'), findsOneWidget);
      expect(placementReads, 3);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      watch['test.2']!.complete(_json({'storage_revision': 'test.3'}));
      await tester.pumpAndSettle();
      expect(watch.keys, ['test.0', 'test.1', 'test.2']);
    },
        () => MockClient((request) async {
              switch (request.url.path) {
                case '/v1/mobile/qolip/blocks':
                  return _blocks(revision);
                case '/v1/mobile/qolip/locations':
                  locationReads++;
                  return _json({'locations': []});
                case '/v1/mobile/qolip/products':
                  expect(request.url.queryParameters['placement_warehouse'],
                      'Molds A');
                  placementReads++;
                  return _json({
                    'placement_filtered': true,
                    'storage_revision': revision,
                    'products': [
                      if (!isArchived)
                        {
                          'code': 'ITEM-ARCH',
                          'name': 'Archive test mold',
                          'item_group': 'Tayyor mahsulot',
                          'qolip_code': 'Q-ARCH',
                          'size': 40,
                          'warehouse': 'Molds A',
                          'has_qolip_spec': true,
                        }
                    ],
                  });
                case '/v1/mobile/qolip/storage/revision':
                  final after = request.url.queryParameters['after']!;
                  expect(watch.containsKey(after), isFalse);
                  return (watch[after] = Completer<http.Response>()).future;
                default:
                  return _json({'ok': true, 'items': [], 'entries': []});
              }
            }));
  });
}

void _setUpQolipSession(WidgetTester tester, String ref) {
  tester.view.physicalSize = const Size(950, 1300);
  tester.view.devicePixelRatio = 1;
  SharedPreferences.setMockInitialValues({});
  AppSession.instance.token = ref;
  AppSession.instance.profile = SessionProfile(
    role: UserRole.qolipchi,
    ref: ref,
    displayName: 'Qolipchi',
    legalName: '',
    phone: '',
    avatarUrl: '',
    capabilities: const ['qolip.manage'],
    assignedWarehouses: const ['Molds A'],
  );
  AppSession.instance.revision.value++;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    AppSession.instance.revision.value++;
  });
}

Future<void> _pumpQolipHome(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(
    locale: Locale('en'),
    localizationsDelegates: [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: QolipHomeScreen(),
  ));
  await tester.pumpAndSettle();
}

http.Response _blocks(String revision) => _json({
      'warehouses': ['Molds A'],
      'blocks': [
        {'name': 'A', 'warehouse': 'Molds A'}
      ],
      'storage_revision': revision,
    });

Map<String, Object?> _location(String code, String name, int? column) => {
      'id': code,
      'block': 'A',
      'warehouse': 'Molds A',
      'item_code': code,
      'item_name': name,
      'qolip_code': code,
      'size': 40,
      'quantity': 1,
      'row_letter': column == null ? '' : 'A',
      'column_number': column,
      'location_label': column == null ? '' : 'A$column',
    };
