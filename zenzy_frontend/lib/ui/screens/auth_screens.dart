import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show TextInputType, showDatePicker;
import 'package:flutter/widgets.dart';

import '../../data/api.dart' show ApiException;
import '../../data/google_auth.dart';
import '../../data/models.dart';
import '../../data/session.dart';
import '../../platform/google_button.dart';
import '../components.dart';
import '../design/bottom_nav.dart' show AuthCard, OrDivider, TermsText;
import '../design/design.dart';
import '../design/splash_design.dart';
import '../i18n.dart';
import '../nav.dart';

final _usernameRule = RegExp(r'^[a-z0-9_.]{3,30}$');
bool validUsername(String u) => _usernameRule.hasMatch(u.trim().toLowerCase());
final _emailRule = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
bool validEmail(String e) => _emailRule.hasMatch(e.trim());

/// Sau mọi lần đăng nhập thành công: lưu phiên và mở bản đồ (UC-01 bước 5).
Future<void> finishLogin(AuthResponse r) async {
  await app.onAuthenticated(r);
  Nav.root(const MapRoute());
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});
  @override
  Widget build(BuildContext context) =>
      SplashScreen(onGetStarted: () => Nav.go(const RegisterRoute()), onLogin: () => Nav.go(const LoginRoute()));
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 32, bottom: 20),
        child: Col([
          Bx(
            w: 56,
            h: 56,
            r: 18,
            bg: Z.coral,
            shadow: zShadow(const Color(0x142F3C7E), 10, 10),
            align: Alignment.center,
            child: const Svg('s02/map_pin'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Col([
              T(title, 30, Z.navy, w: extraBold, align: TextAlign.center, maxLines: 2),
              const T('Connect with your local world in real time.', 15, Z.purple, align: TextAlign.center),
            ], gap: 8, cross: CrossAxisAlignment.center, fill: true),
          ),
        ], gap: 16, cross: CrossAxisAlignment.center, fill: true),
      );
}

/// "Continue with Google" (UC-01). Mở hộp chọn tài khoản Google, gửi ID token lên `POST /auth/google`;
/// lần đầu server trả PROFILE_REQUIRED thì sang màn chọn username + ngày sinh. Chưa có client ID thì nút báo lý do.
class _GoogleButton extends StatefulWidget {
  const _GoogleButton(this.onError);
  final ValueChanged<String?> onError;
  @override
  State<_GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<_GoogleButton> {
  bool busy = false;

  /// Web: nút do Google vẽ, kết quả đến qua stream; nút chỉ vẽ được sau khi khởi tạo xong.
  StreamSubscription<GoogleIdentity>? _webSub;
  bool _webReady = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && GoogleAuth.configured) {
      _webSub = GoogleAuth.instance.webSignIns().listen((g) => _run(() async => g));
      GoogleAuth.instance.prepareWeb().then((_) {
        if (mounted) setState(() => _webReady = true);
      }, onError: (Object e) => widget.onError(errorText(e)));
    }
  }

  @override
  void dispose() {
    _webSub?.cancel();
    super.dispose();
  }

  Future<void> _tap() => _run(GoogleAuth.instance.signIn);

  Future<void> _run(Future<GoogleIdentity?> Function() identity) async {
    if (busy) return;
    setState(() => busy = true);
    widget.onError(null);
    try {
      final g = await identity();
      if (g == null) return; // người dùng huỷ
      try {
        await finishLogin(await app.auth.google(g.idToken));
      } on ApiException catch (e) {
        if (e.code != 'PROFILE_REQUIRED') rethrow;
        Nav.go(GoogleProfileRoute(g.idToken, g.suggestedName));
      }
    } on GoogleAuthException catch (e) {
      widget.onError(e.notConfigured ? tr(e.message) : e.message);
    } catch (e) {
      widget.onError(errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb && _webReady) {
      return SizedBox(
        height: 56,
        child: Center(child: busy ? const T('Signing in…', 16, Z.navy, w: semiBold) : googleWebButton(width: 320)),
      );
    }
    return _card();
  }

  Widget _card() => AuthCard(
        center: true,
        gap: 12,
        onTap: _tap,
        children: [
          const Svg('reg/google', w: 20, h: 20),
          T(busy ? 'Signing in…' : 'Continue with Google', 16, Z.navy, w: semiBold),
        ],
      );
}

/// Khung cuộn chung của màn đăng nhập / đăng ký.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Screen(
        child: ImePadding(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Col([
              const StatusBarSpace(),
              _AuthHeader(title),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Col([...children, const TermsText(), const NavBarSpace(top: 16)], gap: 12, fill: true),
              ),
            ], fill: true),
          ),
        ),
      );
}

