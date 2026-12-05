import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart' show OrDivider;
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../viewmodel/google_sign_in_view_model.dart';
import '../viewmodel/register_view_model.dart';
import '../viewmodel/verify_email_view_model.dart';
import 'widgets/auth_widgets.dart';

/// Đăng ký bước 1 (UC-01). Chỉ vẽ form; dữ liệu nhập và kiểm tra hợp lệ nằm ở [RegisterViewModel].
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  late final vm = RegisterViewModel(app.auth);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final sent = await vm.submit();
    if (sent != null) Nav.go(VerifyEmailRoute(sent, vm.displayName.trim()));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => AuthScaffold('Create your account', [
          GoogleButton(vm.showError),
          const OrDivider(),
          Field(vm.username, vm.setUsername, 'Username',
              icon: 'reg/user_round',
              maxLength: 30,
              error: vm.showUsernameError
                  ? tr('3–30 characters: letters, digits, _ or .')
                  : vm.usernameTaken
                      ? tr('This username is already taken. Pick another one.')
                      : null,
              hint: vm.usernameFree == true ? tr('This username is available.') : tr('Friends find you by this name.')),
          if (vm.usernameTaken && vm.suggestions.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in vm.suggestions)
                Bx(
                  minH: 36,
                  r: 18,
                  bg: Z.lavender,
                  pad: const EdgeInsets.symmetric(horizontal: 14),
                  align: Alignment.center,
                  onTap: () => vm.pickSuggestion(s),
                  child: T(s, 13, Z.purple, w: semiBold),
                ),
            ]),
          Field(vm.displayName, vm.setDisplayName, 'Display name (optional)', icon: 'reg/user_round', maxLength: 50),
          Field(vm.email, vm.setEmail, 'Email',
              icon: 'reg/mail',
              keyboard: TextInputType.emailAddress,
              maxLength: 254,
              error: vm.showEmailError ? tr('Enter a valid email address.') : null,
              hint: tr('Used to reset your password if you forget it.')),
          Field(vm.password, vm.setPassword, 'Password',
              icon: 'reg/lock',
              password: true,
              maxLength: 128,
              error: vm.showPasswordError ? tr('Use at least 8 characters.') : null,
              hint: tr('Use at least 8 characters.')),
          DateOfBirthField(vm.dateOfBirth, vm.setDateOfBirth),
          if (vm.error != null) AuthError(vm.error),
          gap(4),
          PrimaryButton('Register', _register, enabled: vm.canSubmit, loading: vm.busy),
          SwitchLink('Already have an account? ', 'Log In', () => Nav.replace(const LoginRoute())),
        ]),
      );
}

/// Đăng ký bước 2: nhập mã 6 số trong email để tạo tài khoản. Trạng thái nằm ở [VerifyEmailViewModel].
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key, required this.sent, required this.displayName});
  final SignupCodeSent sent;
  final String displayName;
  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  late final vm = VerifyEmailViewModel(app.auth, app, sent: widget.sent, displayName: widget.displayName);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    switch (await vm.verify()) {
      case VerifyOutcome.success:
        Nav.root(const InterestsRoute(onboarding: true));
      case VerifyOutcome.signupExpired:
        // Sai 5 lần: lần đăng ký bị huỷ, quay về màn đăng ký.
        Nav.back();
      case VerifyOutcome.failed:
        break;
    }
  }

  Future<void> _resend() async {
    if (await vm.resend()) toast(tr('New code sent.'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: ImePadding(
            child: Col([
              const TopBar('Verify your email', onBack: Nav.back),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Col([
                    T(
                      tr('We sent a 6-digit code to {email}. Enter it to finish creating your account. The code expires in {n} minutes.')
                          .replaceFirst('{email}', vm.sent.email)
                          .replaceFirst('{n}', '${vm.sent.expiresIn ~/ 60}'),
                      14,
                      Z.secondary,
                      lh: 1.5,
                    ),
                    Field(vm.code, vm.setCode, '6-digit code', icon: 's02/lock', keyboard: TextInputType.number, maxLength: 6),
                    if (vm.error != null) AuthError(vm.error),
                    gap(4),
                    PrimaryButton('Create account', _verify, enabled: vm.canSubmit, loading: vm.busy),
                    vm.cooldown > 0
                        ? T(tr('Send again in {n}s').replaceFirst('{n}', '${vm.cooldown}'), 14, Z.secondary)
                        : SwitchLink('Did not get the code? ', 'Send again', _resend),
                    const SwitchLink('Wrong email? ', 'Go back', Nav.back),
                  ], gap: 12, fill: true),
                ),
              ),
            ], fill: true, max: true),
          ),
        ),
      );
}

/// UC-01 bước 4: lần đầu đăng nhập Google, người dùng nhập ngày sinh. Trạng thái nằm ở
/// [GoogleProfileViewModel].
class GoogleProfilePage extends StatefulWidget {
  const GoogleProfilePage({super.key, required this.idToken, this.suggestedName});
  final String idToken;
  final String? suggestedName;
  @override
  State<GoogleProfilePage> createState() => _GoogleProfilePageState();
}

class _GoogleProfilePageState extends State<GoogleProfilePage> {
  late final vm = GoogleProfileViewModel(app.auth, app, widget.idToken);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (await vm.submit()) Nav.root(const InterestsRoute(onboarding: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Finish signing up', onBack: Nav.back),
            PageBody([
              const T('Enter your date of birth to finish. Your name and username are taken from your Google account.', 14, Z.secondary, lh: 1.5),
              DateOfBirthField(vm.dateOfBirth, vm.setDateOfBirth),
              if (vm.error != null) AuthError(vm.error),
              PrimaryButton('Continue', _submit, enabled: vm.canSubmit, loading: vm.busy),
            ]),
          ], fill: true, max: true),
        ),
      );
}
