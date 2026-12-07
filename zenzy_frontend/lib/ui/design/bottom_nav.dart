import 'package:flutter/widgets.dart';

import 'design.dart';

enum ZTab { map, feed, chat, profile }

/// Thanh điều hướng "Zenzy / Navigation" của Figma: Map · Feed · + · Chat · Profile.
/// [selected] null = không tab nào sáng.
class ZenzyBottomNav extends StatelessWidget {
  const ZenzyBottomNav(this.selected, {super.key, required this.onTab, required this.onAdd});
  final ZTab? selected;
  final ValueChanged<ZTab> onTab;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    Widget item(String icon, String label, ZTab tab) {
      final color = selected == tab ? Z.coral : Z.secondary;
      return Semantics(
        button: true,
        label: label,
        selected: selected == tab,
        child: Bx(
          w: 56,
          h: 56,
          align: Alignment.center,
          onTap: () => onTab(tab),
          child: Col([Svg(icon, tint: color), T(label, 11, color, w: semiBold)], gap: 4, cross: CrossAxisAlignment.center),
        ),
      );
    }

    return ColoredBox(
      color: Z.white,
      child: Col([
        const HLine(Z.lavender),
        SizedBox(
          height: 63,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Rw([
              item('s03/house', 'Map', ZTab.map),
              item('s03/newspaper', 'Feed', ZTab.feed),
              Semantics(
                button: true,
                label: 'Create',
                child: Bx(
                  w: 48,
                  h: 48,
                  circle: true,
                  bg: Z.coral,
                  shadow: zShadow(alpha(Z.coral, 0.25), 6, 4),
                  align: Alignment.center,
                  onTap: onAdd,
                  child: const Svg('s03/plus'),
                ),
              ),
              item('s03/message_circle', 'Chat', ZTab.chat),
              item('s03/user', 'Profile', ZTab.profile),
            ], fill: true, main: MainAxisAlignment.spaceBetween),
          ),
        ),
        const NavBarSpace(),
      ], fill: true),
    );
  }
}

/// Chip lọc trên bản đồ (Friends / Events / Shops).
class MapChip extends StatelessWidget {
  const MapChip(this.icon, this.label, this.selected, this.onTap, {super.key});
  final String icon, label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Bx(
        circle: true,
        bg: selected ? Z.coral : Z.white,
        shadow: selected ? zShadow(alpha(Z.coral, 0.15), 4, 4) : zShadow(const Color(0x12000000), 6, 4),
        minH: 40,
        pad: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        onTap: onTap,
        child: Rw([Svg(icon, tint: selected ? Z.white : Z.navy), T(label, 13, selected ? Z.white : Z.navy, w: semiBold)], gap: 6),
      );
}

/// Nút tròn trắng "định vị lại bản thân", giống Google Maps.
class LocateButton extends StatelessWidget {
  const LocateButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'My location',
        child: Bx(
          w: 44,
          h: 44,
          circle: true,
          bg: Z.white,
          shadow: zShadow(const Color(0x1F000000), 8, 4),
          align: Alignment.center,
          onTap: onTap,
          child: const Svg('s04/locate_fixed', w: 22, h: 22),
        ),
      );
}

/// Thẻ trắng dùng cho ô nhập / nút trên các màn đăng nhập.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.children, this.center = false, this.gap = 0, this.onTap});
  final List<Widget> children;
  final bool center;
  final double gap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        h: 52,
        r: 16,
        bg: Z.white,
        border: Z.lavender,
        shadow: zShadow(const Color(0x0A1A1B2F), 6, 4),
        pad: EdgeInsets.symmetric(horizontal: center ? 24 : 16),
        onTap: onTap,
        child: Rw(children, gap: gap, fill: true, main: center ? MainAxisAlignment.center : MainAxisAlignment.start),
      );
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Rw([
          Expanded(child: HLine(Z.lavender)),
          T('or', 14, Z.purple, w: medium),
          Expanded(child: HLine(Z.lavender)),
        ], gap: 12, fill: true),
      );
}

class TermsText extends StatelessWidget {
  const TermsText({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: T.rich([
          span('By continuing, you agree to Zenzy’s '),
          span('Terms of Service', color: Z.coral, w: semiBold, underline: true),
          span(' and '),
          span('Privacy Policy', color: Z.coral, w: semiBold, underline: true),
        ], 12, Z.purple, lh: 1.4, align: TextAlign.center),
      );
}
