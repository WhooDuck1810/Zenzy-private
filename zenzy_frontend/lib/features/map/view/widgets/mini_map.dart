import 'package:flutter/widgets.dart';

import '../../../../models/lat_lon.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/geo_map.dart';
import '../map_helpers.dart';

/// Bản đồ thu nhỏ đứng yên, ghim ở giữa; bấm để xem trên bản đồ lớn (hoặc [onTap]).
/// Mỗi cái là một bản đồ thật nên chỉ dùng một cái trên mỗi màn hình, không dùng trong danh sách.
class MiniMap extends StatelessWidget {
  const MiniMap(this.at, {super.key, this.height = 130, this.onTap});
  final LatLon at;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        h: height,
        r: 16,
        bg: Z.lavender,
        clip: true,
        onTap: onTap ?? () => showOnMap(at),
        child: IgnorePointer(
          child: GeoMap(
            key: ValueKey((at.latitude, at.longitude)),
            start: at,
            interactive: false,
            attributionBottom: 6,
            pins: [GeoPin('here', at, const Svg('t/logo_pin', w: 34, h: 34))],
          ),
        ),
      );
}
