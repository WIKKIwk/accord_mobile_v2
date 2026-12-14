import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  const chatRoutes = [
    AppRoutes.chat,
    AppRoutes.chatDirectory,
    AppRoutes.chatDetail,
    AppRoutes.chatParticipantProfile,
  ];
  for (final role in UserRole.values) {
    final canChat = role != UserRole.tayyorlovIshchisi;
    final access = canChat ? 'can open' : 'cannot open';
    test('${role.name} $access chat routes', () {
      AppSession.instance.token = 'token';
      AppSession.instance.profile = SessionProfile(
        role: role,
        displayName: role.name,
        legalName: role.name,
        ref: '${role.name}_1',
        phone: '',
        avatarUrl: '',
      );

      for (final route in chatRoutes) {
        expect(AppRouter.canOpenRoute(route), canChat, reason: route);
      }
      if (role == UserRole.tayyorlovIshchisi) {
        expect(AppRouter.canOpenRoute(AppRoutes.preparationWorkerQueue), isTrue);
        expect(AppRouter.canOpenRoute(AppRoutes.preparationWorkerDaily), isTrue);
      }
    });
  }
}