class _SwitchLink extends StatelessWidget {
  const _SwitchLink(this.lead, this.link, this.onTap);
  final String lead;
  final String link;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        pad: const EdgeInsets.symmetric(vertical: 12),
        onTap: onTap,
        child: T.rich([span(lead), span(link, color: Z.coral, w: semiBold, underline: true)], 14, Z.purple, align: TextAlign.center),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String username = '';
  String password = '';
  String? error;
  bool busy = false;

  Future<void> _login() async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      await finishLogin(await app.auth.login(username.toLowerCase(), password));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => error = _loginError(e));
      // Sai 20 lần: chỉ đặt lại mật khẩu mới mở khoá được, nên đưa thẳng sang màn quên mật khẩu.
      if (e.code == 'PASSWORD_RESET_REQUIRED') Nav.go(const ForgotPasswordRoute());
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold('Welcome to Zenzy', [
        _GoogleButton((m) => setState(() => error = m)),
        const OrDivider(),
        Field(username, (v) => setState(() => username = v.trim()), 'Username', icon: 'reg/user_round', maxLength: 30),
        Field(password, (v) => setState(() => password = v), 'Password', icon: 's02/lock', password: true, maxLength: 128),
        if (error != null) T(error!, 13, Z.coral, w: semiBold),
        gap(4),
        Bx(
          w: double.infinity,
          pad: const EdgeInsets.only(bottom: 4),
          align: Alignment.centerRight,
          onTap: () => Nav.go(const ForgotPasswordRoute()),
          child: const T('Forgot password?', 14, Z.coral, w: semiBold),
        ),
        PrimaryButton('Log In', _login, enabled: username.isNotEmpty && password.isNotEmpty, loading: busy),
        _SwitchLink('New to Zenzy? ', 'Create an account', () => Nav.replace(const RegisterRoute())),
      ]);
}

/// Thông báo cho lỗi đăng nhập; tài khoản bị khoá tạm thì nói rõ còn bao lâu.
String _loginError(ApiException e) {
  final wait = e.retryAfter;
  if (e.code != 'ACCOUNT_LOCKED' || wait == null) return errorText(e);
  return wait < 90
      ? tr('Too many wrong passwords. Try again in {n} seconds.').replaceFirst('{n}', '$wait')
      : tr('Too many wrong passwords. Try again in {n} minutes.').replaceFirst('{n}', '${(wait / 60).ceil()}');
}

/// Ô ngày sinh mở bộ chọn ngày của hệ thống; giá trị dạng "YYYY-MM-DD".
class DateOfBirthField extends StatelessWidget {
  const DateOfBirthField(this.value, this.onChanged, {super.key});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(value);
    final shown = d == null ? '' : '${_two(d.day)} / ${_two(d.month)} / ${d.year}';
    return Col([
      const T('Date of birth', 13, Z.navy, w: bold),
      AuthCard(
        gap: 10,
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: d ?? DateTime(now.year - 20, now.month, now.day),
            firstDate: DateTime(1900),
            lastDate: now,
          );
          if (picked != null) onChanged('${picked.year}-${_two(picked.month)}-${_two(picked.day)}');
        },
        children: [const Svg('reg/calendar_days'), T(shown.isEmpty ? 'DD / MM / YYYY' : shown, 15, shown.isEmpty ? Z.purple : Z.navy)],
      ),
    ], gap: 6, fill: true);
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  String username = '';
  String name = '';
  String email = '';
  String password = '';
  String dob = '';
  String? error;
  bool busy = false;

  Future<void> _register() async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      // Bước 1: server gửi mã 6 số tới email; tài khoản chỉ được tạo khi nhập đúng mã (VerifyEmailPage).
      final sent = await app.auth.register(username, password, dob, email.trim().toLowerCase());
      Nav.go(VerifyEmailRoute(sent, name.trim()));
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usernameError = username.isNotEmpty && !validUsername(username) ? tr('3–30 characters: letters, digits, _ or .') : null;
    final passwordError = password.isNotEmpty && password.length < 8 ? tr('Use at least 8 characters.') : null;
    final emailError = email.isNotEmpty && !validEmail(email) ? tr('Enter a valid email address.') : null;
    return _AuthScaffold('Create your account', [
      _GoogleButton((m) => setState(() => error = m)),
      const OrDivider(),
      Field(username, (v) => setState(() => username = v.trim().toLowerCase()), 'Username',
          icon: 'reg/user_round', maxLength: 30, error: usernameError, hint: tr('Friends find you by this name.')),
      Field(name, (v) => setState(() => name = v), 'Display name (optional)', icon: 'reg/user_round', maxLength: 50),
      Field(email, (v) => setState(() => email = v.trim()), 'Email', icon: 'reg/mail', keyboard: TextInputType.emailAddress, maxLength: 254,
          error: emailError, hint: tr('Used to reset your password if you forget it.')),
      Field(password, (v) => setState(() => password = v), 'Password',
          icon: 'reg/lock', password: true, maxLength: 128, error: passwordError, hint: tr('Use at least 8 characters.')),
      DateOfBirthField(dob, (v) => setState(() => dob = v)),
      if (error != null) T(error!, 13, Z.coral, w: semiBold),
      gap(4),
      PrimaryButton('Register', _register,
          enabled: validUsername(username) && validEmail(email) && password.length >= 8 && dob.isNotEmpty, loading: busy),
      _SwitchLink('Already have an account? ', 'Log In', () => Nav.replace(const LoginRoute())),
    ]);
  }
}

