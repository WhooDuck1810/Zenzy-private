import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/geo_map.dart';
import '../../../../ui/i18n.dart';
import 'place_visuals.dart';

class FriendMarker extends StatelessWidget {
  const FriendMarker(this.f, this.onTap, {super.key});
  final FriendLocation f;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: f.user.displayName,
        child: Bx(
          onTap: onTap,
          child: Col([
            Bx(
              w: 50,
              h: 50,
              circle: true,
              bg: Z.white,
              border: Z.coralBright,
              bw: 3,
              shadow: zShadow(const Color(0x262F3C7E), 9, 6),
              align: Alignment.center,
              child: Avatar(f.user, 40),
            ),
            Transform.translate(
              offset: const Offset(0, -4),
              child: Bx(
                r: 10,
                bg: Z.white,
                pad: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: T(f.user.displayName.split(' ').first, 10, Z.navy, w: semiBold, maxLines: 1),
              ),
            ),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

/// Ghim cửa hàng hoặc sự kiện: ảnh của nó (không có ảnh thì biểu tượng), viền trắng rồi viền màu [ring].
/// Cửa hàng là ô vuông bo góc, sự kiện là hình tròn, nên vẫn phân biệt được khi cả hai đều có ảnh.
class PlaceMarker extends StatelessWidget {
  const PlaceMarker(this.thumb, this.ring, this.label, this.badge, this.onTap, {super.key, this.selected = false});
  final PlaceThumb thumb;
  final Color ring;

  /// Ghim đang được chọn: to hơn.
  final bool selected;
  final String label;
  final String? badge;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Bx(
          onTap: onTap,
          pad: const EdgeInsets.only(top: 8, right: 12),
          child: Col([
            Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Z.white,
                  border: Border.all(color: ring, width: selected ? 3.5 : 2.5),
                  borderRadius: BorderRadius.circular(thumb.round ? 100 : thumb.size * 0.28 + 4),
                  boxShadow: [zShadow(const Color(0x332F3C7E), 9, 6)],
                ),
                child: thumb,
              ),
              if (badge != null)
                Positioned(
                  right: -10,
                  top: -6,
                  child: Bx(
                    r: 8,
                    bg: const Color(0xFFFFB020),
                    border: Z.white,
                    bw: 1.5,
                    pad: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    child: T(badge!, 9, Z.navy, w: extraBold),
                  ),
                ),
            ]),
            Bx(w: 10, h: 6, br: const BorderRadius.vertical(bottom: Radius.circular(5)), bg: ring),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

/// Một nhóm ghim gần nhau (cửa hàng, sự kiện): vòng tròn có số ghim, viền theo loại nhiều nhất; có cả hai loại thì
/// dưới vòng có một chấm màu cho mỗi loại. Bấm để phóng tới và tách nhóm ra.
class ClusterMarker extends StatelessWidget {
  const ClusterMarker(this.members, this.onTap, {super.key});
  final List<GeoPin> members;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = members.length;
    final size = n < 10 ? 44.0 : (n < 100 ? 50.0 : 56.0);
    // Mỗi loại một chấm, loại nhiều ghim nhất đứng đầu và tô viền vòng tròn.
    final counts = <Color, int>{};
    for (final m in members) {
      final c = m.color;
      if (c != null) counts[c] = (counts[c] ?? 0) + 1;
    }
    final kinds = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final ring = kinds.isEmpty ? Z.purple : kinds.first;
    return Semantics(
      button: true,
      label: '$n ${tr('items here')}. ${tr('Tap to zoom in')}',
      child: Bx(
        onTap: onTap,
        pad: const EdgeInsets.only(top: 8),
        child: Col([
          Bx(
            w: size,
            h: size,
            circle: true,
            bg: Z.white,
            border: ring,
            bw: 3,
            shadow: zShadow(const Color(0x332F3C7E), 10, 6),
            align: Alignment.center,
            child: T(n > 999 ? '999+' : '$n', n < 100 ? 16 : 13, Z.navy, w: extraBold, maxLines: 1),
          ),
          if (kinds.length > 1)
            Transform.translate(
              offset: const Offset(0, -6),
              child: Bx(
                r: 6,
                bg: Z.white,
                pad: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Rw([for (final k in kinds) Bx(w: 6, h: 6, circle: true, bg: k)], gap: 3),
              ),
            )
          else
            Bx(w: 10, h: 6, br: const BorderRadius.vertical(bottom: Radius.circular(5)), bg: ring),
        ], cross: CrossAxisAlignment.center),
      ),
    );
  }
}

class MapBottomCard extends StatelessWidget {
  const MapBottomCard(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Bx(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        w: double.infinity,
        r: 16,
        bg: Z.white,
        shadow: zShadow(const Color(0x14000000), 10, 6),
        pad: const EdgeInsets.all(12),
        child: child,
      );
}

class MapInfoCard extends StatelessWidget {
  const MapInfoCard(this.icon, this.title, this.message, this.action, this.onAction, {super.key});
  final String icon, title, message, action;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => MapBottomCard(Rw([
        Bx(w: 40, h: 40, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg(icon, w: 20, h: 20, tint: Z.purple)),
        Expanded(child: Col([T(title, 13, Z.navy, w: bold, maxLines: 1), T(message, 11, Z.secondary, lh: 1.35, maxLines: 3)], gap: 2)),
        Pill(action, onAction),
      ], gap: 12, fill: true));
}
