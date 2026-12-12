import 'package:test/test.dart';
import 'package:ui_reuse/ui_reuse.dart';

const _tile = """
Column(
  children: [
    Row(children: [Icon(icon), Text(label)]),
    const SizedBox(height: 6),
    Text(value),
  ],
)
""";

void main() {
  test(
    'matches renamed builders across formatting, constants and data bindings',
    () {
      final check = UiReuseCheck()
        ..add(
          'profile.dart',
          'class Profile { Widget build(context) => $_tile; }',
        )
        ..add('order.dart', '''
        class Order {
          Widget build(context) {
            return Column(children: [Row(children: [Icon(symbol), Text(name)]),
              /* different spacing */ SizedBox(height: 10), Text(amount)]);
          }
        }
      ''');
      final sites = check.duplicates.single;
      expect(sites.map((s) => s.owner), ['Profile.build', 'Order.build']);
      expect(sites.last.path, 'order.dart');
      expect(sites.last.line, 3);
    },
  );

  test(
    'detects a reusable helper pasted inside a screen in either file order',
    () {
      for (final order in [true, false]) {
        final check = UiReuseCheck();
        void addHelper() =>
            check.add('helper.dart', 'Widget tile() => $_tile;');
        if (order) addHelper();
        check.add(
          'screen.dart',
          'class Screen { Widget build(context) => Scaffold(body: $_tile); }',
        );
        if (!order) addHelper();
        expect(
          check.duplicates.single.where((s) => s.root).single.owner,
          'tile',
        );
      }
    },
  );

  test('matches conditional builders using a local widget', () {
    final check = UiReuseCheck();
    for (final name in ['Handle', 'OtherHandle']) {
      check.add('$name.dart', '''
        class $name {
          Widget build(context) {
            final bar = Container(width: 36, height: 4, color: color);
            return centered ? Center(child: bar) : bar;
          }
        }
      ''');
    }
    expect(check.duplicates.single, hasLength(2));
  });

  test('inline matches without an extracted widget are advisory', () {
    final check = UiReuseCheck()
      ..add('left.dart', 'Widget a() => Card(child: $_tile);')
      ..add(
        'right.dart',
        'Widget b() => Padding(padding: inset, child: $_tile);',
      );
    expect(check.duplicates, isEmpty);
    expect(check.inlineCandidates.single, hasLength(2));
  });

  test('allows reuse, trivial wrappers, distinct layouts and non-UI code', () {
    final check = UiReuseCheck()
      ..add('a.dart', '''
        Widget greeting() => Center(child: Text("Hello"));
        Widget tile() => $_tile;
        Widget shared() => ProfileHeader(title: name, subtitle: city);
        Widget passthrough() => widget.child;
        Data calculated() => $_tile;
      ''')
      ..add('b.dart', '''
        Widget greeting() => Center(child: Text("Hello"));
        Widget tile() => ${_tile.replaceFirst('Column', 'Stack')};
        Widget shared() => ProfileHeader(title: name, subtitle: city);
        Widget passthrough() => widget.child;
      ''');
    expect(check.duplicates, isEmpty);
  });

  test('distinguishes named constructors and preserves small row labels', () {
    final check = UiReuseCheck()
      ..add('items.dart', '''
        Widget name() => Card.filled(child: Row(children: [Text('Name', maxLines: 1), icon]));
        Widget date() => Card.filled(child: Row(children: [Text('Date', maxLines: 1), icon]));
        Widget other() => Card.outlined(child: Row(children: [Text('Name', maxLines: 1), icon]));
      ''');
    expect(check.duplicates, isEmpty);
    check.add('copy.dart', '''
      Widget copy() => const Card.filled(child: Row(children: [Text('Name', maxLines: 1), badge]));
    ''');
    expect(check.duplicates.single.map((site) => site.owner), ['name', 'copy']);
  });

  test('a syntactically invalid source cannot pass silently', () {
    expect(
      () => UiReuseCheck().add('broken.dart', 'Widget build( => ;'),
      throwsArgumentError,
    );
  });
}
