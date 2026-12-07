import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../viewmodel/account_view_models.dart';

/// UC-02: sửa tên hiển thị, ảnh đại diện và giới thiệu; email chỉ để xem (đã khoá). Chỉ vẽ form, mở thư viện ảnh và hộp xác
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

  Future<void> _save() async {
    if (await vm.save()) {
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
                  SizedBox(width: double.infinity, child: T('${vm.bio.length}/${EditProfileViewModel.maxBio}', 12, Z.secondary)),
                  Field(vm.email, (_) {},
                      'Email',
                      label: tr('Email'),
                      readOnly: true,
                      maxLength: 254,
                      hint: tr('Email cannot be changed. It is used to reset your password.')),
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
