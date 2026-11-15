import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../viewmodel/forgot_password_view_model.dart';
import 'widgets/auth_widgets.dart';

/// Quên mật khẩu: bước 1 nhập username/email để nhận mã 6 số, bước 2 nhập mã và mật khẩu mới.
/// Chỉ vẽ form; trạng thái nằm ở [ForgotPasswordViewModel].
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final vm = ForgotPasswordViewModel(app.auth);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (!await vm.reset()) return;
    toast(tr('Password changed. Log in with your new password.'));
    Nav.root(const LoginRoute());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: ImePadding(
            child: Col([
              const TopBar('Reset password', onBack: Nav.back),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: vm.sent == null ? _askLogin() : _askCode(),
                ),
              ),
            ], fill: true, max: true),
          ),
        ),
      );

  Widget _askLogin() => Col([
        const T('Enter your username or email. We will send a 6-digit code to the email linked to your account.', 14, Z.secondary, lh: 1.5),
        Field(vm.login, vm.setLogin, 'Username or email', icon: 'reg/user_round', keyboard: TextInputType.emailAddress, maxLength: 254),
        if (vm.error != null) AuthError(vm.error),
        gap(4),
        PrimaryButton('Send code', vm.sendCode, enabled: vm.canSendCode, loading: vm.busy),
      ], gap: 12, fill: true);

  Widget _askCode() => Col([
        T(
            tr('If this account has an email, we sent a 6-digit code to it. It expires in {n} minutes.')
                .replaceFirst('{n}', '${vm.sent!.expiresIn ~/ 60}'),
            14,
            Z.secondary,
            lh: 1.5),
        Field(vm.code, vm.setCode, '6-digit code', icon: 's02/lock', keyboard: TextInputType.number, maxLength: 6),
        Field(vm.password, vm.setPassword, 'New password',
            icon: 'reg/lock', password: true, maxLength: 128, error: vm.showPasswordError ? tr('Use at least 8 characters.') : null),
        Field(vm.confirm, vm.setConfirm, 'Confirm new password',
            icon: 'reg/lock', password: true, maxLength: 128, error: vm.showConfirmError ? tr('Passwords do not match.') : null),
        if (vm.error != null) AuthError(vm.error),
        gap(4),
        PrimaryButton('Change password', _reset, enabled: vm.canReset, loading: vm.busy),
        SwitchLink('Did not get the code? ', 'Send again', vm.sendCode),
      ], gap: 12, fill: true);
}
