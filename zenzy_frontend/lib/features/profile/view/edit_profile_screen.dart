import 'package:flutter/widgets.dart';

import '../../../data/google_auth.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../viewmodel/account_view_models.dart';

/// UC-02: sửa tên hiển thị, ảnh đại diện, giới thiệu và email. Chỉ vẽ form, mở thư viện ảnh và hộp xác
/// nhận; dữ liệu nhập và việc lưu nằm ở [EditProfileViewModel].
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final vm = EditProfileViewModel(app.auth, app);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  /// Đổi email cần xác nhận lại (mật khẩu, hoặc đăng nhập Google lại với tài khoản chỉ dùng Google), vì
  /// email nhận mã quên mật khẩu. Trả về (mật khẩu, id token) hoặc null nếu huỷ.
  Future<(String?, String?)?> _confirmEmailChange() async {
    var password = '';
    final google = vm.reauthWithGoogle;
    final ok = await showConfirm(
      tr('Confirm email change'),
      tr('Your email receives password reset codes, so changing it needs confirmation.'),
      tr('Confirm'),
      danger: false,
      content: google
          ? const T('Google account: you will be asked to sign in with Google again to confirm.', 12, Z.secondary)
          : Field('', (v) => password = v, 'Enter your password to confirm', password: true),
    );
    if (!ok) return null;
    if (!google) return password.isEmpty ? null : (password, null);
    try {
      final g = await GoogleAuth.instance.signIn();
      return g == null ? null : (null, g.idToken);
    } on GoogleAuthException catch (e) {
      toast(e.notConfigured ? tr(e.message) : e.message);
      return null;
    }
  }

  Future<void> _save() async {
    String? password, idToken;
    if (vm.emailChanged) {
      final reauth = await _confirmEmailChange();
      if (reauth == null) return;
      (password, idToken) = reauth;
    }
    if (await vm.save(password: password, idToken: idToken)) {
      toast(tr('Profile saved'));
      Nav.back();
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  Future<void> _pickAvatar() async {
    vm.startUpload();
    vm.finishUpload(await pickAndUpload('AVATAR'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: ImePadding(
            child: Col([
              const TopBar('Edit Profile', onBack: Nav.back),
              Scroll(
                pad: const EdgeInsets.all(20),
                child: Col([
                  Bx(
                    onTap: _pickAvatar,
                    child: SizedBox(
                      width: 100,
                      height: 100,
                      child: Stack(children: [
                        Avatar(vm.preview, 100),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Bx(
                            w: 34,
                            h: 34,
                            circle: true,
                            bg: Z.coral,
                            border: Z.white,
                            bw: 2,
                            align: Alignment.center,
                            child: Svg(vm.uploading ? 's04/loader_circle' : 'cshop/camera', w: 16, h: 16, tint: Z.white),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  if (vm.avatarUrl != null)
                    Bx(minH: 40, align: Alignment.center, onTap: vm.removeAvatar, child: const T('Remove photo', 12, Z.coral, w: semiBold)),
                  Field(vm.name, vm.setName, 'Display name', label: tr('Display name'), maxLength: 50),
                  Field(vm.bio, vm.setBio, 'A few words about you', label: tr('Bio'), singleLine: false, minHeight: 90, maxLength: EditProfileViewModel.maxBio),
                  SizedBox(width: double.infinity, child: T('${vm.bio.length}/${EditProfileViewModel.maxBio}', 11, Z.secondary)),
                  Field(vm.email, vm.setEmail, 'Email',
                      label: tr('Email'),
                      keyboard: TextInputType.emailAddress,
                      maxLength: 254,
                      error: vm.showEmailError ? tr('Enter a valid email address.') : null,
                      hint: tr('Used to reset your password if you forget it.')),
                ], gap: 16, cross: CrossAxisAlignment.center, fill: true),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Col([
                  PrimaryButton(tr('Save'), _save, enabled: vm.canSave, loading: vm.busy),
                  const NavBarSpace(),
                ], fill: true),
              ),
            ], fill: true, max: true),
          ),
        ),
      );
}
