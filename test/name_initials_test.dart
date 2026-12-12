import 'package:accord_mobile_v2/src/core/formatters/name_initials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the first and last nonempty names and preserves graphemes', () {
    expect(nameInitials('  ali   ibn \t vali ', fallback: 'X'), 'AV');
    expect(nameInitials('sofiya', fallback: 'X'), 'S');
    expect(nameInitials('e\u0301lodie 👨‍👩‍👦', fallback: 'X'),
        'E\u0301👨‍👩‍👦');
  });

  test('an empty name uses the caller’s own fallback', () {
    for (final fallback in ['A', 'H', 'I', 'O', 'Y']) {
      expect(nameInitials(' \t\n ', fallback: fallback), fallback);
    }
  });
}
