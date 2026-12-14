import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/chat/models/chat_models.dart';
import 'package:accord_mobile_v2/src/features/chat/presentation/chat_participant_profile_screen.dart';
import 'package:accord_mobile_v2/src/features/chat/presentation/widgets/chat_role_dock.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/profile_avatar.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('chat participant profile uses the full profile surface', (
    tester,
  ) async {
    const participant = ChatPrincipal(
      principalId: 'principal-admin',
      role: UserRole.admin,
      ref: 'admin',
      displayName: 'Admin',
      avatarUrl: '',
    );

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChatParticipantProfileScreen(participant: participant),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Admin'), findsWidgets);
    expect(find.text('Admin profili'), findsOneWidget);
    expect(find.text('Telefon kiritilmagan'), findsOneWidget);
    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(find.byType(ChatRoleDock), findsOneWidget);
    expect(
      find.byKey(const ValueKey('admin-customer-detail-admin-toggle')),
      findsNothing,
    );

    await tester.tap(find.byType(ProfileAvatar));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('ordinary user sees only material participant summary card', (
    tester,
  ) async {
    const participant = ChatPrincipal(
      principalId: 'principal-material',
      role: UserRole.materialTaminotchi,
      ref: 'MAT-READ',
      displayName: 'Materialchi',
      avatarUrl: '',
    );

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChatParticipantProfileScreen(participant: participant),
      ),
    );
    await tester.pump();

    expect(find.text('Materialchi'), findsWidgets);
    expect(find.text("Material ta'minotchisi profili"), findsOneWidget);
    expect(
      find.byKey(const ValueKey('admin-customer-detail-admin-toggle')),
      findsNothing,
    );
    expect(find.text('Admin boshqaruv'), findsNothing);
  });
}
