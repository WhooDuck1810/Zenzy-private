import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/map/view/map_helpers.dart';
import 'package:zenzy_frontend/models/lat_lon.dart';

/// Stands in for the map page: takes the focus when it changes and once after its first frame, like HomeMapPage.
class _FakeMap extends StatefulWidget {
  const _FakeMap(this.took);
  final List<LatLon> took;
  @override
  State<_FakeMap> createState() => _FakeMapState();
}

class _FakeMapState extends State<_FakeMap> {
  void _focus() {
    if (!mounted) return;
    final p = takeMapFocus(context);
    if (p != null) widget.took.add(p);
  }

  @override
  void initState() {
    super.initState();
    mapFocus.addListener(_focus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
  }

  @override
  void dispose() {
    mapFocus.removeListener(_focus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

PageRoute<void> _route(Widget child) => PageRouteBuilder(pageBuilder: (_, _, _) => child);

void main() {
  tearDown(() => mapFocus.value = null);

  testWidgets('the old map page under search leaves the point for the new map page', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    final oldMap = <LatLon>[], newMap = <LatLon>[];
    await tester.pumpWidget(WidgetsApp(
      navigatorKey: nav,
      color: const Color(0xFFFFFFFF),
      onGenerateRoute: (_) => _route(_FakeMap(oldMap)),
    ));
    nav.currentState!.push(_route(const SizedBox())); // the search screen
    await tester.pumpAndSettle();

    // What showOnMap does: set the point, then replace the whole stack with a new map page.
    const p = LatLon(10.7769, 106.7009);
    mapFocus.value = p;
    nav.currentState!.pushAndRemoveUntil(_route(_FakeMap(newMap)), (_) => false);
    await tester.pumpAndSettle();

    expect(oldMap, isEmpty);
    expect(newMap, [p]);
    expect(mapFocus.value, isNull);
  });

  testWidgets('the map page on screen takes a point at once', (tester) async {
    final took = <LatLon>[];
    await tester.pumpWidget(WidgetsApp(color: const Color(0xFFFFFFFF), onGenerateRoute: (_) => _route(_FakeMap(took))));
    await tester.pump();
    const p = LatLon(10.8, 106.7);
    mapFocus.value = p;
    expect(took, [p]);
    expect(mapFocus.value, isNull);
  });
}
