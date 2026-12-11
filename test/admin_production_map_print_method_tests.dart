part of 'admin_production_map_test_screen_test.dart';

void _registerPrintMethodRoutingTests() {
  for (final form in ['rulon', 'paket']) {
    for (final method in ['flexo', 'metal']) {
      testWidgets(
          'print method $form $method filters picker and Skip candidates',
          (tester) async {
        await TestModeController.instance.setEnabled(true);
        await _usePhoneViewport(tester);
        await tester.pumpWidget(MaterialApp(
          locale: const Locale('uz'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: AdminProductionMapTestScreen(
            orderContext: ProductionMapOrderContext(
              orderName: 'Routing',
              productName: 'Display only',
              itemCode: 'ROUTING',
              rollCount: 7,
              widthMm: 650,
              templateDraft: CalculateOrderTemplate.fromJson({
                'status': form,
                'production_options': {
                  'print_method': method,
                  'cold_glue': false
                },
              }),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Element qo‘shish'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('admin-fab-menu-Laminatsiya')),
            findsOneWidget);
        expect(
            find.byKey(const ValueKey('admin-fab-menu-Rezka')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('admin-fab-menu-Paket apparati')),
          form == 'paket' ? findsOneWidget : findsNothing,
        );
        await tester
            .tap(find.byKey(const ValueKey('admin-fab-menu-Bosma aparat')));
        await tester.pumpAndSettle();
        void expectCandidates() {
          expect(find.text('Flexo pechat'),
              method == 'flexo' ? findsOneWidget : findsNothing);
          for (final count in [7, 8]) {
            expect(find.text('$count ta rangli bosma aparat'),
                method == 'metal' ? findsOneWidget : findsNothing);
          }
          expect(find.text('9 ta rangli bosma aparat'), findsNothing,
              reason: 'existing width compatibility remains in force');
        }

        expectCandidates();
        await tester.tap(find.text('Skip'));
        await tester.pumpAndSettle();
        expectCandidates();
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final afterLamination in [false, true]) {
    testWidgets(
        'map FAB saves Flexo lak at the selected stage ($afterLamination)',
        (tester) async {
      await TestModeController.instance.setEnabled(true);
      await _usePhoneViewport(tester);
      final map = ProductionMapDefinition.fromJson({
        'id': 'template-lak-placement',
        'product_code': 'LAK',
        'title': 'Lak',
        'width_mm': 650,
        'nodes': [
          {'id': 'start', 'kind': 'start', 'title': 'Start', 'x': 420, 'y': 32},
          {
            'id': 'print',
            'kind': 'apparatus',
            'title': 'Bosma',
            'apparatus_id': 'apparatus:default:bosma_7',
            'x': 420,
            'y': 164
          },
          {
            'id': 'laminate',
            'kind': 'apparatus',
            'title': 'Laminatsiya',
            'apparatus_id': 'apparatus:default:asset-007',
            'x': 420,
            'y': 296
          },
          {'id': 'end', 'kind': 'end', 'title': 'End', 'x': 420, 'y': 428},
        ],
        'edges': [
          {'from': 'start', 'to': 'print'},
          {'from': 'print', 'to': 'laminate'},
          {'from': 'laminate', 'to': 'end'},
        ],
      });
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdminProductionMapTestScreen(templateOnly: true, savedMap: map),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Flexo lak'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Element qo‘shish'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('admin-fab-menu-Flexo lak')));
      await tester.pumpAndSettle();
      expect(find.text('Bosmadan keyin'), findsOneWidget);
      expect(find.text('Laminatsiyadan keyin'), findsOneWidget);
      await tester.tap(find
          .text(afterLamination ? 'Laminatsiyadan keyin' : 'Bosmadan keyin'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('production-map-save')));
      await tester.pumpAndSettle();
      final saved = (await MobileApi.instance.adminProductionMap(map.id)).map;
      final lak = saved.nodes.singleWhere((node) => node.flexoLak);
      expect(lak.apparatusId, 'apparatus:default:asset-005');
      final from = afterLamination ? 'laminate' : 'print';
      final to = afterLamination ? 'end' : 'laminate';
      expect(saved.edges.singleWhere((edge) => edge.from == from).to, lak.id);
      expect(saved.edges.singleWhere((edge) => edge.from == lak.id).to, to);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('Flexo lak map edit confirms the latest waiting roll selection',
      (tester) async {
    await TestModeController.instance.setEnabled(true);
    final catalog = await MobileApi.instance.adminApparatus();
    await TestModeController.instance.setEnabled(false);
    await _usePhoneViewport(tester);
    final map = _productionOrderMap(
      id: 'zakaz-lak-edit',
      title: 'Lak',
      productCode: 'LAK',
      apparatusId: _lamination1Id,
      product: 'Rulon',
      orderNumber: '4322',
    );
    final lamination =
        map.nodes.singleWhere((node) => node.apparatusId == _lamination1Id);
    final lak = ProductionMapNode.fromJson({
      'id': 'flexo_lak',
      'kind': 'apparatus',
      'title': 'Flexo lak',
      'apparatus_id': 'apparatus:default:asset-005',
      'flexo_lak': true,
      'x': lamination.x + 350,
      'y': lamination.y + 132,
    });
    final outgoing =
        map.edges.singleWhere((edge) => edge.from == lamination.id);
    final saved = map.copyWith(nodes: [
      ...map.nodes,
      lak
    ], edges: [
      ...map.edges,
      ProductionMapEdge(
          from: lamination.id, to: lak.id, branch: 'flexo_lak_selected_rolls'),
      ProductionMapEdge(from: lak.id, to: outgoing.to),
    ]);
    final tokens = <String?>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home:
            AdminProductionMapTestScreen(savedMap: map, editRevision: 'before'),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Element qo‘shish'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('admin-fab-menu-Flexo lak')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('${lamination.title}dan keyin'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kutayotgan 1 ta rulon'), findsOneWidget);
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rulonlar holati o‘zgardi.'), findsOneWidget);
      expect(find.textContaining('Kutayotgan 2 ta rulon'), findsOneWidget);
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      expect(find.text('Flexo lak'), findsOneWidget);
      dismissAdminTopNotice();
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.url.path == '/v1/mobile/admin/apparatus') {
                return http.Response(
                    jsonEncode(catalog.map((a) => {
                      ...a.toJson(),
                      'source_aasx_sha256': List.filled(64, 'a').join(),
                    }).toList()), 200);
              }
              expect(request.method, 'PUT');
              expect(request.url.path,
                  '/v1/mobile/admin/production-maps/order-edit');
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['map_edit'], {
                'expected_revision': 'before',
                'after_node_id': lamination.id,
              });
              expect(body['enabled'], isTrue);
              tokens.add(body['confirmation_token'] as String?);
              final count = tokens.length;
              return http.Response(
                  jsonEncode(count == 3
                      ? {
                          'map_revision': 'after',
                          'source': {'map': saved.toJson()},
                        }
                      : {
                          'confirmation_token': 'rolls-$count',
                          'partial_count': count,
                          'selected_rolls_only': true,
                        }),
                  200);
            }));
    expect(tokens, [null, 'rolls-1', 'rolls-2']);
  });

  testWidgets('rulon order rejects an inherited package stage on save',
      (tester) async {
    await TestModeController.instance.setEnabled(true);
    await _usePhoneViewport(tester);
    final packageApparatus =
        (await MobileApi.instance.adminApparatus()).firstWhere(
      (apparatus) => apparatus.operation == 'package',
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: AdminProductionMapTestScreen(
        templateOnly: true,
        orderContext: ProductionMapOrderContext(
          orderName: 'Rulon',
          productName: 'Rulon',
          itemCode: 'ROLL',
          templateDraft: CalculateOrderTemplate.fromJson({'status': ' RULON '}),
        ),
        savedMap: ProductionMapDefinition(
          id: 'template-inherited-package',
          productCode: 'ROLL',
          title: 'Rulon',
          nodes: [
            const ProductionMapNode(id: 'start', kind: 'start', title: 'Start'),
            ProductionMapNode(
              id: 'package',
              kind: 'apparatus',
              title: packageApparatus.name,
              apparatusId: packageApparatus.id,
            ),
            const ProductionMapNode(id: 'end', kind: 'end', title: 'End'),
          ],
          edges: const [
            ProductionMapEdge(from: 'start', to: 'package'),
            ProductionMapEdge(from: 'package', to: 'end'),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('production-map-save')));
    await tester.pump();
    expect(
      find.text('Rulon buyurtmasiga paket apparatini qo‘shib bo‘lmaydi'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  test('print method uses canonical technology and legacy status fallback', () {
    ProductionMapOrderContext context(String status, [String? method]) =>
        ProductionMapOrderContext(
          orderName: 'Flexo name is not routing',
          productName: 'Rulon display',
          itemCode: 'ROUTING',
          rollCount: 7,
          widthMm: 650,
          templateDraft: CalculateOrderTemplate.fromJson({
            'status': status,
            if (method != null)
              'production_options': {
                'print_method': method,
                'cold_glue': false
              },
          }),
        );
    const flexo = AdminApparatus(
        id: 'apparatus:test:opaque-a',
        name: 'Temir',
        operation: 'print',
        technology: 'flexographic',
        colorStations: 8);
    const metal = AdminApparatus(
        id: 'apparatus:test:opaque-b',
        name: 'Flexo',
        operation: 'print',
        technology: 'rotogravure',
        colorStations: 7);
    const wrongColors = AdminApparatus(
        id: 'apparatus:test:opaque-c',
        name: 'Bosma',
        operation: 'print',
        technology: 'rotogravure',
        colorStations: 6);
    for (final order in [context('Flexo'), context('paket', 'flexo')]) {
      expect(productionMapApparatusMatchesOrder(flexo, order), isTrue);
      expect(productionMapApparatusMatchesOrder(metal, order), isFalse);
    }
    for (final order in [
      context('Rulon'),
      context('paket'),
      context('Flexo', 'metal')
    ]) {
      expect(productionMapApparatusMatchesOrder(flexo, order), isFalse);
      expect(productionMapApparatusMatchesOrder(metal, order), isTrue);
      expect(productionMapApparatusMatchesOrder(wrongColors, order), isFalse);
    }
  });
}
