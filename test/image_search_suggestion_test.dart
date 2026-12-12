import 'package:accord_mobile_v2/src/core/search/image_search_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('photo search keeps the first spelling and ignores malformed values',
      () {
    final suggestion = ImageSearchSuggestion.fromPayload({
      'display_query': '  Label  ',
      'background_queries': ['  Milk ', null, 'MILK', '', 'Water', 12],
      'visible_text': '  label raw  ',
    });
    expect(suggestion.displayQuery, 'Label');
    expect(suggestion.backgroundQueries, ['Milk', 'Water']);
    expect(suggestion.visibleText, 'label raw');
  });

  test('a missing title falls back to the first nonempty query', () {
    final suggestion = ImageSearchSuggestion.fromPayload({
      'background_queries': [' ', 'Qolip'],
    });
    expect(suggestion.displayQuery, 'Qolip');
  });

  test('text without usable queries keeps the no-result failure', () {
    expect(
      () => ImageSearchSuggestion.fromPayload({'visible_text': 'text'}),
      throwsA(isA<ImageSearchException>().having(
        (error) => error.failure,
        'failure',
        ImageSearchFailure.noResult,
      )),
    );
  });
}
