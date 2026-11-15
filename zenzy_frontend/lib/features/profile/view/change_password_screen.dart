import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../viewmodel/account_view_models.dart';

/// Đổi mật khẩu. Chỉ vẽ form; dữ liệu nhập và việc đổi nằm ở [ChangePasswordViewModel].
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  late final vm = ChangePasswordViewModel(app.auth);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!await vm.submit()) return;
    toast(tr('Password changed'));
    Nav.back();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: Col([
            const TopBar('Change password', onBack: Nav.back),
            PageBody([
              Field(vm.current, vm.setCurrent, 'Current password', label: tr('Current password'), password: true),
              Field(vm.next, vm.setNext, 'New password',
                  label: tr('New password'), password: true, error: vm.showNextError ? tr('Use at least 8 characters.') : null),
              if (vm.error != null) T(errorText(vm.error!), 13, Z.coral, w: semiBold),
              PrimaryButton(tr('Save'), _save, enabled: vm.canSubmit, loading: vm.busy),
            ]),
          ], fill: true, max: true),
        ),
      );
}
