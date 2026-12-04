import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/session.dart';
import '../../../platform/notify_permission.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';

const _promptedKey = 'notify_prompted';

/// Hỏi quyền thông báo đúng lúc (spec 3.2: sau yêu cầu tham gia sự kiện hoặc lời mời kết bạn đầu tiên,
/// không hỏi lúc mở app). Trước hộp thoại của hệ điều hành là một bảng giải thích vì sao cần quyền.
///
/// Không [force]: chỉ hỏi một lần. [force] (nút trong Cài đặt thông báo): hỏi lại, hoặc chỉ đường vào
/// Cài đặt của máy nếu quyền đã bị từ chối.
Future<void> askNotificationPermission({bool force = false}) async {
  final p = await app.push.permission();
  if (p == NotifyPermission.unsupported) return;
  if (p == NotifyPermission.granted) {
    await app.startPush();
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  if (!force && (prefs.getBool(_promptedKey) ?? false)) return;
  await prefs.setBool(_promptedKey, true);

  if (p == NotifyPermission.denied) {
    if (!force) return;
    final open = await showConfirm(
      'Notifications are off',
      tr('Turn on notifications for Zenzy in your phone settings (or the lock icon next to the address on the web).'),
      'Open settings',
      danger: false,
    );
    if (open) await app.push.openSettings();
    return;
  }

  final allow = await showSheet<bool>((context, _) => Col([
        const Center(child: Bx(w: 56, h: 56, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg('s10/bell', w: 26, h: 26, tint: Z.coral))),
        const T('Turn on notifications?', 20, Z.navy, w: extraBold, align: TextAlign.center),
        const T('Zenzy tells you about join requests, friend requests, messages and moderation results, even when the app is closed. '
            'You choose which types in Notification settings.', 14, Z.secondary, lh: 1.45, align: TextAlign.center),
        PrimaryButton('Allow notifications', () => Navigator.of(context).pop(true)),
        SecondaryButton('Not now', () => Navigator.of(context).pop(false)),
      ], gap: 14, fill: true));
  if (allow != true) return;
  final ok = await app.push.request();
  if (ok) await app.startPush();
  toast(tr(ok ? 'Notifications are on' : 'Notifications stay off. You can turn them on in Notification settings.'));
}

/// Thẻ trạng thái quyền thông báo của máy. [hideWhenAllowed]: ở danh sách thông báo chỉ hiện khi chưa
/// bật; ở Cài đặt thông báo luôn hiện kèm trạng thái.
class NotificationPermissionCard extends StatefulWidget {
  const NotificationPermissionCard({super.key, this.hideWhenAllowed = false});
  final bool hideWhenAllowed;
  @override
  State<NotificationPermissionCard> createState() => _NotificationPermissionCardState();
}

class _NotificationPermissionCardState extends State<NotificationPermissionCard> {
  NotifyPermission? _p;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await app.push.permission();
    if (mounted) setState(() => _p = p);
  }

  Future<void> _turnOn() async {
    await askNotificationPermission(force: true);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null || p == NotifyPermission.unsupported) return const SizedBox.shrink();
    final on = p == NotifyPermission.granted;
    if (on && widget.hideWhenAllowed) return const SizedBox.shrink();
    return Bx(
      w: double.infinity,
      r: 16,
      bg: on ? Z.white : Z.lavender,
      border: Z.line,
      pad: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Rw([
        const Svg('s10/bell', w: 20, h: 20, tint: Z.coral),
        Expanded(
          child: Col([
            const T('Phone notifications', 14, Z.navy, w: bold),
            T(on ? 'Allowed. New alerts pop up even when Zenzy is in the background.' : 'Off. You only see alerts while Zenzy is open.', 12,
                Z.secondary, lh: 1.35),
          ], gap: 2),
        ),
        if (!on) Pill(tr('Turn on'), _turnOn),
      ], gap: 10, fill: true),
    );
  }
}
