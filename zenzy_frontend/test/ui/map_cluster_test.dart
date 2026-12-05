import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/models/lat_lon.dart';
import 'package:zenzy_frontend/ui/map_cluster.dart';

/// Một điểm cách [base] [dx], [dy] pixel màn hình ở mức [zoom] (lệch nhỏ nên coi như phẳng).
LatLon _offset(LatLon base, double dx, double dy, double zoom) {
  final metersPerPx = 156543.03392 * math.cos(base.latitude * math.pi / 180) / math.pow(2, zoom) / 2; // ô 512px
  return LatLon(base.latitude - dy * metersPerPx / 111320, base.longitude + dx * metersPerPx / (111320 * math.cos(base.latitude * math.pi / 180)));
}

void main() {
  const base = LatLon(10.7769, 106.7009); // Quận 1
  const zoom = 14.0;
  List<String> keys(Cluster<(String, LatLon)> c) => [for (final m in c.members) m.$1];

  test('pins closer than the radius join one cluster at their average position; far pins stay single', () {
    final items = [
      ('a', base),
      ('b', _offset(base, 20, 0, zoom)),
      ('c', _offset(base, 0, 30, zoom)),
      ('far', _offset(base, 400, 400, zoom)),
    ];
    final out = clusterPoints(items, (i) => i.$2, zoom: zoom, radius: 52);
    expect(out.map(keys), [
      ['a', 'b', 'c'],
      ['far'],
    ]);
    expect(out.first.single, isFalse);
    expect(out.last.single, isTrue);
    expect(out.first.at.latitude, closeTo((items[0].$2.latitude + items[1].$2.latitude + items[2].$2.latitude) / 3, 1e-9));
  });

  test('zooming in splits a cluster: the same pins are apart at a higher zoom', () {
    final items = [('a', base), ('b', _offset(base, 30, 0, zoom))];
    expect(clusterPoints(items, (i) => i.$2, zoom: zoom, radius: 52).length, 1);
    expect(clusterPoints(items, (i) => i.$2, zoom: zoom + 1, radius: 52).length, 2); // 60 px apart now
  });

  test('a pin marked keepApart is never grouped, and nothing is grouped from clusterMaxZoom on', () {
    final items = [('a', base), ('sel', base), ('b', base)];
    final out = clusterPoints(items, (i) => i.$2, zoom: zoom, radius: 52, keepApart: (i) => i.$1 == 'sel');
    expect(out.map(keys), [
      ['a', 'b'],
      ['sel'],
    ]);
    expect(clusterPoints(items, (i) => i.$2, zoom: clusterMaxZoom, radius: 52).length, 3);
  });

  test('from clusterMaxZoom on, pins on the same spot are spread around a small circle instead of hiding each other', () {
    final apart = _offset(base, 200, 0, clusterMaxZoom);
    final items = [('a', base), ('b', base), ('c', base), ('apart', apart)];
    final out = clusterPoints(items, (i) => i.$2, zoom: clusterMaxZoom, radius: 50);
    expect(out.every((c) => c.single), isTrue);
    expect(out.map(keys).expand((k) => k), ['a', 'b', 'c', 'apart']);
    final shifts = [for (final c in out.take(3)) c.shift];
    for (final s in shifts) {
      expect(s.distance, closeTo(30, 1e-9)); // 0,6 × radius
    }
    expect(shifts.toSet().length, 3);
    expect(out.last.shift, Offset.zero); // a pin with room around it stays where it is
    expect(out.last.at, apart);
  });

  test('no two clusters end up closer than the radius (merged clusters are merged again)', () {
    // A chain of pins 40 px apart: one pass leaves clusters whose centres are still too close.
    final items = [for (var i = 0; i < 8; i++) ('p$i', _offset(base, i * 40.0, 0, zoom))];
    final out = clusterPoints(items, (i) => i.$2, zoom: zoom, radius: 52);
    for (final a in out) {
      for (final b in out) {
        if (identical(a, b)) continue;
        final d = projectWorld(a.at.latitude, a.at.longitude, zoom) - projectWorld(b.at.latitude, b.at.longitude, zoom);
        expect(d.distance, greaterThanOrEqualTo(52));
      }
    }
  });

  test('every pin ends up in exactly one cluster, also for many pins', () {
    final rnd = math.Random(7);
    final items = [for (var i = 0; i < 2000; i++) ('p$i', _offset(base, rnd.nextDouble() * 2000, rnd.nextDouble() * 2000, zoom))];
    final out = clusterPoints(items, (i) => i.$2, zoom: zoom, radius: 52);
    final all = [for (final c in out) ...keys(c)]..sort();
    expect(all, ([for (final i in items) i.$1]..sort()));
    expect(out.length, lessThan(items.length));
    for (var i = 0; i < out.length; i++) {
      for (var j = i + 1; j < out.length; j++) {
        final d = projectWorld(out[i].at.latitude, out[i].at.longitude, zoom) - projectWorld(out[j].at.latitude, out[j].at.longitude, zoom);
        expect(d.distance, greaterThanOrEqualTo(52 * 0.999));
      }
    }
  });

  group('zoomToFit', () {
    test('zooms until the cluster spans the viewport, at least one level and at most clusterMaxZoom', () {
      final a = base, b = _offset(base, 40, 0, zoom); // 40 px apart at 14 → 300 px apart near 16.9
      final z = zoomToFit([a, b], width: 300, height: 400, current: zoom);
      expect(z, closeTo(zoom + math.log(300 / 40) / math.ln2, 0.01));
      expect(zoomToFit([a, _offset(base, 299, 0, zoom)], width: 300, height: 400, current: zoom), zoom + 1);
      expect(zoomToFit([a, a], width: 300, height: 400, current: zoom), clusterMaxZoom); // same spot: go all the way
      expect(zoomToFit([a, b], width: 300, height: 400, current: 16.8), clusterMaxZoom);
    });
  });
}
