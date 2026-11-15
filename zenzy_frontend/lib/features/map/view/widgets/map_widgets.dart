import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';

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
              border: Z.coral,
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

class PlaceMarker extends StatelessWidget {
  const PlaceMarker(this.icon, this.bg, this.label, this.badge, this.onTap, {super.key});
  final String icon;
  final Color bg;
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
              Bx(
                w: 44,
                h: 44,
                circle: true,
                bg: bg,
                border: Z.white,
                bw: 2,
                shadow: zShadow(const Color(0x262F3C7E), 9, 6),
                align: Alignment.center,
                child: Svg(icon, w: 20, h: 20, tint: Z.white),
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
            Bx(w: 10, h: 6, br: const BorderRadius.vertical(bottom: Radius.circular(5)), bg: bg),
          ], cross: CrossAxisAlignment.center),
        ),
      );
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
