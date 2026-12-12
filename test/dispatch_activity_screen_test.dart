import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/dispatch_activity_screen.dart';
import 'package:accord_mobile_v2/src/features/management/state/management_overview_store.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/admin_route_session.dart';
import 'support/localized_test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    signInToAdminRoutes();
    ManagementOverviewStore.instance.clear();
    addTearDown(ManagementOverviewStore.instance.clear);
  });
  for (final role in [UserRole.admin, UserRole.brigader]) {
    testWidgets('dispatch activity uses the shared overview for ${role.name}',
        (tester) async {
      AppSession.instance.profile = SessionProfile(
        role: role,
        displayName: '',
        legalName: '',
        ref: 'test',
        phone: '',
        avatarUrl: '',
        capabilities: role == UserRole.admin
            ? const ['admin.access', 'admin.activity.read']
            : const ['brigader.access'],
      );
      final requests = <String>[];
      await http.runWithClient(() async {
        await tester.pumpWidget(const LocalizedTestApp(home: Text('Root')));
        final nav = Navigator.of(tester.element(find.text('Root')));
        nav.push(AppRouter.onGenerateRoute(
            const RouteSettings(name: AppRoutes.adminActivity)));
        await tester.pumpAndSettle();
        expect(find.byType(DispatchActivityScreen), findsOneWidget);
        expect(find.text('Demo supplier'), findsOneWidget);
        expect(
            ManagementOverviewStore.instance.activityItems.single.sentQty, 7);
        nav.pop();
        await tester.pumpAndSettle();
      },
          () => MockClient((request) async {
                requests.add('${request.method} ${request.url.path}');
                return http.Response(
                    jsonEncode([
                      {
                        'id': 'A1',
                        'supplier_name': 'Demo supplier',
                        'sent_qty': 7,
                        'uom': 'kg',
                        'status': 'pending'
                      }
                    ]),
                    200);
              }));
      expect(requests, ['GET /v1/mobile/admin/activity']);
      ManagementOverviewStore.instance.clear();
      expect(ManagementOverviewStore.instance.activityItems, isEmpty);
    });
  }
}
