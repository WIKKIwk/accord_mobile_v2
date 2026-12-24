import 'package:accord_mobile_v2/src/app/access/route_access.dart';
import 'package:accord_mobile_v2/src/app/app_routes.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SessionProfile profile(UserRole role, List<String> grants) => SessionProfile(
        role: role,
        ref: 'p',
        displayName: '',
        legalName: '',
        phone: '',
        avatarUrl: '',
        capabilities: grants,
      );

  test(
      'signed-out callers can enter public routes but cannot reuse a stale profile',
      () {
    final admin = profile(UserRole.admin, ['admin.access']);
    expect(
        RouteAccess.allows(AppRoutes.login, profile: null, isLoggedIn: false),
        isTrue);
    expect(
        RouteAccess.allows(AppRoutes.adminCalculate,
            profile: admin, isLoggedIn: false),
        isFalse);
    expect(RouteAccess.allows('/unknown', profile: admin, isLoggedIn: true),
        isFalse);
  });

  test('reports require the matching admin, brigader or director grant',
      () {
    bool allowed(UserRole role, List<String> grants, {bool signedIn = true}) =>
        RouteAccess.allows(AppRoutes.adminReport,
            profile: profile(role, grants), isLoggedIn: signedIn);

    expect(allowed(UserRole.director, ['director.access']), isTrue);
    expect(allowed(UserRole.admin, ['admin.access']), isTrue);
    expect(allowed(UserRole.brigader, ['brigader.access']), isTrue);
    expect(allowed(UserRole.brigader, ['admin.access']), isFalse);
    expect(allowed(UserRole.admin, []), isFalse);
    expect(allowed(UserRole.admin, ['admin.access'], signedIn: false), isFalse);
    for (final role in UserRole.values) {
      if (role == UserRole.admin || role == UserRole.brigader) continue;
      expect(allowed(role, ['admin.access', 'brigader.access']), isFalse,
          reason: role.name);
    }
  });

  test('sales workspace grants cannot bypass the allowed route list', () {
    final sales = profile(UserRole.salesManager,
        ['sales.access', 'production.order.create', 'role.capability.read']);
    expect(
        RouteAccess.allows(AppRoutes.salesHome,
            profile: sales, isLoggedIn: true),
        isTrue);
    expect(
        RouteAccess.allows(AppRoutes.adminCalculate,
            profile: sales, isLoggedIn: true),
        isTrue);
    expect(
        RouteAccess.allows(AppRoutes.adminRoles,
            profile: sales, isLoggedIn: true),
        isFalse);
    expect(
        RouteAccess.allows(AppRoutes.adminItemCreate,
            profile: sales, isLoggedIn: true),
        isFalse);
  });

  test('brigader and cutting workspaces retain their independent role checks',
      () {
    final brigader = profile(UserRole.brigader, ['brigader.access']);
    final cutting = profile(UserRole.rezkaMaster, ['rezka.master.access']);
    for (final actor in [brigader, cutting]) {
      expect(
          RouteAccess.allows('${AppRoutes.apparatusPaddons}?id=7',
              profile: actor, isLoggedIn: true),
          isTrue);
      expect(
          RouteAccess.allows(AppRoutes.adminRoles,
              profile: actor, isLoggedIn: true),
          isFalse);
    }
    expect(
        RouteAccess.allows(AppRoutes.adminCalculate,
            profile: brigader, isLoggedIn: true),
        isTrue);
    expect(
        RouteAccess.allows(AppRoutes.adminCalculate,
            profile: cutting, isLoggedIn: true),
        isFalse);
  });
}
