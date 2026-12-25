import 'package:accord_mobile_v2/src/core/widgets/navigation/native_back_button.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/shared_header_title.dart';
import 'package:accord_mobile_v2/src/core/widgets/forms/app_search_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('fallback back button stays compact inside the 60px toolbar',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: const AppShell(
        title: 'Qadoq',
        subtitle: '',
        nativeTopBar: true,
        drawer: SizedBox.shrink(),
        backFallbackRoute: '/director',
        child: SizedBox.expand(),
      ),
      routes: {'/director': (_) => const Text('Director')},
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NativeBackButtonSlot), findsOneWidget);
    final icon = find.byIcon(Icons.arrow_back_rounded);
    final button = find.ancestor(of: icon, matching: find.byType(IconButton));
    final rect = tester.getRect(button);
    expect(rect.width, lessThanOrEqualTo(48));
    expect(rect.height, equals(rect.width));
    expect(rect.left, greaterThan(0));
    expect(rect.right, lessThan(tester.getTopLeft(find.text('Qadoq')).dx));
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.text('Director'), findsOneWidget);
  });

  testWidgets('AppShell keeps content flush with the keyboard', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        child: MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: const AppShell(
            title: 'Keyboard',
            subtitle: '',
            bottom: SizedBox(height: 60),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final contentRect = tester.getRect(find.byType(ClipRRect));
    expect(contentRect.bottom, closeTo(500, 1));
  });

  testWidgets('AppShell native top bar mode uses AppBar only', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const AppShell(
          title: 'Werka',
          subtitle: '',
          nativeTopBar: true,
          child: SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(SharedHeaderTitle), findsNothing);
    expect(find.text('Werka'), findsOneWidget);
  });

  testWidgets('AppShell can hide profile action while search is focused', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: AppShell(
          title: '',
          subtitle: '',
          nativeTopBar: true,
          profileActionListenable: focusNode,
          showProfileActionResolver: () => !focusNode.hasFocus,
          titleWidget: EditableText(
            controller: controller,
            focusNode: focusNode,
            style: const TextStyle(color: Colors.black),
            cursorColor: Colors.black,
            backgroundCursorColor: Colors.white,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.byType(AppShellProfileAction), findsOneWidget);
    expect(
      tester
          .getSize(
            find.byKey(const ValueKey('app-shell-profile-action-slot')),
          )
          .width,
      58,
    );

    await tester.showKeyboard(find.byType(EditableText));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 90));
    final midAnimationWidth = tester
        .getSize(
          find.byKey(const ValueKey('app-shell-profile-action-slot')),
        )
        .width;
    expect(midAnimationWidth, greaterThan(0));
    expect(midAnimationWidth, lessThan(58));

    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(
            find.byKey(const ValueKey('app-shell-profile-action-slot')),
          )
          .width,
      0,
    );
  });

  testWidgets('AppShell opens drawer from left edge drag', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const AppShell(
          title: 'Werka',
          subtitle: '',
          drawer: SizedBox(
            width: 280,
            child: ColoredBox(
              color: Colors.white,
              child: Text('Drawer content'),
            ),
          ),
          child: SizedBox.expand(),
        ),
      ),
    );

    expect(find.text('Drawer content', skipOffstage: false), findsOneWidget);

    await tester.dragFrom(const Offset(4, 320), const Offset(80, 0));
    await tester.pumpAndSettle();

    expect(find.text('Drawer content'), findsOneWidget);
  });

  testWidgets('search goes back before using the workspace fallback', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    Widget searchPage() => Scaffold(
          body: AppSearchField(
            controller: controller,
            focusNode: focusNode,
            hintText: 'Search',
            onChanged: (_) {},
            onClear: controller.clear,
            fallbackRoute: '/workspace',
          ),
        );

    await tester.pumpWidget(MaterialApp(
      home: searchPage(),
      routes: {
        '/workspace': (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.pushNamed(context, '/search'),
                child: const Text('Open search'),
              ),
            ),
        '/search': (_) => searchPage(),
      },
    ));
    expect(find.byType(NativeBackButtonSlot), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    final workspace = find.text('Open search');
    expect(workspace, findsOneWidget);
    final previous = tester.element(workspace);
    await tester.tap(workspace);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(tester.element(workspace), same(previous));
  });

  testWidgets('search field menu leading opens the worker drawer', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: AppShell(
          title: '',
          subtitle: '',
          nativeTopBar: true,
          automaticallyImplyNativeLeading: false,
          titleWidget: AppSearchField(
            controller: controller,
            focusNode: focusNode,
            hintText: 'Buyurtmani izlash',
            onChanged: (_) {},
            onClear: controller.clear,
            onBackWithContext: (context) =>
                AppShellDrawerScope.maybeOf(context)?.openDrawer(),
            leadingIcon: Icons.menu_rounded,
          ),
          drawer: const SizedBox(
            width: 280,
            child: ColoredBox(
              color: Colors.white,
              child: Text('Worker drawer'),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Worker drawer'), findsOneWidget);
  });
}
