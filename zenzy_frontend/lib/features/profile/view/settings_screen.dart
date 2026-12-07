import 'package:flutter/widgets.dart';

import '../../../core/config/env.dart';
import '../../../data/google_auth.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../viewmodel/account_view_models.dart';

/// Cài đặt: ngôn ngữ, quyền riêng tư, thông báo, mật khẩu, đăng xuất, xoá tài khoản. Chỉ vẽ giao diện và
/// các hộp xác nhận; thao tác nằm ở [SettingsViewModel].
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final vm = SettingsViewModel(app.auth, app, googleSignOut: GoogleAuth.instance.signOut);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    if (await showConfirm(tr('Log out?'), tr('You can log back in any time.'), tr('Log out'), danger: false)) {
      await vm.logout();
      Nav.root(const LoginRoute());
    }
  }

  Future<void> _delete() async {
    var password = '';
    final google = vm.reauthWithGoogle;
    final ok = await showConfirm(
      tr('Delete your account?'),
      tr("Your profile, posts, events, shops, messages and photos are permanently deleted. This can't be undone."),
      tr('Delete'),
      content: google
          ? const T('Google account: you will be asked to sign in with Google again to confirm.', 12, Z.secondary)
          : Field('', (v) => password = v, 'Enter your password to confirm', password: true),
    );
    if (!ok) return;
    String? idToken;
    if (google) {
      try {
        final g = await GoogleAuth.instance.signIn();
        if (g == null) return;
        idToken = g.idToken;
      } on GoogleAuthException catch (e) {
        toast(e.notConfigured ? tr(e.message) : e.message);
        return;
      }
    }
    if (await vm.deleteAccount(password: password, idToken: idToken)) {
      Nav.root(const SplashRoute());
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([vm, I18n.instance]),
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Settings', onBack: Nav.back),
            PageBody([
              const T('Account', 13, Z.secondary, w: bold),
              ZCard([
                SettingRow(tr('Edit Profile'), icon: 's11/pencil', onTap: () => Nav.go(const EditProfileRoute())),
                const ZDivider(),
                SettingRow(tr('My interests'),
                    subtitle: tr('Used by the map filter "Match my interests"'), icon: 's08/star', onTap: () => Nav.go(const InterestsRoute())),
                const ZDivider(),
                if (vm.canChangePassword) ...[
                  SettingRow(tr('Change password'), icon: 's02/lock', onTap: () => Nav.go(const ChangePasswordRoute())),
                  const ZDivider(),
                ],
                SettingRow(tr('Friends and requests'), icon: 's03/users', onTap: () => Nav.go(const FriendsRoute(0))),
                const ZDivider(),
                SettingRow(tr('Blocked users'), icon: 's05/eye_off', onTap: () => Nav.go(const BlocksRoute())),
              ], pad: 4, gap: 0),
              const T('Privacy and notifications', 13, Z.secondary, w: bold),
              ZCard([
                SettingRow(tr('Location Privacy'),
                    subtitle: tr('Ghost Mode, who can see you, time limit'), icon: 's07/shield_check', onTap: () => Nav.go(const PrivacyRoute())),
                const ZDivider(),
                SettingRow(tr('Notification settings'), icon: 's10/bell', onTap: () => Nav.go(const NotificationSettingsRoute())),
              ], pad: 4, gap: 0),
              const T('Language', 13, Z.secondary, w: bold),
              Segmented(const ['English (EN)', 'Tiếng Việt'], I18n.instance.vietnamese ? 1 : 0, (i) => I18n.instance.set(i == 1)),
              gap(4),
              SecondaryButton(tr('Log out'), _logout),
              SecondaryButton(tr('Delete account'), _delete, color: Z.coral),
              const SizedBox(width: double.infinity, child: T('Zenzy $appVersion', 12, Z.secondary)),
            ]),
          ], fill: true, max: true),
        ),
      );
}
