import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/topic_icons.dart';
import '../map_helpers.dart';

// Hình của cửa hàng và sự kiện, dùng chung cho ghim bản đồ, danh sách và trang chi tiết: có ảnh thì hiện ảnh,
// không có thì hiện biểu tượng trên nền màu. Cửa hàng là ô vuông bo góc, sự kiện là hình tròn.

/// Màu nền của từng loại sự kiện khi không có ảnh.
LinearGradient eventGradient(String type) {
  final (a, b) = switch (type) {
    'SPORTS' => (const Color(0xFF26A269), const Color(0xFF0E6B40)),
    'STUDY' => (const Color(0xFF4C8DF0), const Color(0xFF2450B8)),
    'OTHER' => (const Color(0xFFEB8A35), const Color(0xFFB24A14)),
    _ => (const Color(0xFF9478EE), const Color(0xFF5440B5)),
  };
  return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]);
}

/// Ảnh để hiện cỡ nhỏ: ảnh thu nhỏ nếu có, không thì ảnh bìa (cửa hàng và sự kiện tạo trước bản 1.11).
String? smallPhoto(String? thumbUrl, String? coverUrl) => [thumbUrl, coverUrl].where((u) => u != null && u.isNotEmpty).firstOrNull;

/// Hình nhỏ của một địa điểm: [photo] phủ lên biểu tượng, nên khi ảnh đang tải hoặc lỗi vẫn thấy biểu tượng.
class PlaceThumb extends StatelessWidget {
  const PlaceThumb({super.key, required this.icon, required this.size, required this.photo, required this.round, this.bg, this.gradient});

  PlaceThumb.shop(Shop s, this.size, {super.key})
      : icon = shopTopicIcon(s.tags),
        photo = smallPhoto(s.thumbUrl, s.coverUrl),
        round = false,
        bg = Z.navy,
        gradient = null;

  PlaceThumb.event(Event e, this.size, {super.key})
      : icon = eventIcon(e),
        photo = smallPhoto(e.thumbUrl, e.coverUrl),
        round = true,
        bg = null,
        gradient = eventGradient(e.type);

  final String icon;
  final double size;
  final String? photo;
  final bool round;
  final Color? bg;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(round ? size / 2 : size * 0.28);
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(color: bg, gradient: gradient),
          child: Stack(fit: StackFit.expand, children: [
            Center(child: Svg(icon, w: size * 0.46, h: size * 0.46, tint: Z.white)),
            if (photo != null) netPicture(photo!, cacheWidth: 200),
          ]),
        ),
      ),
    );
  }
}

/// Phần đầu trang chi tiết: ảnh lớn, hoặc biểu tượng lớn trên nền màu.
class PlaceHero extends StatelessWidget {
  const PlaceHero({super.key, required this.icon, required this.photo, required this.gradient});
  final String icon;
  final String? photo;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: Stack(fit: StackFit.expand, children: [
          // Biểu tượng lớn, mờ, tràn góc phải cho nền đỡ phẳng.
          Positioned(right: -24, bottom: -28, child: Svg(icon, w: 170, h: 170, tint: alpha(Z.white, 0.16))),
          if (photo == null)
            Center(
              child: Bx(w: 64, h: 64, circle: true, bg: alpha(Z.white, 0.2), align: Alignment.center, child: Svg(icon, w: 30, h: 30, tint: Z.white)),
            ),
          if (photo != null) netPicture(photo!),
        ]),
      );
}

/// Hình của một món: ảnh, hoặc biểu tượng theo tên món, hoặc chữ cái đầu. Màu nền luôn như nhau với cùng tên món.
class MenuThumb extends StatelessWidget {
  const MenuThumb(this.item, {super.key, this.size = 56});
  final MenuItem item;
  final double size;

  static const _colors = [(Z.lavender, Z.purple), (mint, green), (peach, orange), (blush, Z.coralDeep), (sky, Color(0xFF2F5FC0))];

  @override
  Widget build(BuildContext context) {
    if (item.photoUrl != null) return NetImage(item.photoUrl, w: size, h: size, r: 14);
    final (bg, fg) = _colors[stableIndex(item.name, _colors.length)];
    final icon = menuItemIcon(item.name);
    final name = item.name.trim();
    return Bx(
      w: size,
      h: size,
      r: 14,
      bg: bg,
      align: Alignment.center,
      child: icon != null ? Svg(icon, w: size * 0.46, h: size * 0.46, tint: fg) : T(name.isEmpty ? '?' : name.characters.first.toUpperCase(), size * 0.4, fg, w: bold),
    );
  }
}

const shopGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B3E73), Z.navy]);
