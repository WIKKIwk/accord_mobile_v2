import 'package:accord_mobile_v2/src/core/widgets/shell/app_loading_indicator.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_retry_state.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/status_list_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('status list retries and retains visible items during refresh',
      (tester) async {
    final state = ValueNotifier<StatusListState<String>>(
      (items: <String>[], loading: true, error: null),
    );
    addTearDown(state.dispose);
    var reloads = 0;
    String? selected;
    await tester.pumpWidget(LocalizedTestApp(
      home: StatusListPage<String>(
        title: 'Status',
        emptyText: 'No entries',
        listenable: state,
        read: () => state.value,
        onRefresh: () async {
          reloads++;
        },
        itemBuilder: (context, item, index, count) => TextButton(
          onPressed: () => selected = item,
          child: Text('$item ($index/$count)'),
        ),
      ),
    ));
    expect(find.byType(AppLoadingIndicator), findsOneWidget);
    state.value = (items: <String>[], loading: false, error: 'offline');
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(AppRetryState), matching: find.byType(TextButton)));
    expect(reloads, 1);
    state.value = (items: <String>[], loading: false, error: null);
    await tester.pump();
    expect(find.text('No entries'), findsOneWidget);
    for (final loading in [true, false]) {
      state.value = (items: ['A', 'B'], loading: loading, error: 'offline');
      await tester.pump();
      expect(find.byType(AppRetryState), findsNothing);
      expect(find.byType(AppRefreshIndicator), findsOneWidget);
      expect(find.text('A (0/2)'), findsOneWidget);
      expect(find.text('B (1/2)'), findsOneWidget);
    }
    await tester.tap(find.text('B (1/2)'));
    expect(selected, 'B');
  });
}
