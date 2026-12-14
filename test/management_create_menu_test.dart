import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/widgets/navigation/fab_action_menu.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/management_create_menu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

import 'support/admin_route_session.dart';

Widget _wrap(Widget child, {List<NavigatorObserver> observers = const []}) {
  return MaterialApp(
    locale: const Locale('uz'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    navigatorObservers: observers,
    onGenerateRoute: (settings) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Scaffold(body: Text(settings.name ?? 'root')),
      );
    },
    home: Scaffold(body: child),
  );
}

void main() {
  setUp(signInToAdminRoutes);
  testWidgets('disabled custom FAB actions do not run or close the menu',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(Builder(builder: (context) {
      return TextButton(
        onPressed: () => showDockActionMenu(context, actions: [
          FabMenuAction(
            title: 'Disabled action',
            icon: Icons.add_rounded,
            enabled: false,
            onTap: () => taps++,
          ),
        ]),
        child: const Text('Open menu'),
      );
    })));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disabled action'));
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(dockActionMenuOpen.value, isTrue);
    await tester.tap(find.byKey(const ValueKey('admin-hub-toggle-button')));
    await tester.pumpAndSettle();
  });

  testWidgets('admin create hub uses clean Uzbek labels', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              showManagementCreateMenu(context);
            });
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Mahsulot qo‘shish'), findsOneWidget);
    expect(find.text('QR skanerlash'), findsOneWidget);
    expect(find.text('Buyurtma ochish'), findsOneWidget);
    expect(find.text('Buyurtma yaratish'), findsNothing);
    expect(find.text('Item qo‘shish'), findsNothing);
    expect(find.text('QR scan'), findsNothing);
    expect(find.text('Zakaz yaratish'), findsNothing);
  });

  testWidgets('admin create hub groups user creation into one action', (
    tester,
  ) async {
    final observer = _RouteObserver();

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              showManagementCreateMenu(context);
            });
            return const SizedBox.shrink();
          },
        ),
        observers: [observer],
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Foydalanuvchi qo‘shish'), findsOneWidget);
    expect(find.byKey(const ValueKey('admin-hub-user-create')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('admin-hub-supplier-create')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('admin-hub-customer-create')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('admin-hub-werka-create')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('admin-hub-user-create')));
    await tester.pumpAndSettle();

    expect(observer.pushedRouteNames, contains(AppRoutes.adminUserCreate));
  });
}

class _RouteObserver extends NavigatorObserver {
  final List<String?> pushedRouteNames = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRouteNames.add(route.settings.name);
    super.didPush(route, previousRoute);
  }
}
