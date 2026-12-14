import 'dart:async';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_loading_indicator.dart';
import 'package:accord_mobile_v2/src/core/widgets/pickers/m3_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(M3AsyncPickerSheet.clearMemoryCache);

  testWidgets('canceling photo search keeps the typed filter', (tester) async {
    await tester.pumpWidget(
      _wrap(M3PickerSheet<String>(
        title: 'Tanlang',
        hintText: 'Qidiring',
        items: const ['Alo', 'Test'],
        itemTitle: (value) => value,
        itemSubtitle: (_) => '',
        matchesQuery: (value, query) => value.contains(query),
        onSelected: (_) {},
        showScanIcon: true,
      )),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Al');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.qr_code_scanner_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_rounded), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    expect(find.text('Alo'), findsOneWidget);
    expect(find.text('Test'), findsNothing);
  });

  testWidgets('async picker reuses cached first page for same cache key', (
    tester,
  ) async {
    var loadCalls = 0;

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          cacheKey: 'werka:item-options',
          pageSize: 80,
          loadPage: (query, offset, limit) async {
            loadCalls++;
            return const [_PickerItem('Alo', 'WP-1')];
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loadCalls, 1);
    expect(find.text('Alo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          cacheKey: 'werka:item-options',
          pageSize: 80,
          loadPage: (query, offset, limit) async {
            loadCalls++;
            return const [_PickerItem('Server', 'WP-2')];
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pump();

    expect(loadCalls, 1);
    expect(find.byType(AppLoadingIndicator), findsNothing);
    expect(find.text('Alo'), findsOneWidget);
    expect(find.text('Server'), findsNothing);
  });

  testWidgets('stale async request cannot flash empty state during search', (
    tester,
  ) async {
    final firstPage = Completer<List<_PickerItem>>();
    final searchPage = Completer<List<_PickerItem>>();
    final queries = <String>[];

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          pageSize: 80,
          loadPage: (query, offset, limit) {
            queries.add(query);
            return query.isEmpty ? firstPage.future : searchPage.future;
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'olma');
    await tester.pump(const Duration(milliseconds: 240));
    expect(queries, ['', 'olma']);
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    firstPage.complete(const <_PickerItem>[]);
    await tester.pump();

    expect(find.byType(AppLoadingIndicator), findsOneWidget);
    expect(find.text('Hozircha yozuv yo‘q'), findsNothing);

    searchPage.complete(const [_PickerItem('Olma', 'WP-3')]);
    await tester.pumpAndSettle();

    expect(find.text('Olma'), findsOneWidget);
    expect(find.text('Hozircha yozuv yo‘q'), findsNothing);
  });

  testWidgets('async picker caches first page even when sheet is dismissed', (
    tester,
  ) async {
    final firstPage = Completer<List<_PickerItem>>();
    var loadCalls = 0;

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          cacheKey: 'werka:dismissed-item-options',
          pageSize: 80,
          loadPage: (query, offset, limit) {
            loadCalls++;
            return firstPage.future;
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pump();

    expect(loadCalls, 1);
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    firstPage.complete(const [_PickerItem('Cached after close', 'WP-4')]);
    await tester.pump();

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          cacheKey: 'werka:dismissed-item-options',
          pageSize: 80,
          loadPage: (query, offset, limit) async {
            loadCalls++;
            return const [_PickerItem('Server again', 'WP-5')];
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pump();

    expect(loadCalls, 1);
    expect(find.byType(AppLoadingIndicator), findsNothing);
    expect(find.text('Cached after close'), findsOneWidget);
    expect(find.text('Server again'), findsNothing);
  });

  testWidgets('async picker can create a searched item from empty state', (
    tester,
  ) async {
    _PickerItem? selected;

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          pageSize: 80,
          loadPage: (query, offset, limit) async => const <_PickerItem>[],
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (item) => selected = item,
          emptyActionLabel: (query) => '$query ni qo‘shish',
          onEmptyAction: (query) async => _PickerItem(query, query),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(SearchBar), 'Yangi mahsulot');
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pumpAndSettle();

    expect(find.text('Yangi mahsulot ni qo‘shish'), findsOneWidget);

    await tester.tap(find.text('Yangi mahsulot ni qo‘shish'));
    await tester.pumpAndSettle();

    expect(selected?.title, 'Yangi mahsulot');
    expect(selected?.subtitle, 'Yangi mahsulot');
  });

  testWidgets('async picker loads the next page after scrolling', (
    tester,
  ) async {
    final requests = <({int offset, int limit})>[];

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Mahsulot tanlang',
          hintText: 'Mahsulot qidiring',
          pageSize: 50,
          loadPage: (query, offset, limit) async {
            requests.add((offset: offset, limit: limit));
            final count = offset == 0 ? 50 : (offset == 50 ? 10 : 0);
            return List.generate(
              count,
              (index) => _PickerItem(
                'Mahsulot ${offset + index}',
                'ITEM-${offset + index}',
              ),
            );
          },
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requests, [(offset: 0, limit: 50)]);

    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();

    expect(requests, [
      (offset: 0, limit: 50),
      (offset: 50, limit: 50),
    ]);
  });

  testWidgets('long press enables multi-select and check confirms selection', (
    tester,
  ) async {
    final selected = <_PickerItem>[];
    _PickerItem? singleSelection;

    await tester.pumpWidget(
      _wrap(
        M3AsyncPickerSheet<_PickerItem>(
          title: 'Qolip tanlang',
          hintText: 'Qolip qidiring',
          loadPage: (query, offset, limit) async => const [
            _PickerItem('Abrazes', 'Q-1'),
            _PickerItem('Abrazesla', 'Q-2'),
            _PickerItem('Botinka', 'Q-3'),
          ],
          itemTitle: (item) => item.title,
          itemSubtitle: (item) => item.subtitle,
          itemKey: (item) => item.subtitle,
          onSelected: (item) => singleSelection = item,
          onMultiSelected: selected.addAll,
          selectedCountLabel: (count) => '$count ta qolip tanlandi',
          confirmSelectionTooltip: 'Tanlangan qoliplarni tasdiqlash',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Abrazes'));
    await tester.pumpAndSettle();

    expect(find.text('1 ta qolip tanlandi'), findsOneWidget);
    expect(singleSelection, isNull);

    await tester.tap(find.text('Abrazesla'));
    await tester.pumpAndSettle();

    expect(find.text('2 ta qolip tanlandi'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(3));

    await tester.tap(
      find.byTooltip('Tanlangan qoliplarni tasdiqlash'),
    );
    await tester.pumpAndSettle();

    expect(selected.map((item) => item.subtitle), ['Q-1', 'Q-2']);
    expect(singleSelection, isNull);
  });
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData(useMaterial3: true),
    locale: const Locale('uz'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

class _PickerItem {
  const _PickerItem(this.title, this.subtitle);

  final String title;
  final String subtitle;
}
