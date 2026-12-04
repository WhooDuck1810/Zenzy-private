import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../viewmodel/notification_alerts.dart';
import 'notification_style.dart';

/// Banner đang hiện (null = không có). Đặt trong [NotificationBannerHost], tức là phía trên Navigator, nên
/// chuyển màn hình (kể cả khi bấm vào chính banner) không làm banner dựng lại hay bị che.
final _current = ValueNotifier<_Request?>(null);
var _seq = 0;

class _Request {
  _Request(this.alert, this.onTap) : id = ++_seq;
  final int id;
  final Alert alert;
  final VoidCallback onTap;
}

/// Banner gọn trượt xuống ở đầu màn hình khi có thông báo mới lúc đang dùng app (UC-22): biểu tượng,
/// tiêu đề và một dòng nội dung rút gọn. Bấm để mở, vuốt lên để ẩn, tự ẩn sau 4 giây. Banner mới thay
/// banner cũ.
void showNotificationBanner(Alert alert, {required VoidCallback onTap}) => _current.value = _Request(alert, onTap);

/// Lớp chứa banner, bọc quanh Navigator trong `MaterialApp.builder`.
class NotificationBannerHost extends StatelessWidget {
  const NotificationBannerHost({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(children: [
        child,
        ValueListenableBuilder<_Request?>(
          valueListenable: _current,
          builder: (context, r, _) => r == null
              ? const SizedBox.shrink()
              : _Banner(
                  r.alert,
                  key: ValueKey(r.id),
                  onTap: r.onTap,
                  onGone: () {
                    if (_current.value?.id == r.id) _current.value = null;
                  },
                ),
        ),
      ]);
}

class _Banner extends StatefulWidget {
  const _Banner(this.alert, {super.key, required this.onTap, required this.onGone});
  final Alert alert;
  final VoidCallback onTap;
  final VoidCallback onGone;
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _anim.forward();
    _timer = Timer(const Duration(seconds: 4), _close);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _timer?.cancel();
    await _anim.reverse();
    widget.onGone();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alert;
    final (icon, bg) = notificationIcon(a.type);
    final title = a.sender ?? tr(notificationTitle(a.type));
    return Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.paddingOf(context).top + 8,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, -1.4), end: Offset.zero)
            .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn)),
        child: FadeTransition(
          opacity: _anim,
          child: GestureDetector(
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < 0) _close();
            },
            child: Semantics(
              liveRegion: true,
              label: '$title. ${a.body}',
              child: Bx(
                w: double.infinity,
                minH: 56,
                r: 18,
                bg: Z.white,
                border: Z.line,
                shadow: zShadow(alpha(Z.navy, 0.16), 18, 6),
                pad: const EdgeInsets.fromLTRB(10, 9, 14, 9),
                onTap: () {
                  _close();
                  widget.onTap();
                },
                child: Rw([
                  Bx(w: 36, h: 36, circle: true, bg: bg, align: Alignment.center, child: Svg(icon, w: 18, h: 18, tint: notificationTint(a.type))),
                  Expanded(
                    child: Col([
                      T(a.sender ?? notificationTitle(a.type), 13, Z.navy, w: bold, maxLines: 1),
                      T(a.body, 12, Z.secondary, lh: 1.3, maxLines: 1),
                    ], gap: 2),
                  ),
                ], gap: 10, fill: true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
