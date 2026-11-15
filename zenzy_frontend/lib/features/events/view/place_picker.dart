import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/geo_map.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';

/// Bản đồ toàn màn hình để chọn một điểm: ghim đứng giữa, bản đồ di chuyển bên dưới.
Future<LatLon?> pickPlace(LatLon initial) =>
    Nav.key.currentState!.push<LatLon>(PageRouteBuilder<LatLon>(pageBuilder: (_, _, _) => _PlacePicker(initial)));

class _PlacePicker extends StatefulWidget {
  const _PlacePicker(this.initial);
  final LatLon initial;
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  late LatLon center = widget.initial;
  final camera = MapCamera();
  bool hasPermission = false;

  @override
  void initState() {
    super.initState();
    app.hasLocationPermission().then((ok) => mounted ? setState(() => hasPermission = ok) : null);
  }

  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Screen(
        bg: Z.white,
        child: Stack(children: [
          Positioned.fill(
            child: GeoMap(
              pins: const [],
              start: widget.initial,
              camera: camera,
              showMyLocation: hasPermission,
              zoom: 16.5,
              attributionBottom: 120 + MediaQuery.paddingOf(context).bottom,
              onIdle: (c) => center = c,
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Bx(
                w: 44,
                h: 44,
                circle: true,
                bg: Z.coral,
                shadow: zShadow(const Color(0x332F3C7E), 8, 4),
                align: Alignment.center,
                child: const Svg('s14/map_pin_plus', tint: Z.white),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Col([
              const StatusBarSpace(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Rw([
                  IconBtn('s07/arrow_left', 'Back', () => Navigator.of(context).pop(), bg: Z.white),
                  const Bx(r: 12, bg: Z.white, pad: EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: T('Move the map to place the pin', 13, Z.navy, w: semiBold)),
                ], gap: 8),
              ),
            ], fill: true),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Bx(
              bg: Z.white,
              pad: const EdgeInsets.all(20),
              child: Col([
                Rw([
                  Expanded(child: SecondaryButton(tr('My location'), camera.followMe, enabled: app.position.value != null)),
                  Expanded(child: PrimaryButton(tr('Use this place'), () => Navigator.of(context).pop(center))),
                ], gap: 10, fill: true),
                const NavBarSpace(),
              ], fill: true),
            ),
          ),
        ]),
      );
}
