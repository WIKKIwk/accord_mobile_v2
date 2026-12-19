import 'package:accord_mobile_v2/src/core/realtime/delta_status_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('status edits preserve prior views, other scopes and order membership',
      () {
    final original = {
      'a': {for (var i = 0; i < 1000; i++) 'o$i': 'pending'},
      'b': {'shared': 'pending'},
    };
    Map<String, dynamic> patch(Map<String, dynamic> values,
            [List<String> remove = const []]) =>
        {
          'scopes': {
            'a': {'upsert': values, 'remove': remove}
          },
          'remove': []
        };
    String decode(Object? raw) => raw as String;
    final first = applyStatusPatch(original, patch({'o5': 'paused'}), decode);
    final next = applyStatusPatch(first, patch({'o5': 'completed'}), decode);
    expect(original['a']!['o5'], 'pending');
    expect(first['a']!['o5'], 'paused');
    expect(next['a']!['o5'], 'completed');
    expect(next['b'], same(original['b']));
    expect(next['a']!.keys, original['a']!.keys);
    expect(() => next['a']!['o5'] = 'pending', throwsUnsupportedError);
    final changed =
        applyStatusPatch(next, patch({'new': 'pending'}, ['o5']), decode);
    expect(changed['a']!.containsKey('o5'), isFalse);
    expect(changed['a']!.keys.last, 'new');
    expect(() => applyStatusPatch(next, patch({'': 'invalid'}), decode),
        throwsFormatException);
    expect(next['a']!['o5'], 'completed');
  });
}
