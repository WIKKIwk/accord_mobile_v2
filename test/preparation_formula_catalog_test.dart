import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/catalog_list_row.dart';
import 'package:accord_mobile_v2/src/core/widgets/filters/expandable_filter_chip.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_order_formula_screen.dart';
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

import 'preparation_material_management_test.dart' as fixtures;

Map<String, dynamic> recipe(int index,
        {String? name, bool noOrders = false, bool canCreate = true}) =>
    {
      'id': 'v$index',
      'formula_code': '95040000000$index',
      'name': name ?? 'Variant $index',
      'product_title': 'Mahsulot $index',
      'set_name': 'Mahsulot $index',
      'product_code': 'P$index',
      'material_id': 'mat-a',
      'material_name': 'PE',
      'can_create': canCreate,
      'order_codes': noOrders ? <String>[] : ['O-$index'],
      'formula_count': index == 1 ? 3 : 0,
      'shares_complete': index == 1,
    };

Map<String, dynamic> part(String name) => {
      'formula_code': '95030000000${name.codeUnitAt(0) - 64}',
      'name': name,
      'share_percent': name == 'A' ? '20.000000' : '40.000000',
      'lines': [
        {'item_code': 'C1', 'name': 'Seriya', 'percent': '100.000000'}
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = fixtures.profile(UserRole.tayyorlovMasteri);
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    AppSession.instance.revision.value++;
  });

  testWidgets('material filter scopes saved recipes and product groups',
      (tester) async {
    final filter =
        find.byKey(const ValueKey('preparation-formulas-material-filter'));
    final product = find.byKey(const ValueKey('preparation-formula-set-set-1'));
    final otherProduct =
        find.byKey(const ValueKey('preparation-formula-set-set-3'));
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaOrdersScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(ExpandableFilterChip<String>), findsOneWidget);
      expect(find.text('Xomashyo: Barchasi'), findsOneWidget);
      expect(find.text('PET formula'), findsOneWidget);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(
          const ValueKey('preparation-formulas-material-mat-a')));
      await tester.pumpAndSettle();
      expect(find.text('Xomashyo: PE'), findsOneWidget);
      expect(find.text('PE formulalari: 1 ta'), findsOneWidget);
      expect(find.text('PE formula'), findsOneWidget);
      expect(find.text('PET formula'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('app-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'PET');
      await tester.pumpAndSettle();
      expect(find.text('Formula topilmadi.'), findsOneWidget);
      await tester.tap(find.text('Mahsulot bo‘yicha'));
      await tester.pumpAndSettle();
      expect(find.text('Xomashyo: PE'), findsOneWidget);
      expect(tester.widget<CatalogListRow>(product).value, '2 ta formula');
      expect(otherProduct, findsNothing);
      await tester.tap(product);
      await tester.pumpAndSettle();
      expect(find.text('PE formula'), findsOneWidget);
      expect(find.text('PE • A'), findsOneWidget);
      expect(find.text('PET formula'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barchasi'));
      await tester.pumpAndSettle();
      expect(tester.widget<CatalogListRow>(product).value, '3 ta formula');
      expect(otherProduct, findsOneWidget);
    }, () => MockClient((request) async {
      expect(request.url.path, '/v1/mobile/preparation/formula-catalog');
      return fixtures.response({
        'sets': [
          {
            'set_id': 'set-1',
            'name': 'Grechka',
            'product_title': 'Grechka',
            'product_code': 'P1',
            'order_codes': ['O-1'],
            'formulas': [
              {...part('A'), 'material_id': 'mat-a', 'material_name': 'PE'},
            ],
          },
          {
            'set_id': 'set-3',
            'name': 'Mosh',
            'product_title': 'Mosh',
            'product_code': 'P3',
            'order_codes': ['O-3'],
            'formulas': [],
          },
        ],
        'formulas': [
          {...recipe(1, name: 'PE formula'), 'material_id': 'MAT-A'},
          {
            ...recipe(2, name: 'PET formula'),
            'product_code': 'P1',
            'material_id': 'mat-b',
            'material_name': 'PET',
          },
          {
            ...recipe(3),
            'material_id': 'mat-b',
            'material_name': 'PET',
          },
        ],
      });
    }));
  });

  testWidgets('the material filter scrolls with both formula lists',
      (tester) async {
    final filter =
        find.byKey(const ValueKey('preparation-formulas-material-filter'));

    Future<void> checkScroll(String key) async {
      final list = find.byKey(PageStorageKey(key));
      expect(filter.hitTestable(), findsOneWidget);
      await tester.drag(list, const Offset(0, -360));
      await tester.pumpAndSettle();
      expect(filter.hitTestable(), findsNothing);
      expect(find.text('Mahsulot bo‘yicha').hitTestable(), findsOneWidget);
      await tester.drag(list, const Offset(0, 360));
      await tester.pumpAndSettle();
      expect(filter.hitTestable(), findsOneWidget);
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaOrdersScreen()));
      await tester.pumpAndSettle();
      await checkScroll('preparation-saved-formulas');
      await tester.tap(find.text('Mahsulot bo‘yicha'));
      await tester.pumpAndSettle();
      await checkScroll('preparation-formula-sets');
    }, () => MockClient((request) async {
      expect(request.url.path, '/v1/mobile/preparation/formula-catalog');
      return fixtures.response({
        'formulas': [for (var i = 1; i <= 16; i++) recipe(i)],
        'sets': [
          for (var i = 1; i <= 16; i++)
            {
              'set_id': 'set-$i',
              'name': 'Mahsulot $i',
              'product_code': 'P$i',
              'product_title': 'Mahsulot $i',
              'order_codes': ['O-$i'],
              'formulas': [],
            },
        ],
      });
    }));
  });

  testWidgets(
      'drawer lists one row per named recipe, including an empty recipe',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: const PreparationScreen(),
        onGenerateRoute: AppRouter.onGenerateRoute,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      final formulas = find.descendant(
        of: find.byType(NavigationDrawer),
        matching: find.text('Formulalar'),
      );
      await Scrollable.ensureVisible(tester.element(formulas), alignment: 0.4);
      await tester.pumpAndSettle();
      await tester.tap(formulas);
      await tester.pumpAndSettle();
      expect(find.byType(PreparationFormulaOrdersScreen), findsOneWidget);
      expect(find.textContaining('Jami formulalar: 3 ta'),
          findsOneWidget);
      expect(find.text('LG'), findsOneWidget);
      expect(find.text('LG • A'), findsNothing);
      for (var i = 1; i <= 3; i++) {
        final row = find.byKey(ValueKey('preparation-catalog-formula-v$i'));
        await tester.ensureVisible(row);
        expect(
            find.descendant(
                of: row, matching: find.textContaining('95040000000$i')),
            findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('app-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'O-2');
      await tester.pumpAndSettle();
      expect(find.text('Variant 2'), findsOneWidget);
      expect(find.text('LG'), findsNothing);
      await tester.enterText(find.byType(EditableText), '950400000003');
      await tester.pumpAndSettle();
      expect(find.text('Variant 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/formula-sets')) return fixtures.response({'sets': []});
              if (request.url.path.endsWith('/snapshot')) {
                return fixtures.response({
                  'warehouses': [],
                  'materials': [],
                  'orders': [],
                  'history': []
                });
              }
              expect(
                  request.url.path, '/v1/mobile/preparation/formula-catalog');
              return fixtures.response({
                'formulas': [
                  recipe(1, name: 'LG'),
                  recipe(2),
                  recipe(3, noOrders: true)
                ]
              });
            }));
  });

  testWidgets('formula FAB opens the first screw editor without an order',
      (tester) async {
    final semantics = tester.ensureSemantics();
    Map<String, dynamic>? created;
    var compositionSaved = false;
    var additivesSaved = false;
    var snapshotReads = 0;
    const scope = '@preparation/material/mat-b';
    const additives = [
      ('C2', 'Qo‘shimcha A', '2'),
      ('C3', 'Qo‘shimcha B', '1'),
      ('C4', 'Qo‘shimcha C', '4'),
    ];
    final screwA = {
      ...part('A'),
      'share_percent': '100.000000',
      'lines': [
        {'item_code': 'C1', 'name': 'Seriya', 'percent': '100.000000'},
      ],
    };
    final savedAdditives = [
      for (final (code, name, percent) in additives)
        {
          'item_code': code,
          'name': name,
          'percent': '$percent.000000',
          'additive': true,
        },
    ];
    final pet = {
      ...recipe(2),
      'material_id': 'mat-b',
      'material_name': 'PET',
    };
    final materialRecipe = {
      ...recipe(4, name: 'Aralashma', noOrders: true),
      'product_code': scope,
      'product_title': '',
      'material_id': 'mat-b',
      'material_name': 'PET',
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaOrdersScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(
          const ValueKey('preparation-formulas-material-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(
          const ValueKey('preparation-formulas-material-mat-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Amallar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Formula yaratish').last);
      await tester.pumpAndSettle();
      expect(find.text('Shnek formulasiga nom bering'), findsOneWidget);
      expect(find.text('Buyurtmani tanlang'), findsNothing);
      expect(find.text('Xomashyoni tanlang'), findsNothing);
      expect(snapshotReads, 0);
      expect(created, isNull);
      await tester.enterText(
          find.byKey(const ValueKey('preparation-variant-name')), 'Aralashma');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('preparation-variant-create')));
      await tester.pumpAndSettle();
      expect(created, containsPair('product_code', scope));
      expect(created, containsPair('material_id', 'mat-b'));
      expect(created, containsPair('name', 'Aralashma'));
      expect(created, isNot(contains('order_id')));
      final screen = find.byType(PreparationOrderFormulaScreen);
      final editor = tester.widget<PreparationOrderFormulaScreen>(screen);
      expect(editor.variantId, 'v4');
      expect(editor.orderId, isEmpty);
      expect(editor.manageSavedFormula, isTrue);
      expect(editor.allowAddingFormula, isTrue);
      expect(editor.materialName, 'PET');
      expect(find.text('Yangi formula'), findsOneWidget);
      expect(find.text('Formula: A'), findsOneWidget);
      final ingredient =
          find.byKey(const ValueKey('preparation-formula-pick-0'));
      await tester.ensureVisible(ingredient);
      await tester.tap(ingredient);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seriya').last);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('preparation-formula-percent-0')), '100');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpAndSettle();
      final scrollable =
          find.descendant(of: screen, matching: find.byType(Scrollable)).first;
      Future<void> show(Finder target, {double delta = 200}) async {
        await tester.scrollUntilVisible(target, delta, scrollable: scrollable);
        await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
        await tester.pumpAndSettle();
      }

      final openAdditives =
          find.byKey(const ValueKey('preparation-recipe-additives-edit'));
      await show(openAdditives, delta: -200);
      await tester.tap(openAdditives);
      await tester.pumpAndSettle();
      final additiveCard =
          find.byKey(const ValueKey('preparation-recipe-additives'));
      final cancelAdditives = find.descendant(
        of: additiveCard,
        matching: find.widgetWithText(OutlinedButton, 'Bekor qilish'),
      );
      final saveAdditives =
          find.byKey(const ValueKey('preparation-recipe-additives-save'));
      final cancelRect = tester.getRect(cancelAdditives);
      final saveRect = tester.getRect(saveAdditives);
      expect(cancelRect.top, saveRect.top);
      expect(cancelRect.right, lessThan(saveRect.left));
      expect(tester.widget<FilledButton>(saveAdditives).onPressed, isNull);
      expect(find.text('1-qo‘shimchada seriyo tanlanmagan'), findsNothing);
      final kgInput = find.widgetWithText(TextField, 'Tayyor aralashma (kg)');
      expect(kgInput, findsNothing);

      for (final (index, (_, name, percent)) in additives.indexed) {
        if (index > 0) {
          final add = find.byKey(const ValueKey('preparation-formula-add-additive'));
          await show(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
        }
        final pick =
            find.byKey(ValueKey('preparation-formula-additive-pick-$index'));
        await show(pick, delta: -200);
        await tester.tap(pick);
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
        final input =
            find.byKey(ValueKey('preparation-formula-additive-percent-$index'));
        await show(input);
        await tester.enterText(input, percent);
        await tester.pump();
      }
      expect(kgInput, findsNothing);
      for (final (_, name, percent) in additives) {
        expect(find.text('$name · $percent%'), findsOneWidget);
      }
      await show(saveAdditives);
      await tester.tap(saveAdditives);
      await tester.pumpAndSettle();
      expect(additivesSaved, isTrue);
      expect(compositionSaved, isFalse);
      final save = find.byKey(const ValueKey('preparation-formula-save'));
      await show(save);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(compositionSaved, isTrue);
      final savedPercentage = find.text('Qo‘shimcha A · 2%');
      await show(savedPercentage, delta: -200);
      expect(savedPercentage, findsOneWidget);
      expect(kgInput, findsNothing);
      Navigator.of(tester.element(screen)).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('preparation-catalog-formula-v4')), findsOneWidget);
      expect(find.text('Xomashyo: PET'), findsOneWidget);
    }, () => MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/preparation/formula-catalog':
          return fixtures.response({
            'formulas': [
              recipe(1),
              pet,
              if (created != null)
                {...materialRecipe, 'shares_complete': compositionSaved},
            ],
          });
        case '/v1/mobile/preparation/formula-variants':
          expect(request.method, 'POST');
          created = jsonDecode(request.body) as Map<String, dynamic>;
          expect(created!['request_id'], isNotEmpty);
          return fixtures.response(materialRecipe);
        case '/v1/mobile/preparation/snapshot':
          snapshotReads++;
          return fixtures.response({
            'warehouses': [],
            'materials': [
              {'item_code': 'C1', 'name': 'Seriya', 'balances': []},
              for (final (code, name, _) in additives)
                {'item_code': code, 'name': name, 'balances': []},
            ],
            'orders': [],
            'history': [],
          });
        case '/v1/mobile/preparation/formulas':
          expect(request.method, 'POST');
          expect(request.url.queryParameters, {'variant_id': 'v4'});
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, containsPair('product_code', scope));
          expect(body, containsPair('material_id', 'mat-b'));
          expect(body, containsPair('name', 'A'));
          expect(body['lines'], [
            {'item_code': 'C1', 'percent': '100.000000'},
          ]);
          compositionSaved = true;
          return fixtures.response({'product_code': scope, ...screwA});
        case '/v1/mobile/preparation/formula-variants/additives':
          expect(request.method, 'PATCH');
          expect(request.url.queryParameters, {
            'product_code': scope, 'material_id': 'mat-b', 'variant_id': 'v4',
          });
          expect(jsonDecode(request.body), {
            'additives': [
              for (final (code, _, percent) in additives)
                {'item_code': code, 'percent': '$percent.000000', 'additive': true},
            ],
          });
          additivesSaved = true;
          return fixtures.response({'additives': savedAdditives});
        case '/v1/mobile/preparation/formulas/saved':
          expect(request.url.queryParameters, {
            'product_code': scope, 'material_id': 'mat-b', 'variant_id': 'v4',
          });
          return fixtures.response({
            'product_code': scope,
            'formulas': [if (compositionSaved) screwA],
            'additives': additivesSaved ? savedAdditives : [],
          });
        default:
          throw StateError('Unexpected request: ${request.url.path}');
      }
    })).whenComplete(semantics.dispose);
  });

  testWidgets('formula FAB can pick an assigned material from an empty catalog',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaOrdersScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Amallar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Formula yaratish').last);
      await tester.pumpAndSettle();
      expect(find.text('Xomashyoni tanlang'), findsOneWidget);
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      expect(find.text('Shnek formulasiga nom bering'), findsOneWidget);
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(find.byType(PreparationOrderFormulaScreen), findsNothing);
    }, () => MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/preparation/formula-catalog':
          return fixtures.response({'formulas': []});
        case '/v1/mobile/preparation/snapshot':
          return fixtures.response({
            'warehouses': [],
            'materials': [],
            'orders': [],
            'history': [],
            'responsibilities': [
              {'material_id': 'mat-a', 'material_name': 'PE'},
              {'material_id': 'mat-c', 'material_name': 'CPP'},
            ],
          });
        default:
          throw StateError('Unexpected request: ${request.url.path}');
      }
    })).whenComplete(semantics.dispose);
  });

  for (final used in [false, true]) {
    testWidgets('catalog delete confirms and ${used ? 'archives used' : 'deletes unused'} recipe',
        (tester) async {
      var writes = 0;
      final row = find.byKey(const ValueKey('preparation-catalog-formula-v1'));
      Future<void> confirm() async {
        final title = find.descendant(of: row, matching: find.text('Variant 1'));
        final before = tester.getTopLeft(title).dx;
        await tester.longPress(row);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(title).dx, before);
        await tester.tap(find.text('O‘chirish'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Joriy ishlar va tarix o‘zgarmaydi'), findsOneWidget);
        expect(find.textContaining('yangi ishlar uchun'), findsOneWidget);
      }

      await http.runWithClient(() async {
        await tester.pumpWidget(fixtures.app(home: const PreparationFormulaCatalogScreen()));
        await tester.pumpAndSettle();
        await confirm();
        await tester.tap(find.text('Bekor qilish'));
        await tester.pumpAndSettle();
        expect(writes, 0);
        await confirm();
        await tester.tap(find.text('O‘chirish').last);
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(row, findsNothing);
        expect(find.text(used ? 'Formula arxivlandi' : 'Formula o‘chirildi'), findsOneWidget);
      }, () => MockClient((request) async {
        if (request.url.path == '/v1/mobile/preparation/formula-catalog') {
          return fixtures.response({'formulas': [
            if (writes == 0) recipe(1, noOrders: !used, canCreate: !used),
          ]});
        }
        expect(request.method, 'DELETE');
        expect(request.url.path, '/v1/mobile/preparation/formula-variants');
        expect(request.url.queryParameters, {'variant_id': 'v1'});
        writes++;
        return fixtures.response({'variant_id': 'v1', 'archived': used, 'deleted': !used});
      }));
    });
  }

  testWidgets('a rejected product recipe deletion keeps the recipe visible',
      (tester) async {
    var deletes = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(fixtures.app(
          home: const PreparationFormulaOrdersScreen(initialSaved: false)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preparation-formula-set-set-1')));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('preparation-product-recipe-v1'));
      // The product page keeps an indeterminate progress bar behind the sheet.
      await tester.longPress(row);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('O‘chirish'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('O‘chirish').last);
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(row, findsOneWidget);
      expect(find.text('Bu formulani boshqarish huquqingiz yo‘q'), findsOneWidget);
    }, () => MockClient((request) async {
      if (request.method == 'DELETE') {
        expect(request.url.queryParameters, {'variant_id': 'v1'});
        deletes++;
        return fixtures.response({'error': 'Forbidden'}, 403);
      }
      return fixtures.response({
        'sets': [
          {
            'set_id': 'set-1',
            'name': 'Mahsulot 1',
            'product_title': 'Mahsulot 1',
            'product_code': 'P1',
            'order_codes': ['O-1'],
            'formulas': [
              {...part('A'), 'material_id': 'mat-a', 'material_name': 'PE', 'variant_id': 'v1'},
            ],
          },
        ],
        'formulas': [recipe(1)],
      });
    }));
  });

  testWidgets('long press assigns several materials to one recipe and clears them',
      (tester) async {
    const materials = [
      {'material_id': 'mat-a', 'material_name': 'PE'},
      {'material_id': 'mat-b', 'material_name': 'PE oq'},
      {'material_id': 'mat-c', 'material_name': 'CPP'},
    ];
    var selected = <String>[];
    var writes = 0;
    final row = find.byKey(const ValueKey('preparation-catalog-formula-v1'));
    Future<void> open() async {
      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mos xomashyolar'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNWidgets(2));
      expect(find.textContaining('Asosiy xomashyo: PE'), findsOneWidget);
      final confirm = find.byTooltip('Xomashyolarni saqlash');
      final button = tester.widget<IconButton>(find.ancestor(
          of: confirm, matching: find.byType(IconButton)).first);
      expect(button.style?.foregroundColor?.resolve({}),
          Theme.of(tester.element(confirm)).colorScheme.onPrimary);
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(fixtures.app(home: const PreparationFormulaOrdersScreen()));
      await tester.pumpAndSettle();
      await open();
      await tester.tap(find.text('CPP'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(writes, 0);
      await open();
      await tester.tap(find.text('PE oq'));
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Xomashyolarni saqlash'));
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(selected, ['mat-b', 'mat-c']);
      expect(row, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('preparation-formulas-material-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preparation-formulas-material-mat-c')));
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      await open();
      expect(tester.widgetList<Checkbox>(find.byType(Checkbox)).every((box) => box.value!), isTrue);
      await tester.tap(find.text('CPP'));
      await tester.tap(find.text('PE oq'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Xomashyolarni saqlash'));
      await tester.pumpAndSettle();
      expect(writes, 2);
      expect(selected, isEmpty);
      expect(row, findsOneWidget);
    }, () => MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/preparation/formula-catalog':
          return fixtures.response({'formulas': [
            {
              ...recipe(1),
              'additional_materials': materials
                  .where((item) => selected.contains(item['material_id'])).toList(),
            },
          ]});
        case '/v1/mobile/preparation/snapshot':
          return fixtures.response({
            'materials': [], 'orders': [], 'history': [], 'responsibilities': materials,
          });
        case '/v1/mobile/preparation/formula-variants/materials':
          expect(request.method, 'PATCH');
          final body = jsonDecode(request.body) as Map;
          expect(body['variant_id'], 'v1');
          selected = List<String>.from(body['additional_material_ids'] as List);
          writes++;
          return fixtures.response(body);
        default:
          throw StateError(request.url.path);
      }
    }));
  });

  testWidgets('catalog rename saves the same recipe without an order scope',
      (tester) async {
    var name = 'LG';
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaCatalogScreen()));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('preparation-catalog-formula-v1'));
      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nomini o‘zgartirish'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('preparation-variant-name')), 'Catalog LG');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('preparation-variant-rename')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: row, matching: find.text('Catalog LG')),
          findsOneWidget);
      expect(find.textContaining('950400000001'), findsOneWidget);
    }, () => MockClient((request) async {
      if (request.method == 'GET') {
        expect(request.url.path, endsWith('/formula-catalog'));
        return fixtures.response({'formulas': [recipe(1, name: name)]});
      }
      expect(request.method, 'PATCH');
      expect(request.url.path, endsWith('/formula-variants'));
      expect(request.url.queryParameters, {
        'product_code': 'P1',
        'material_id': 'mat-a',
        'variant_id': 'v1',
      });
      name = (jsonDecode(request.body) as Map)['name'] as String;
      return fixtures.response({'id': 'v1', 'name': name});
    }));
  });

  testWidgets('opening LG shows and manages A, B and C inside the same recipe',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var deleted = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaCatalogScreen()));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('preparation-catalog-formula-v1')));
      await tester.pumpAndSettle();
      final screen = tester.widget<PreparationOrderFormulaScreen>(
          find.byType(PreparationOrderFormulaScreen));
      expect(screen.variantId, 'v1');
      expect(screen.variantName, 'LG');
      expect(screen.variantCode, '950400000001');
      expect(find.text('Formula kodi: 950400000001'), findsOneWidget);
      expect(find.text('Ichki formulalar (3)'), findsOneWidget);
      for (final name in ['A', 'B', 'C']) {
        final card = find.byKey(ValueKey('preparation-formula-card-$name'));
        await tester.ensureVisible(card);
        expect(card, findsOneWidget);
      }
      expect(find.textContaining('950300000001'), findsNothing);
      final editB = find.byKey(const ValueKey('preparation-formula-edit-B'));
      await tester.ensureVisible(editB);
      final headerB =
          find.ancestor(of: editB, matching: find.byType(Card)).first;
      await tester.tap(
          find.descendant(of: headerB, matching: find.byTooltip('O‘chirish')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('O‘chirish').last);
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
      expect(find.byKey(const ValueKey('preparation-formula-card-B')),
          findsNothing);
      Navigator.of(tester.element(find.byType(PreparationOrderFormulaScreen)))
          .pop();
      await tester.pumpAndSettle();
      expect(find.text('LG'), findsOneWidget);
      expect(find.textContaining('950400000001'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/formula-catalog')) {
                return fixtures.response({
                  'formulas': [recipe(1, name: 'LG')]
                });
              }
              if (request.url.path.endsWith('/snapshot')) {
                return fixtures.response({
                  'warehouses': [],
                  'materials': [],
                  'orders': [],
                  'history': []
                });
              }
              expect(request.url.path, '/v1/mobile/preparation/formulas/saved');
              if (request.method == 'GET') {
                expect(request.url.queryParameters['variant_id'], 'v1');
                return fixtures.response({
                  'product_code': 'P1',
                  'formulas': [part('A'), if (!deleted) part('B'), part('C')]
                });
              }
              expect(request.method, 'DELETE');
              expect(request.url.queryParameters, {
                'product_code': 'P1',
                'material_id': 'mat-a',
                'variant_id': 'v1',
                'name': 'B'
              });
              deleted = true;
              return fixtures.response({'deleted': true});
            }));
  });

  testWidgets('catalog can add an internal formula to the selected recipe',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var created = false;
    final semantics = tester.ensureSemantics();
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaCatalogScreen()));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('preparation-catalog-formula-v1')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Amallar'));
      await tester.pumpAndSettle();
      expect(find.text('Ishlab chiqarishni boshlash'), findsNothing);
      await tester.tap(find.text('Ichki formula qo‘shish').last);
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('preparation-formula-pick-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seriya').last);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('preparation-formula-percent-0')), '100');
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('preparation-formula-save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(created, isTrue);
      expect(find.byKey(const ValueKey('preparation-formula-card-D')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/formula-catalog')) {
                return fixtures.response({
                  'formulas': [recipe(1, name: 'LG')]
                });
              }
              if (request.url.path.endsWith('/snapshot')) {
                return fixtures.response({
                  'warehouses': [],
                  'materials': [
                    {'item_code': 'C1', 'name': 'Seriya', 'balances': []}
                  ],
                  'orders': [],
                  'history': []
                });
              }
              if (request.method == 'GET') {
                expect(
                    request.url.path, '/v1/mobile/preparation/formulas/saved');
                return fixtures.response({
                  'product_code': 'P1',
                  'formulas': [
                    part('A'),
                    part('B'),
                    part('C'),
                    if (created) part('D')
                  ]
                });
              }
              expect(request.method, 'POST');
              expect(request.url.path, '/v1/mobile/preparation/formulas');
              expect(request.url.queryParameters['variant_id'], 'v1');
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['name'], 'D');
              expect(body['product_code'], 'P1');
              created = true;
              return fixtures.response({
                'product_code': 'P1',
                'name': 'D',
                'lines': [part('D')['lines'][0]]
              });
            })).whenComplete(semantics.dispose);
  });

  testWidgets(
      'an account change clears formulas and discards an in-flight read',
      (tester) async {
    final reply = Completer<http.Response>();
    await http.runWithClient(() async {
      await tester.pumpWidget(
          fixtures.app(home: const PreparationFormulaCatalogScreen()));
      await tester.pump();
      AppSession.instance.profile = null;
      AppSession.instance.revision.value++;
      await tester.pump();
      reply.complete(fixtures.response({
        'formulas': [recipe(1)]
      }));
      await tester.pumpAndSettle();
      expect(find.text('Akkaunt o‘zgargan. Sahifani qayta oching'),
          findsOneWidget);
      expect(find.textContaining('950400000001'), findsNothing);
      expect(AppRouter.canOpenRoute(AppRoutes.preparationFormulas), isFalse);
      expect(tester.takeException(), isNull);
    }, () => MockClient((_) => reply.future));
  });
}
