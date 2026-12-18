import 'package:fasting/veggies.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every vegetable draws something', () {
    final art = veggieArt();
    expect(art, hasLength(6));
    for (final a in art) {
      expect(a.replaceAll(RegExp(r'\s'), '').length, greaterThan(150));
    }
  });
}
