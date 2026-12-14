import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/aparatchi/presentation/aparatchi_work_instructions_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() async {
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets('shows instructions only for the worker assigned apparatus', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(true);
    AppSession.instance.token = 'worker-token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Aparatchi',
      legalName: '',
      ref: 'aparatchi-1',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: [
        'apparatus:default:bosma_7',
        'apparatus:default:asset-007',
        'apparatus:default:asset-010',
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AparatchiWorkInstructionsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kuzatishdan zakazni ochish'), findsOneWidget);
    expect(find.textContaining('drawerdagi Kuzatish'), findsOneWidget);
    expect(find.textContaining('Zakaz yo‘q'), findsOneWidget);
    expect(find.text('Ekrandagi holatlar va tugmalar'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('7 ta rangli bosma aparat'), 300);
    expect(find.text('7 ta rangli bosma aparat'), findsOneWidget);
    expect(
      find.textContaining('Qoliplar qatorini oching'),
      findsOneWidget,
    );
    expect(find.textContaining('Pauza miqdori oynasi'), findsOneWidget);
    expect(find.textContaining('Rasxot va Astatka'), findsOneWidget);
    expect(
      find.textContaining(
        'Pauzada Jami chiqindi va kraska astatkasi kiritilmaydi',
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(find.text('Laminatsiya 1'), 300);
    expect(find.text('Laminatsiya 1'), findsOneWidget);
    expect(find.textContaining('Plyonkadan ortgan rulon'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining(
        'Pauzada Plyonkadan ortgan rulon ham, Jami chiqindi (atxot) ham kiritilmaydi',
      ),
      300,
    );
    expect(
      find.textContaining(
        'Pauzada Plyonkadan ortgan rulon ham, Jami chiqindi (atxot) ham kiritilmaydi',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('order bo‘yicha jami atxot miqdorini'),
      300,
    );
    expect(find.textContaining('order bo‘yicha jami atxot miqdorini'),
        findsOneWidget);

    await tester.scrollUntilVisible(find.text('Rezka'), 300);
    expect(find.text('Rezka'), findsOneWidget);
    expect(
      find.textContaining('Tayyor mahsulot chetidan chiqqan chiqindi'),
      findsWidgets,
    );
    expect(find.text('Godex aparat - DEMO'), findsNothing);
  });
}
