import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/ui/geo_map.dart';

void main() {
  const h = 800.0;
  // Camera distance used by MapLibre for an 800 px tall map (field of view 36.87°).
  final d = 0.5 * h / math.tan(0.6435011087932844 / 2);

  test('flat and unrotated: a pin stays where the flat projection puts it', () {
    expect(projectOnTiltedMap(const Offset(120, -80), height: h), const Offset(120, -80));
  });

  test('the map centre never moves, whatever the tilt', () {
    for (final pitch in [0.0, 30.0, 60.0]) {
      expect(projectOnTiltedMap(Offset.zero, height: h, pitchDeg: pitch), Offset.zero);
    }
  });

  test('tilted: far pins move down towards the horizon and shrink, near pins spread out', () {
    const far = Offset(100, -300); // north of the centre = towards the top of the screen
    const near = Offset(100, 300);
    final f = projectOnTiltedMap(far, height: h, pitchDeg: 60)!;
    final n = projectOnTiltedMap(near, height: h, pitchDeg: 60)!;
    // Ground distances are foreshortened: the far pin is much closer to the centre on screen than on a flat map.
    expect(f.dy, greaterThan(far.dy));
    expect(f.dy.abs(), lessThan(300 * math.cos(math.pi / 3) + 1));
    expect(f.dx.abs(), lessThan(100));
    expect(n.dx.abs(), greaterThan(100));
    // Same perspective formula MapLibre uses: depth d - y·sin(pitch).
    final t = 60 * math.pi / 180;
    expect(n.dy, closeTo(300 * math.cos(t) * d / (d - 300 * math.sin(t)), 1e-9));
  });

  test('a pin behind the camera is not drawn; a very far one sits just below the horizon', () {
    expect(projectOnTiltedMap(Offset(0, d * 3), height: h, pitchDeg: 60), isNull);
    final t = 60 * math.pi / 180;
    final horizon = -d * math.cos(t) / math.sin(t);
    final veryFar = projectOnTiltedMap(const Offset(0, -1e7), height: h, pitchDeg: 60)!;
    expect(veryFar.dy, greaterThan(horizon));
    expect(veryFar.dy, closeTo(horizon, 1));
  });

  test('a map turned to face east shows east at the top', () {
    final p = projectOnTiltedMap(const Offset(100, 0), height: h, bearingDeg: 90)!;
    expect(p.dx, closeTo(0, 1e-9));
    expect(p.dy, closeTo(-100, 1e-9));
  });
}
