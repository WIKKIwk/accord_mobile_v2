part of 'admin_calculate_screen_test.dart';

void _registerQuickOrderHttpTests() {
  testWidgets('product selection looks up the new code and opens from a stored order',
      (tester) async {
    await TestModeController.instance.setEnabled(false);
    const orderId = 'zakaz-9000';
    final restored = _template(
      itemCode: 'NEW-SKU',
      product: 'Yangi paket',
      customer: 'Avvalgi mijoz',
      sourceMapId: orderId,
    ).copyWith(
      customerRef: 'CUST-9000',
      frameProductSizeMm: 410,
      frameCount: 1,
      widthMm: 425,
    );
    final stale = restored.copyWith(itemCode: 'OLD-SKU');
    final source = _map(id: orderId, code: '9000', orderNumber: '9000')
        .copyWith(productCode: 'OLD-SKU');
    final requests = <Uri>[];
    final opened = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester);
      expect(CalculateOrderTemplateStore.instance.templates.single.itemCode, 'OLD-SKU');
      await tester.tap(find.text('Mahsulot tanlang').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yangi paket').last);
      await tester.pumpAndSettle();
      expect(requests.single.queryParameters['item_code'], 'NEW-SKU');
      await tester.tap(find.text('Ishlatish'));
      await tester.pumpAndSettle();
      expect(find.text('Avvalgi mijoz'), findsOneWidget);
      await _enterOrderWeight(tester, '100');
      await _submitCalculation(tester);
      final openLabel = AppLocalizations(const Locale('uz')).adminText('calculate.order_open');
      await tester.scrollUntilVisible(find.text(openLabel), 240,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(openLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('production-map-order-confirm')));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('order-document-number-input')),
        '0009/R-26',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('order-document-number-submit')));
      await tester.pumpAndSettle();
      expect(opened.single['document_order_number'], '0009/R-26');
      expect(opened.single['map']['order_number'], isNull);
      expect(opened.single['template_action'], 'recover');
      expect(opened.single['template']['source_map_id'], orderId);
      expect(opened.single['template']['item_code'], 'NEW-SKU');
      expect(opened.single['template']['frame_product_size_mm'], 410);
      expect(opened.single['map']['id'], startsWith('zakaz-draft-'));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }, () => MockClient((request) async {
      Object body;
      switch (request.url.path) {
        case '/v1/mobile/admin/items':
          body = [{'code': 'NEW-SKU', 'name': 'Yangi paket',
            'item_group': 'Tayyor mahsulot', 'uom': 'kg'}];
        case '/v1/mobile/calculate/orders':
          if (request.url.queryParameters.containsKey('item_code')) {
            requests.add(request.url);
            body = {'reuse': {'template': restored.toJson(), 'from_order': true}};
          } else {
            body = {'templates': [stale.toJson()]};
          }
        case '/v1/mobile/calculate':
          final input = jsonDecode(request.body) as Map<String, dynamic>;
          body = {'ok': true, 'kg': input['kg'], 'width_mm': 425,
            'waste_percent': 5, 'layers': input['layers'],
            'results': [{'rounded_length': 65000}]};
        case '/v1/mobile/admin/production-maps':
          body = {'map': source.toJson(), 'program': {'operations': []}};
        case '/v1/mobile/admin/production-maps/with-order':
          final input = jsonDecode(request.body) as Map<String, dynamic>;
          opened.add(input);
          body = {'ok': true, 'saved': {'map': input['map'],
            'program': {'operations': []}}};
        default:
          throw StateError('Unexpected request: ${request.method} ${request.url}');
      }
      return http.Response(jsonEncode(body), 200);
    }));
  });

  for (final role in [UserRole.admin, UserRole.brigader, UserRole.salesManager]) {
    testWidgets('bobina sale switch is available before calculation for $role',
        (tester) async {
      await TestModeController.instance.setEnabled(true);
      AppSession.instance.profile = SessionProfile(
        role: role,
        displayName: 'Test',
        legalName: 'Test',
        ref: 'TEST-001',
        phone: '',
        avatarUrl: '',
      );
      await _pumpCalculateScreen(tester);
      final bobinaSwitch =
          find.byKey(const ValueKey('calculate-include-bobina-in-net'));
      await tester.scrollUntilVisible(bobinaSwitch, 240,
          scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(bobinaSwitch).value, isFalse);
      await tester.tap(bobinaSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(bobinaSwitch).value, isTrue);
    });
    _registerQuickOrderHttpTest(role);
  }
}