/// Đăng ký bước 2: nhập mã 6 số trong email để tạo tài khoản (`POST /auth/register/verify`).
/// Gửi lại mã được sau 60 giây (`POST /auth/register/resend`).
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key, required this.sent, required this.displayName});
  final SignupCodeSent sent;
  final String displayName;
  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  late SignupCodeSent sent = widget.sent;
  late String code = widget.sent.devCode ?? '';
  String? error;
  bool busy = false;
  int cooldown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    cooldown = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => cooldown--);
      if (cooldown <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      final r = await app.auth.verifySignup(sent.email, code);
      await app.onAuthenticated(r);
      if (widget.displayName.isNotEmpty) {
        try {
          app.me.value = await app.auth.updateProfile(displayName: widget.displayName);
        } catch (_) {}
      }
      Nav.root(const MapRoute());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => error = errorText(e));
      // Sai 5 lần: lần đăng ký bị huỷ, quay về màn đăng ký.
      if (e.code == 'SIGNUP_EXPIRED') Nav.back();
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _resend() async {
    if (cooldown > 0 || busy) return;
    setState(() => error = null);
    try {
      final r = await app.auth.resendSignupCode(sent.email);
      if (!mounted) return;
      setState(() {
        sent = r;
        code = r.devCode ?? '';
      });
      _startCooldown();
      toast(tr('New code sent.'));
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Screen(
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
                        .replaceFirst('{email}', sent.email)
                        .replaceFirst('{n}', '${sent.expiresIn ~/ 60}'),
                    14,
                    Z.secondary,
                    lh: 1.5,
                  ),
                  Field(code, (v) => setState(() => code = v.replaceAll(RegExp(r'\D'), '')), '6-digit code',
                      icon: 's02/lock', keyboard: TextInputType.number, maxLength: 6),
                  if (error != null) T(error!, 13, Z.coral, w: semiBold),
                  gap(4),
                  PrimaryButton('Create account', _verify, enabled: code.length == 6, loading: busy),
                  cooldown > 0
                      ? T(tr('Send again in {n}s').replaceFirst('{n}', '$cooldown'), 14, Z.secondary)
                      : _SwitchLink('Did not get the code? ', 'Send again', _resend),
                  const _SwitchLink('Wrong email? ', 'Go back', Nav.back),
                ], gap: 12, fill: true),
              ),
            ),
          ], fill: true, max: true),
        ),
      );
}

/// UC-01 bước 4: lần đầu đăng nhập Google, người dùng chọn username duy nhất và ngày sinh.
class GoogleProfilePage extends StatefulWidget {
  const GoogleProfilePage({super.key, required this.idToken, this.suggestedName});
  final String idToken;
  final String? suggestedName;
  @override
  State<GoogleProfilePage> createState() => _GoogleProfilePageState();
}

/// Lần đầu đăng nhập Google chỉ hỏi ngày sinh: server tự đặt username theo phần trước "@" của Gmail
/// và lấy tên hiển thị từ tài khoản Google.
class _GoogleProfilePageState extends State<GoogleProfilePage> {
  String dob = '';
  String? error;
  bool busy = false;

  @override
  Widget build(BuildContext context) => Screen(
        child: Col([
          const TopBar('Finish signing up', onBack: Nav.back),
          PageBody([
            const T('Enter your date of birth to finish. Your name and username are taken from your Google account.', 14, Z.secondary, lh: 1.5),
            DateOfBirthField(dob, (v) => setState(() => dob = v)),
            if (error != null) T(error!, 13, Z.coral, w: semiBold),
            PrimaryButton('Continue', () async {
              setState(() => busy = true);
              try {
                await finishLogin(await app.auth.google(widget.idToken, dob: dob));
              } catch (e) {
                if (mounted) setState(() => error = errorText(e));
              } finally {
                if (mounted) setState(() => busy = false);
              }
            }, enabled: dob.isNotEmpty, loading: busy),
          ]),
        ], fill: true, max: true),
      );
}

