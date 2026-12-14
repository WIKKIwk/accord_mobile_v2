import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/widgets/navigation/fab_action_menu.dart';
import 'package:accord_mobile_v2/src/features/werka/presentation/widgets/werka_create_hub_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

Future<void> openHub(WidgetTester tester) async {
  await tester.runAsync(() async {
    await GlobalMaterialLocalizations.delegate.load(const Locale('uz'));
    await GlobalCupertinoLocalizations.delegate.load(const Locale('uz'));
  });
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('uz'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Scaffold(body: Text(settings.name!))),
    home: Scaffold(
        body: Builder(
            builder: (context) => TextButton(
                  onPressed: () => showWerkaCreateHubSheet(context),
                  child: const Text('Open'),
                ))),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Werka reuses shared FAB, open state and role-specific actions',
      (tester) async {
    expect(identical(werkaCreateHubMenuOpen, dockActionMenuOpen), isTrue);
    await openHub(tester);
    expect(werkaCreateHubMenuOpen.value, isTrue);
    expect(
        find.byKey(const ValueKey('admin-hub-toggle-button')), findsOneWidget);
    for (final label in ['QR skaner', 'Aytilmagan mahsulot']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Mahsulot qo‘shish'), findsNothing);
    expect(find.text('Stock QR'), findsNothing);
    expect(find.text('Paddon kirimi'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('admin-hub-toggle-button')));
    await tester.pumpAndSettle();
    expect(werkaCreateHubMenuOpen.value, isFalse);
  });

  testWidgets('Werka shared FAB opens one universal scanner', (tester) async {
    await openHub(tester);
    await tester.tap(find.text('QR skaner'));
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.werkaStockEntryQrScan), findsOneWidget);
    expect(werkaCreateHubMenuOpen.value, isFalse);
  });
}
