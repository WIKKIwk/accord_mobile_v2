import 'dart:convert';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/widgets/preparation_correction.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.tayyorlovIshchisi,
      displayName: 'Worker',
      legalName: '',
      ref: 'w',
      phone: '',
      avatarUrl: '',
    );
    await TestModeController.instance.setEnabled(false);
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  for (final (machine, cancel, deny) in [
    ('preparation', true, false),
    ('large', false, false),
    ('small', false, true),
    ('metalayzer', true, false),
  ]) {
    testWidgets('worker correction $machine binds confirmation to the preview',
        (tester) async {
      var writes = 0, refreshes = 0;
      final selector = {
        'action': cancel ? 'cancel_start' : 'reopen',
        'apparatus': machine,
        'order_id': '42',
        'batch_id': '7',
      };
      final target = {
        ...selector,
        'session_id': 'session',
        'stage_node_id': selector['action'],
        'token': 'e' * 64,
      }..remove('action');
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          locale: const Locale('uz'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
              body: Builder(
                  builder: (context) => TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            builder: (_) => PreparationCorrection(
                                  apparatus: machine,
                                  workId: '42',
                                  occurrence: '7',
                                  identity: 'Roll 42',
                                  cancelStart: cancel,
                                  onChanged: () async {
                                    refreshes++;
                                  },
                                )),
                        child: const Text('Open'),
                      ))),
        ));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(
            cancel ? 'worker-cancel-start' : 'worker-reopen-preview')));
        await tester.pumpAndSettle();
        if (!cancel) {
          final button =
              find.byKey(const ValueKey('worker-reactivate-completed-work'));
          expect(button, findsOneWidget);
          if (deny) {
            expect(tester.widget<FilledButton>(button).onPressed, isNull);
            expect(writes, 0);
            expect(refreshes, 0);
            return;
          }
          await tester.tap(button);
          await tester.pumpAndSettle();
        }
        expect(writes, 0);
        await tester.tap(find.byKey(ValueKey(cancel
            ? 'worker-cancel-start-confirm'
            : 'worker-reactivate-confirm')));
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(refreshes, 1);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpWidget(const SizedBox());
      },
          () => MockClient((request) async {
                expect(request.method, 'POST');
                expect(request.url.path,
                    '/v1/mobile/preparation/cutting/correction');
                final data = jsonDecode(request.body) as Map;
                if (data.containsKey('target')) {
                  writes++;
                  expect(data, {...selector, 'target': target});
                  return http.Response('{"applied":true}', 200);
                }
                expect(data, selector);
                return http.Response(
                    jsonEncode(deny
                        ? {
                            'available': false,
                            'denial_reason': 'source_not_free'
                          }
                        : {'available': true, 'target': target}),
                    200);
              }));
    });
  }
}
