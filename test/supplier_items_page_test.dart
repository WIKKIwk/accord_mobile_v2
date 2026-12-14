import 'dart:convert';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_supplier_items_add_screen.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_supplier_items_view_screen.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/widgets/supplier_items_table.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'test';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'admin',
      phone: '',
      avatarUrl: '',
    );
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  for (final add in [true, false]) {
    testWidgets('supplier table cancels and confirms a single change, add=$add',
        (tester) async {
      const assigned = {'name': 'Assigned item', 'code': 'A'};
      const available = {'name': 'Available item', 'code': 'B'};
      const detail = {
        'ref': 'supplier-1',
        'assigned_items': [assigned]
      };
      final writes = <http.Request>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method != 'GET') {
          writes.add(request);
          return http.Response(jsonEncode(detail), 200);
        }
        if (path.endsWith('/suppliers/detail')) {
          return http.Response(jsonEncode(detail), 200);
        }
        if (path.endsWith('/suppliers/items/assigned')) {
          return http.Response(jsonEncode([assigned]), 200);
        }
        if (path.endsWith('/admin/items')) {
          return http.Response(jsonEncode([assigned, available]), 200);
        }
        return http.Response('{}', 404);
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(LocalizedTestApp(
          home: add
              ? const AdminSupplierItemsAddScreen(supplierRef: 'supplier-1')
              : const AdminSupplierItemsViewScreen(supplierRef: 'supplier-1'),
        ));
        await tester.pumpAndSettle();
        final table = find.byType(SupplierItemsTable);
        final l10n = tester.element(table).l10n;
        final name = add ? 'Available item' : 'Assigned item';
        final item = find.text(name);
        expect(
          find.descendant(
            of: table,
            matching:
                find.byIcon(add ? Icons.add_rounded : Icons.remove_rounded),
          ),
          findsOneWidget,
        );
        expect(item, findsOneWidget);
        expect(
            find.text(add ? 'Assigned item' : 'Available item'), findsNothing);
        final action =
            find.descendant(of: table, matching: find.byType(IconButton));
        for (final confirm in [false, true]) {
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(
            find.text(l10n.adminText(
              add
                  ? 'supplier_items.add_message'
                  : 'supplier_items.remove_message',
              values: {'item': name},
            )),
            findsOneWidget,
          );
          await tester.tap(find.text(
              l10n.adminText(confirm ? 'bulk_move.yes' : 'bulk_move.no')));
          await tester.pumpAndSettle();
          expect(writes.length, confirm ? 1 : 0);
          expect(item, confirm ? findsNothing : findsOneWidget);
        }
        expect(
          find.text(l10n.adminText(
            add
                ? 'supplier_items.empty_available'
                : 'supplier_items.empty_assigned',
          )),
          findsOneWidget,
        );
        final write = writes.single;
        expect(write.method, add ? 'POST' : 'DELETE');
        expect(write.url.queryParameters['ref'], 'supplier-1');
        expect(write.url.path,
            endsWith(add ? '/suppliers/items/add' : '/suppliers/items/remove'));
        if (add) {
          expect(jsonDecode(write.body)['item_code'], 'B');
        } else {
          expect(write.url.queryParameters['item_code'], 'A');
        }
      }, () => client);
    });
  }
}
