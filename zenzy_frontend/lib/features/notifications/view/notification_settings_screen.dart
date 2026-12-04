import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/notification_settings_view_model.dart';
import 'notification_permission.dart';

/// Nhãn của từng mục trong `notificationTypes`.
const _labels = [
  'Friend requests',
  'Accepted friend requests',
  'Join requests to my events',
  'Answers to my join requests',
  'Event changes and cancellations',
  'Chat messages',
  'Shop review results',
  'Moderation results',
  'Account notices',
];

/// Bật/tắt thông báo đẩy theo loại (UC-22). Chỉ vẽ giao diện; cài đặt nằm ở
/// [NotificationSettingsViewModel].
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});
  @override
  State<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  late final vm = NotificationSettingsViewModel(app.notifications);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _set(String type, bool on) async {
    if (!await vm.setOn(type, on) && vm.error != null) toast(errorText(vm.error!));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Notification settings', onBack: Nav.back),
            ...switch (vm.state) {
              Loading() => [const SkeletonList()],
              Failed(:final error) => [ErrorState(errorText(error), vm.reload)],
              Ready() => [
                  PageBody([
                    const NotificationPermissionCard(),
                    const T('Turn off a type to stop push notifications for it. The list in the app still updates.', 12, Z.secondary, lh: 1.4),
                    ZCard([
                      for (final (i, type) in notificationTypes.indexed) ...[
                        if (i > 0) const ZDivider(),
                        SettingRow(tr(_labels[i]), trailing: Toggle(vm.isOn(type), _labels[i], (on) => _set(type, on))),
                      ],
                    ], pad: 4, gap: 0),
                  ]),
                ],
            },
          ], fill: true, max: true),
        ),
      );
}
