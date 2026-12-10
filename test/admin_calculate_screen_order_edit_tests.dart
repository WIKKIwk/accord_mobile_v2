part of 'admin_calculate_screen_test.dart';

void _registerOpenedOrderEditTests() {
  testWidgets('opened Temir switch shows a downstream block and enables only after success',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    final template = _template(itemCode: 'ITEM-1').copyWith(
      status: 'Rulon',
      sourceMapId: 'zakaz-1234',
      productionOptions: const CalculateOrderProductionOptions(
        printMethod: 'metal',
        coldGlue: false,
      ),
    );
    final source = OpenedOrderEditSource.fromJson({
      'revision': 0,
      'map': {'id': 'zakaz-1234'},
      'template': template.toJson(),
    });
    const warning = 'Bosmadan keyingi jarayon allaqachon boshlangan.';
    var enableRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/v1/mobile/admin/production-maps/order-edit') {
        expect(request.method, 'PUT');
        expect(request.url.queryParameters['flexo_lak'], 'true');
        if (++enableRequests == 1) {
          return http.Response(jsonEncode({'error': warning}), 409);
        }
        return http.Response(jsonEncode({
          'enabled': true,
          'source': {
            ...source.original,
            'revision': 1,
            'template': {
              ...template.toJson(),
              'production_options': {
                'print_method': 'metal', 'cold_glue': false, 'flexo_lak': true,
              },
            },
          },
        }), 200);
      }
      if (request.url.path == '/v1/mobile/calculate/orders') {
        return http.Response('{"templates":[]}', 200);
      }
      if (request.url.path == '/v1/mobile/calculate/print-side') {
        return http.Response('{"standard_print_side":null}', 200);
      }
      throw StateError('Unexpected request ${request.url}');
    });
    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, openedOrder: source);
      final tile = find.widgetWithText(SwitchListTile, 'Flexo lak');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text(warning), findsOneWidget);
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(tester.widget<SwitchListTile>(tile).onChanged, isNotNull);
      await tester.pump(const Duration(seconds: 6));
    }, () => client);
  });

  testWidgets('Flexo lak asks again for changed rolls and cancel keeps the switch off',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    final template = _template(itemCode: 'ITEM-1').copyWith(
      status: 'Rulon', sourceMapId: 'zakaz-1234',
      productionOptions: const CalculateOrderProductionOptions(printMethod: 'metal', coldGlue: false),
    );
    final source = OpenedOrderEditSource.fromJson({
      'revision': 0, 'map': {'id': 'zakaz-1234'}, 'template': template.toJson(),
    });
    final tokens = <String?>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/order-edit')) {
        expect(request.url.queryParameters['roll_confirmation'], 'true');
        expect(request.method, 'PUT');
        final token = request.body.isEmpty ? null : jsonDecode(request.body)['confirmation_token'] as String?;
        tokens.add(token);
        if (token != 'second') {
          return http.Response(jsonEncode({
            'enabled': false, 'partial_count': token == null ? 7 : 6,
            'confirmation_token': token == null ? 'first' : 'second',
          }), 200);
        }
        return http.Response(jsonEncode({
          'enabled': true, 'partial_count': 6,
          'source': {...source.original, 'revision': 1, 'template': {
            ...template.toJson(), 'production_options': {
              'print_method': 'metal', 'cold_glue': false, 'flexo_lak': true,
            },
          }},
        }), 200);
      }
      return http.Response('{"templates":[],"standard_print_side":null}', 200);
    });
    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, openedOrder: source);
      final tile = find.widgetWithText(SwitchListTile, 'Flexo lak');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.textContaining('7 ta rulon'), findsOneWidget);
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      expect(tokens, [null]);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yuborish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rulonlar ro‘yxati o‘zgardi.'), findsOneWidget);
      expect(find.textContaining('6 ta rulon'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.tap(find.text('Yuborish'));
      await tester.pumpAndSettle();
      expect(tokens, [null, null, 'first', 'second']);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(find.text('6 ta rulonga yoqildi'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    }, () => client);
  });

  testWidgets('disabling lacquer keeps the switch on until the current roll selection is confirmed',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    final template = _template(itemCode: 'ITEM-1').copyWith(
      status: 'Rulon', sourceMapId: 'zakaz-1234',
      productionOptions: const CalculateOrderProductionOptions(
        printMethod: 'metal', coldGlue: false, flexoLak: true,
      ),
    );
    final source = OpenedOrderEditSource.fromJson({
      'revision': 1, 'map': {'id': 'zakaz-1234'}, 'template': template.toJson(),
    });
    final tokens = <String?>[];
    final client = MockClient((request) async {
      if (!request.url.path.endsWith('/order-edit')) {
        return http.Response('{"templates":[],"standard_print_side":null}', 200);
      }
      expect(request.method, 'PUT');
      final body = jsonDecode(request.body) as Map;
      expect(body['enabled'], false);
      final token = body['confirmation_token'] as String?;
      tokens.add(token);
      if (token != 'current') {
        return http.Response(jsonEncode({
          'enabled': true, 'partial_count': token == null ? 1 : 0,
          'history_retained': token != null,
          'confirmation_token': token == null ? 'previous' : 'current',
        }), 200);
      }
      return http.Response(jsonEncode({
        'enabled': false, 'history_retained': true, 'partial_count': 0,
        'source': {...source.original, 'revision': 2, 'template': {
          ...template.toJson(), 'production_options': {
            'print_method': 'metal', 'cold_glue': false, 'flexo_lak': false,
          },
        }},
      }), 200);
    });
    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, openedOrder: source);
      final tile = find.widgetWithText(SwitchListTile, 'Flexo lak');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.textContaining('Kutayotgan 1 ta rulon'), findsOneWidget);
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('O‘chirish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Flexo lak bosqichi mapda saqlanadi'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(find.text('O‘chirish'));
      await tester.pumpAndSettle();
      expect(tokens, [null, null, 'previous', 'current']);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.pump(const Duration(seconds: 6));
    }, () => client);
  });

  testWidgets('alternate micron results show thickness and save the confirmed plan',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    final template = _template(itemCode: 'ITEM-1').copyWith(
      kg: 100,
      status: 'Rulon',
      frameProductSizeMm: 985,
      widthMm: 1000,
      sourceMapId: 'zakaz-1234',
      layers: const [CalculateLayerInput(material: 'OPP', micron: '12')],
    );
    final source = OpenedOrderEditSource.fromJson({
      'map': {'id': 'zakaz-1234', 'base_length': 10000},
      'revision': 0,
      'template': template.toJson(),
    });
    Map<String, dynamic>? saved;
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/calculate/orders':
          return http.Response('{"templates": []}', 200);
        case '/v1/mobile/calculate/print-side':
          return http.Response('{"standard_print_side": null}', 200);
        case '/v1/mobile/calculate':
          final body = jsonDecode(request.body) as Map;
          expect(body['layers'], [
            {'material': 'OPP', 'micron': '12', 'alternative_microns': [18]},
          ]);
          return http.Response(jsonEncode({
            'ok': true,
            'width_mm': 1000,
            'kg': 100,
            'waste_percent': 5,
            'results': [
              {'base_length': 9208, 'rounded_length': 10000, 'total_gsm': 10.86},
              {
                'base_length': 6139,
                'rounded_length': 6500,
                'total_gsm': 16.29,
                'micron_overrides': [{'layer_index': 0, 'micron': 18}],
              },
            ],
          }), 200);
        case '/v1/mobile/admin/production-maps/order-edit':
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          saved = body['template'] as Map<String, dynamic>;
          return http.Response(jsonEncode({...source.original, 'template': saved}), 200);
      }
      throw StateError('Unexpected request ${request.url.path}');
    });

    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, openedOrder: source);
      tester.view.physicalSize = const Size(430, 3000);
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('calculate-add-alternative-micron-0'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)), '18');
      await tester.tap(find.text('Saqlash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hisoblash'));
      await tester.pumpAndSettle();

      expect(find.textContaining('OPP 12 µm'), findsOneWidget);
      expect(find.textContaining('OPP 18 µm'), findsOneWidget);
      final choose = find.text('Rejaga tanlash');
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ishlab chiqarish rejasi 10'), findsOneWidget);
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      final save = find.text('O‘zgarishlarni saqlash');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved?['layers'], [
        {'material': 'OPP', 'micron': '12', 'alternative_microns': [18], 'planned_micron': 18},
      ]);
    }, () => client);
  });

  testWidgets(
      'alternative card lets user pick a different material and micron and saves planned alternative',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    final template = _template(itemCode: 'ITEM-1').copyWith(
      kg: 100,
      status: 'Rulon',
      frameProductSizeMm: 985,
      widthMm: 1000,
      sourceMapId: 'zakaz-1234',
      layers: const [
        CalculateLayerInput(
          materialId: 'builtin-opp',
          material: 'OPP',
          micron: '12',
        ),
      ],
    );
    final source = OpenedOrderEditSource.fromJson({
      'map': {'id': 'zakaz-1234', 'base_length': 10000},
      'revision': 0,
      'template': template.toJson(),
    });
    Map<String, dynamic>? saved;
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/calculate/orders':
          return http.Response('{"templates": []}', 200);
        case '/v1/mobile/calculate/print-side':
          return http.Response('{"standard_print_side": null}', 200);
        case '/v1/mobile/admin/calculate-materials':
          return http.Response(
            jsonEncode({
              'materials': [
                {
                  'id': 'builtin-opp',
                  'name': 'OPP',
                  'density_g_cm3': 0.905,
                  'variants': [{'micron': 12}, {'micron': 18}],
                },
                {
                  'id': 'builtin-pet',
                  'name': 'PET',
                  'density_g_cm3': 1.4,
                  'variants': [{'micron': 12}],
                },
              ],
            }),
            200,
          );
        case '/v1/mobile/calculate':
          final body = jsonDecode(request.body) as Map;
          expect(body['layers'], [
            {
              'material_id': 'builtin-opp',
              'material': 'OPP',
              'micron': '12',
              'alternatives': [
                {'material_id': 'builtin-pet', 'material': 'PET', 'micron': 12},
              ],
            },
          ]);
          return http.Response(
            jsonEncode({
              'ok': true,
              'width_mm': 1000,
              'kg': 100,
              'waste_percent': 5,
              'results': [
                {'base_length': 9208, 'rounded_length': 10000, 'total_gsm': 10.86},
                {
                  'base_length': 5952,
                  'rounded_length': 6500,
                  'total_gsm': 16.8,
                  'micron_overrides': [
                    {
                      'layer_index': 0,
                      'material_id': 'builtin-pet',
                      'material': 'PET',
                      'micron': 12,
                    },
                  ],
                },
              ],
            }),
            200,
          );
        case '/v1/mobile/admin/production-maps/order-edit':
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          saved = body['template'] as Map<String, dynamic>;
          return http.Response(
            jsonEncode({...source.original, 'template': saved}),
            200,
          );
      }
      throw StateError('Unexpected request ${request.url.path}');
    });

    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, openedOrder: source);
      tester.view.physicalSize = const Size(430, 3000);
      await tester.pumpAndSettle();

      final add = find.byKey(const ValueKey('calculate-add-alternative-micron-0'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();

      // Default material in dialog is OPP; tap picker to switch to PET.
      final picker =
          find.byKey(const ValueKey('calculate-alternative-material-picker'));
      expect(find.descendant(of: picker, matching: find.text('OPP')),
          findsOneWidget);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text('PET').last);
      await tester.pumpAndSettle();
      expect(find.descendant(of: picker, matching: find.text('PET')),
          findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '12',
      );
      await tester.tap(find.text('Saqlash'));
      await tester.pumpAndSettle();

      // Cross-material chip shows both material name and micron.
      expect(find.widgetWithText(InputChip, 'PET 12 µm'), findsOneWidget);

      await tester.tap(find.text('Hisoblash'));
      await tester.pumpAndSettle();

      expect(find.text('1-qavat · OPP 12 µm'), findsOneWidget);
      expect(find.text('1-qavat · PET 12 µm'), findsOneWidget);

      final choose = find.text('Rejaga tanlash');
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();

      final save = find.text('O‘zgarishlarni saqlash');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.containsKey('production_options'), isFalse);
      expect(saved!['status'], template.status);
      expect(saved?['layers'], [
        {
          'material_id': 'builtin-opp',
          'material': 'OPP',
          'micron': '12',
          'alternatives': [
            {'material_id': 'builtin-pet', 'material': 'PET', 'micron': 12},
          ],
          'planned_alternative': {
            'material_id': 'builtin-pet',
            'material': 'PET',
            'micron': 12,
          },
        },
      ]);
    }, () => client);
  });

  for (final unresolved in [false, true]) {
    testWidgets('opened order material locks protect assigned layers (unresolved=$unresolved)',
        (tester) async {
      await TestModeController.instance.setEnabled(true);
      resetMobileApiTestModeData();
      final template = _flexoTemplate().copyWith(
          kg: 500, product: 'Product', orderNumber: '1234', sourceMapId: 'zakaz-1234');
      final source = OpenedOrderEditSource.fromJson({
        'map': {'id': 'zakaz-1234'},
        'revision': 0,
        'template': template.toJson(),
        'restrictions': {
          'locked_layer_indices': unresolved ? [0, 1] : [0],
          'dimensions_locked': true,
          'layer_structure_locked': true,
          'unresolved_materials': unresolved,
        },
      });
      await _pumpCalculateScreen(tester, openedOrder: source);
      tester.view.physicalSize = const Size(430, 3000);
      await tester.pumpAndSettle();
      final first = find.byKey(const ValueKey('calculate-layer-micron-0'));
      final second = find.byKey(const ValueKey('calculate-layer-micron-1'));
      expect(tester.widget<TextFormField>(first).enabled, isFalse);
      expect(tester.widget<TextFormField>(second).enabled, !unresolved);
      final lockedPicker = find.ancestor(of: find.text('pet'), matching: find.byType(InkWell));
      expect(tester.widget<InkWell>(lockedPicker).onTap, isNull);
      final edge = find.descendant(
          of: find.byKey(const ValueKey('calculate-edge-allowance')),
          matching: find.byType(TextFormField));
      expect(tester.widget<TextFormField>(edge).enabled, isFalse);
      for (final value in ['250', '3']) {
        final field = find.byWidgetPredicate((widget) =>
            widget is TextFormField && widget.controller?.text == value);
        expect(tester.widget<TextFormField>(field).enabled, isFalse);
      }
      final multiple = find.byKey(const ValueKey('calculate-multiple-products'));
      expect(tester.widget<SwitchListTile>(multiple).onChanged, isNull);
      final addLayer = find.widgetWithIcon(FilledButton, Icons.add_rounded);
      expect(tester.widget<FilledButton>(addLayer).onPressed, isNull);
      expect(find.byIcon(Icons.remove_circle_outline_rounded), findsNothing);
      if (!unresolved) {
        await tester.enterText(second, '45');
        expect(tester.widget<TextFormField>(second).controller!.text, '45');
      }
      final kg = find.widgetWithText(TextFormField, 'KG');
      expect(tester.widget<TextFormField>(kg).enabled, isTrue);
      await tester.enterText(kg, '600');
      expect(tester.widget<TextFormField>(kg).controller!.text, '600');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('opened order material locks preserve multi-product dimensions',
      (tester) async {
    await TestModeController.instance.setEnabled(true);
    resetMobileApiTestModeData();
    final template = _mixedTemplate().copyWith(
        kg: 500, orderNumber: '1234', sourceMapId: 'zakaz-1234');
    final source = OpenedOrderEditSource.fromJson({
      'map': {'id': 'zakaz-1234'},
      'revision': 0,
      'template': template.toJson(),
      'restrictions': {
        'locked_layer_indices': [0],
        'dimensions_locked': true,
        'layer_structure_locked': true,
        'unresolved_materials': false,
      },
    });
    await _pumpCalculateScreen(tester, openedOrder: source);
    tester.view.physicalSize = const Size(430, 5000);
    await tester.pumpAndSettle();
    final widths = find.widgetWithText(TextFormField, '1 ta kadrning eni');
    expect(widths, findsNWidgets(4));
    for (final field in tester.widgetList<TextFormField>(widths)) {
      expect(field.enabled, isFalse);
    }
    final add = find.widgetWithText(OutlinedButton, 'Mahsulot qo‘shish');
    expect(tester.widget<OutlinedButton>(add).onPressed, isNull);
    for (final field in tester.widgetList<IconButton>(
        find.byWidgetPredicate((widget) => widget is IconButton &&
            widget.tooltip == 'Mahsulotni olib tashlash'))) {
      expect(field.onPressed, isNull);
    }
    expect(tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Umumiy KG')).enabled, isTrue);
    expect(tester.widget<TextFormField>(
        find.byKey(const ValueKey('calculate-layer-micron-1'))).enabled, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'opened order edit preloads KG and exposes only update after fresh calculation',
      (tester) async {
    await TestModeController.instance.setEnabled(true);
    resetMobileApiTestModeData();
    final template = _flexoTemplate()
        .copyWith(kg: 500, orderNumber: '1234', sourceMapId: 'zakaz-1234');
    final source = OpenedOrderEditSource.fromJson({
      'map': {'id': 'zakaz-1234'},
      'revision': 0,
      'template': template.toJson(),
    });
    await _pumpCalculateScreen(tester, openedOrder: source);
    tester.view.physicalSize = const Size(430, 3000);
    await tester.pumpAndSettle();
    final kg = find.widgetWithText(TextFormField, 'KG');
    expect(tester.widget<TextFormField>(kg).controller!.text, '500');
    expect(find.text('O‘zgarishlarni saqlash'), findsNothing);
    await _calculateFlexo(tester);
    expect(find.text('O‘zgarishlarni saqlash'), findsOneWidget);
    expect(find.text('Mapni ulash'), findsNothing);
    expect(find.text('Order ochish'), findsNothing);
    await tester.enterText(kg, '600');
    await tester.pumpAndSettle();
    expect(find.text('O‘zgarishlarni saqlash'), findsNothing);
    await _calculateFlexo(tester);
    final submittedKg = tester.widget<TextFormField>(kg).controller!.text;
    await tester.ensureVisible(find.text('O‘zgarishlarni saqlash'));
    await tester.tap(find.text('O‘zgarishlarni saqlash'));
    await tester.pumpAndSettle();
    // Test mode cannot bypass the authoritative server gate.
    expect(
        find.text('Order tahriri uchun server tekshiruvi kerak'), findsWidgets);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Saqlash tasdiqlanmadi'), findsOneWidget);
    expect(find.text('Buyurtma №1234'), findsOneWidget);
    await tester.tap(find.text('Tushunarli'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(kg).controller!.text, submittedKg);
    expect(find.byType(AdminCalculateScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