void _registerQuickOrderHttpTest(UserRole role) {
  testWidgets('saved quick order opens without a preliminary template write: $role',
      (tester) async {
    AppSession.instance.profile = SessionProfile(
      role: role,
      displayName: 'Test user',
      legalName: '',
      ref: 'TEST-USER',
      phone: '',
      avatarUrl: '',
    );
    await TestModeController.instance.setEnabled(false);
    const sourceMapId = 'template-quick-order';
    var template = _template(
      itemCode: 'ABCD Family',
      product: 'ABCD Family',
      customer: 'ABCD Family',
      sourceMapId: sourceMapId,
      secondLayerMaterial: 'BOPP metal',
    ).copyWith(
      code: '0012',
      status: 'Rulon',
      frameProductSizeMm: 410,
      frameCount: 1,
      widthMm: 425,
      rollCount: 6,
      firstLayerMaterial: 'PE oq',
      firstLayerMicron: '12',
    );
    final sourceMap = _map(id: sourceMapId, code: '', orderNumber: '')
        .copyWith(widthMm: 425, rollCount: 6, duplicateRezkaLabels: true,
            standardPrintSide: false);
    final requests = <String>[];
    final opened = <Map<String, dynamic>>[];
    var templateSaved = false;
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add('${request.method} $path');
      Map<String, dynamic> payload;
      if (path == '/v1/mobile/calculate/orders') {
        if (request.method == 'POST') {
          templateSaved = true;
          template = CalculateOrderTemplate.fromJson(
            jsonDecode(request.body) as Map<String, dynamic>,
          );
          payload = {'template': template.toJson()};
        } else {
          if (templateSaved) {
            throw http.ClientException('Template list refresh failed');
          }
          payload = {
            'templates': [template.toJson()]
          };
        }
      } else if (path == '/v1/mobile/calculate') {
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        payload = {
          'ok': true,
          'kg': input['kg'],
          'width_mm': 425,
          'waste_percent': 5,
          'layers': input['layers'],
          'results': [
            {'rounded_length': 65000}
          ],
        };
      } else if (path == '/v1/mobile/admin/production-maps') {
        payload = {
          'map': sourceMap.toJson(),
          'program': {'operations': []},
        };
      } else if (path == '/v1/mobile/admin/production-maps/with-order') {
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        opened.add(input);
        final map = (input['map'] as Map).cast<String, dynamic>();
        final number = (12 + opened.length).toString().padLeft(4, '0');
        payload = {
          'ok': true,
          'saved': {
            'map': {
              ...map,
              'id': 'zakaz-$number',
              'code': number,
              'order_number': number
            },
            'program': {'operations': []},
          },
          'template': null,
        };
      } else {
        throw StateError('Unexpected request: ${request.method} $path');
      }
      return http.Response(jsonEncode(payload), 200);
    });
    await http.runWithClient(() async {
      await _pumpCalculateScreen(tester, template: template);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      for (final kg in ['100', '1000']) {
        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'KG'),
          -240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(find.widgetWithText(TextFormField, 'KG'), kg);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('calculate-standard-print-side')),
            findsNothing);
        final duplicateToggle = find.byKey(
          const ValueKey('calculate-duplicate-rezka-labels'),
        );
        await tester.scrollUntilVisible(duplicateToggle, 240,
            scrollable: find.byType(Scrollable).first);
        expect(tester.widget<SwitchListTile>(duplicateToggle).value, isFalse);
        if (kg == '100') {
          await tester.tap(duplicateToggle);
          await tester.pumpAndSettle();
        }
        final bobinaSwitch = find.byKey(const ValueKey('calculate-include-bobina-in-net'));
        await tester.scrollUntilVisible(bobinaSwitch, 240,
            scrollable: find.byType(Scrollable).first);
        expect(tester.widget<SwitchListTile>(bobinaSwitch).value, isFalse);
        if (kg == '100') {
          await tester.tap(bobinaSwitch);
          await tester.pumpAndSettle();
          expect(tester.widget<SwitchListTile>(bobinaSwitch).value, isTrue);
          await tester.tap(bobinaSwitch);
          await tester.pumpAndSettle();
          expect(tester.widget<SwitchListTile>(bobinaSwitch).value, isFalse);
          await tester.tap(bobinaSwitch);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.text('Hisoblash'));
        await tester.tap(find.text('Hisoblash'));
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(bobinaSwitch).value, kg == '100');
        final openLabel = AppLocalizations(const Locale('uz')).adminText('calculate.order_open');
        await tester.scrollUntilVisible(find.text(openLabel), 240,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text(openLabel));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(
          const ValueKey('production-map-order-confirm'),
        ));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('order-document-number-dismiss')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Zakaz ochilmadi'), findsNothing,
            reason: requests.join('\n'));
        expect(opened.length, kg == '100' ? 1 : 2, reason: requests.join('\n'));
        expect(opened.last['template']['kg'], double.parse(kg));
        expect(opened.last['map']['order_kg'], double.parse(kg));
        expect(opened.last['map']['duplicate_rezka_labels'], kg == '100');
        expect(opened.last['map']['include_bobina_in_net'], kg == '100');
        expect(opened.last['map'], isNot(contains('standard_print_side')));
        expect(opened.last['template']['source_map_id'], sourceMapId);
        expect(opened.last['template']['frame_product_size_mm'], 410);
        expect(opened.last['template']['roll_count'], 6);
        expect(opened.last['map']['id'], startsWith('zakaz-draft-'));
        await tester.pump(const Duration(seconds: 6));
      }
      expect(opened.map((input) => input['map']['id']).toSet(), hasLength(2));
      expect(CalculateOrderTemplateStore.instance.templates.single.code, '0012');
      expect(templateSaved,isFalse,reason:'Opening an order must not upsert its source quick template');
    }, () => client);
  });
}