/// NFR-20: phụ huynh / người giám hộ đồng ý trước khi người dưới 16 tuổi bật chia sẻ vị trí.
class GuardianConsentPage extends StatefulWidget {
  const GuardianConsentPage({super.key});
  @override
  State<GuardianConsentPage> createState() => _GuardianConsentPageState();
}

class _GuardianConsentPageState extends State<GuardianConsentPage> {
  bool confirmed = false;

  @override
  Widget build(BuildContext context) => Screen(
        child: Col([
          const TopBar('Parent or guardian consent', onBack: Nav.back),
          PageBody([
            const ZCard([
              T('Because you are under 16, a parent or guardian must agree before you share your location with friends.', 14, Z.navy, lh: 1.5),
              T('Location is only shared with the friends you choose, never stored as history, and you can stop at any time with Ghost Mode.',
                  13, Z.secondary, lh: 1.5),
            ]),
            Bx(
              onTap: () => setState(() => confirmed = !confirmed),
              child: Rw([
                Toggle(confirmed, 'I am the parent or guardian and I agree', (v) => setState(() => confirmed = v)),
                const Expanded(child: T('I am the parent or guardian and I agree', 14, Z.navy, w: semiBold)),
              ], gap: 10, fill: true),
            ),
            PrimaryButton('Confirm consent', () async {
              try {
                await app.auth.guardianConsent(true);
                await app.refreshMe();
                toast(tr('Consent recorded. You can now share your location.'));
                Nav.back();
              } catch (e) {
                toast(errorText(e));
              }
            }, enabled: confirmed),
          ]),
        ], fill: true, max: true),
      );
}

/// Quên mật khẩu: bước 1 nhập username/email để nhận mã 6 số qua email, bước 2 nhập mã và mật khẩu mới
/// (không cần mật khẩu cũ). `POST /auth/password/forgot` rồi `POST /auth/password/reset`.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  String login = '', code = '', password = '', confirm = '';
  ResetCodeSent? sent;
  String? error;
  bool busy = false;

  Future<void> _run(Future<void> Function() body) async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      await body();
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
        final r = await app.auth.forgotPassword(login.trim().toLowerCase());
        if (!mounted) return;
        setState(() {
          sent = r;
          code = r.devCode ?? '';
        });
      });

  Future<void> _reset() => _run(() async {
        await app.auth.resetPassword(login.trim().toLowerCase(), code, password);
        toast(tr('Password changed. Log in with your new password.'));
        Nav.root(const LoginRoute());
      });

  @override
  Widget build(BuildContext context) {
    final s = sent;
    final passwordError = password.isNotEmpty && password.length < 8 ? tr('Use at least 8 characters.') : null;
    final confirmError = confirm.isNotEmpty && confirm != password ? tr('Passwords do not match.') : null;
    return Screen(
      child: ImePadding(
        child: Col([
          const TopBar('Reset password', onBack: Nav.back),
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: s == null
                  ? Col([
                      const T('Enter your username or email. We will send a 6-digit code to the email linked to your account.', 14, Z.secondary, lh: 1.5),
                      Field(login, (v) => setState(() => login = v.trim()), 'Username or email', icon: 'reg/user_round', keyboard: TextInputType.emailAddress, maxLength: 254),
                      if (error != null) T(error!, 13, Z.coral, w: semiBold),
                      gap(4),
                      PrimaryButton('Send code', _sendCode, enabled: login.isNotEmpty, loading: busy),
                    ], gap: 12, fill: true)
                  : Col([
                      T(tr('If this account has an email, we sent a 6-digit code to it. It expires in {n} minutes.').replaceFirst('{n}', '${s.expiresIn ~/ 60}'), 14, Z.secondary, lh: 1.5),
                      Field(code, (v) => setState(() => code = v.replaceAll(RegExp(r'\D'), '')), '6-digit code', icon: 's02/lock', keyboard: TextInputType.number, maxLength: 6),
                      Field(password, (v) => setState(() => password = v), 'New password', icon: 'reg/lock', password: true, maxLength: 128, error: passwordError),
                      Field(confirm, (v) => setState(() => confirm = v), 'Confirm new password', icon: 'reg/lock', password: true, maxLength: 128, error: confirmError),
                      if (error != null) T(error!, 13, Z.coral, w: semiBold),
                      gap(4),
                      PrimaryButton('Change password', _reset,
                          enabled: code.length == 6 && password.length >= 8 && confirm == password, loading: busy),
                      _SwitchLink('Did not get the code? ', 'Send again', busy ? () {} : _sendCode),
                    ], gap: 12, fill: true),
            ),
          ),
        ], fill: true, max: true),
      ),
    );
  }
}
