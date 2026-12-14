import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/features/directory/presentation/create/party_create_screen.dart';
import 'package:accord_mobile_v2/src/features/directory/presentation/widgets/party_create_scaffold.dart';
import 'package:accord_mobile_v2/src/features/directory/state/user_directory_cache.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/management_dock.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/admin_route_session.dart';
import 'support/localized_test_app.dart';

void main() {
  setUp(() {
    signInToAdminRoutes();
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      ref: 'test',
      displayName: '',
      legalName: '',
      phone: '',
      avatarUrl: '',
      capabilities: [
        'admin.access',
        'party.supplier.manage',
        'party.customer.manage'
      ],
    );
  });
  for (final entry in [
    (
      route: AppRoutes.adminCustomerCreate,
      endpoint: 'customers',
      tab: ManagementDockTab.settings
    ),
    (
      route: AppRoutes.adminSupplierCreate,
      endpoint: 'suppliers',
      tab: ManagementDockTab.user
    ),
  ]) {
    testWidgets(
        'the ${entry.endpoint} form saves to its own endpoint and invalidates once',
        (tester) async {
      var invalidations = 0;
      void onChange() {
        invalidations++;
      }

      final cache = UserDirectoryCache.instance;
      cache.addListener(onChange);
      addTearDown(() => cache.removeListener(onChange));
      final requests = <http.Request>[];
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const LocalizedTestApp(home: Scaffold(body: Text('root'))),
        );
        final nav = Navigator.of(tester.element(find.text('root')));
        final result = nav.push(AppRouter.onGenerateRoute(
          RouteSettings(name: entry.route),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(PartyCreateScreen), findsOneWidget);
        final form = tester
            .widget<PartyCreateScaffold>(find.byType(PartyCreateScaffold));
        expect(form.activeTab, entry.tab);
        final inputs = find.descendant(
            of: find.byType(PartyCreateScaffold),
            matching: find.byType(TextField));
        await tester.enterText(inputs.at(0), '  Name ');
        await tester.enterText(inputs.at(1), ' 123 ');
        await tester.tap(find
            .descendant(
                of: find.byType(PartyCreateScaffold),
                matching: find.byType(FilledButton))
            .first);
        await tester.pumpAndSettle();
        expect(find.text('root'), findsOneWidget);
        expect(await result, isTrue);
      },
          () => MockClient((request) async {
                requests.add(request);
                return http.Response(
                    '{"ref":"P1","name":"Name","phone":"123"}', 200);
              }));
      expect(invalidations, 1);
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/v1/mobile/admin/${entry.endpoint}');
      expect(jsonDecode(request.body), {'name': 'Name', 'phone': '123'});
    });
  }
}
