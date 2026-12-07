import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/ui/components.dart';
import 'package:zenzy_frontend/ui/design/design.dart';

double ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  test('text colours reach 4.5:1 on their backgrounds (WCAG AA)', () {
    for (final (name, fg, bg) in [
      ('white on coral', Z.white, Z.coral),
      ('coral on white', Z.coral, Z.white),
      ('coral on canvas', Z.coral, Z.canvas),
      ('coral on blush', Z.coralDeep, blush),
      ('purple on white', Z.purple, Z.white),
      ('purple on lavender', Z.purple, Z.lavender),
      ('orange on peach', orange, peach),
      ('green on mint', green, mint),
      ('secondary on white', Z.secondary, Z.white),
    ]) {
      expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: name);
    }
  });

  test('input borders reach 3:1 on white', () => expect(ratio(Z.inputBorder, Z.white), greaterThanOrEqualTo(3)));
}
