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
                child: T(f.user.displayName.split(' ').first, 11, Z.navy, w: semiBold, maxLines: 1),
              ),
            ),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

/// Ghim cửa hàng hoặc sự kiện: ảnh của nó (không có ảnh thì biểu tượng), viền trắng rồi viền màu [ring].
/// Cửa hàng là ô vuông bo góc, sự kiện là hình tròn, nên vẫn phân biệt được khi cả hai đều có ảnh.
class PlaceMarker extends StatelessWidget {
  const PlaceMarker(this.thumb, this.ring, this.label, this.badge, this.onTap, {super.key, this.selected = false, this.live = false});
  final PlaceThumb thumb;
  final Color ring;

  /// Ghim đang được chọn: to hơn.
  final bool selected;

  /// Đang diễn ra: có vòng sáng lan ra quanh ghim.
  final bool live;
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
              if (live) Positioned.fill(child: LivePulse(ring)),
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
                    child: T(badge!, 11, Z.navy, w: extraBold, maxLines: 1),
                  ),
                ),
            ]),
            Bx(w: 10, h: 6, br: const BorderRadius.vertical(bottom: Radius.circular(5)), bg: ring),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

/// Vòng sáng lan ra rồi mờ dần, lặp lại. Máy tắt hiệu ứng chuyển động thì chỉ là một quầng đứng yên.
class LivePulse extends StatefulWidget {
  const LivePulse(this.color, {super.key});
  final Color color;
  @override
  State<LivePulse> createState() => _LivePulseState();
}

class _LivePulseState extends State<LivePulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 0.4;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _PulsePainter(_c, widget.color)));
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawCircle(size.center(Offset.zero), size.width / 2 * (1 + 0.6 * t.value), Paint()..color = alpha(color, 0.45 * (1 - t.value)));

  @override
  bool shouldRepaint(_PulsePainter old) => old.color != color;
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
        Expanded(child: Col([T(title, 13, Z.navy, w: bold, maxLines: 1), T(message, 12, Z.secondary, lh: 1.35, maxLines: 3)], gap: 2)),
        Pill(action, onAction),
      ], gap: 12, fill: true));
}
