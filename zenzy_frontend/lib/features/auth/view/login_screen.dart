import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart' show OrDivider;
import '../../../ui/design/design.dart';
import '../../../ui/design/splash_design.dart';
import '../../../ui/nav.dart';
import '../viewmodel/login_view_model.dart';
import 'widgets/auth_widgets.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});
  @override
  Widget build(BuildContext context) =>
      SplashScreen(onGetStarted: () => Nav.go(const RegisterRoute()), onLogin: () => Nav.go(const LoginRoute()));
}

/// Đăng nhập (UC-01). Chỉ vẽ form; dữ liệu nhập và việc đăng nhập nằm ở [LoginViewModel].
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final vm = LoginViewModel(app.auth, app);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    switch (await vm.submit()) {
      case LoginOutcome.success:
        Nav.root(const MapRoute());
      case LoginOutcome.passwordResetRequired:
        // Sai 20 lần: chỉ đặt lại mật khẩu mới mở khoá được, nên đưa thẳng sang màn quên mật khẩu.
        Nav.go(const ForgotPasswordRoute());
      case LoginOutcome.failed:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => AuthScaffold('Welcome to Zenzy', [
          GoogleButton(vm.showError),
          const OrDivider(),
          Field(vm.username, vm.setUsername, 'Username', icon: 'reg/user_round', maxLength: 30),
          Field(vm.password, vm.setPassword, 'Password', icon: 's02/lock', password: true, maxLength: 128),
          if (vm.error != null) AuthError(vm.error),
          gap(4),
          Bx(
            w: double.infinity,
            pad: const EdgeInsets.only(bottom: 4),
            align: Alignment.centerRight,
            onTap: () => Nav.go(const ForgotPasswordRoute()),
            child: const T('Forgot password?', 14, Z.coral, w: semiBold),
          ),
          PrimaryButton('Log In', _login, enabled: vm.canSubmit, loading: vm.busy),
          SwitchLink('New to Zenzy? ', 'Create an account', () => Nav.replace(const RegisterRoute())),
        ]),
      );
}
