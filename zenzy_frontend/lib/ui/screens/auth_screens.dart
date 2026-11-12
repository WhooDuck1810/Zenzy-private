import 'package:flutter/material.dart' show showDatePicker;
import 'package:flutter/widgets.dart';

import '../../data/models.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/bottom_nav.dart' show AuthCard, OrDivider, TermsText;
import '../design/design.dart';
import '../design/splash_design.dart';
import '../i18n.dart';
import '../nav.dart';

final _usernameRule = RegExp(r'^[a-z0-9_.]{3,30}$');
bool validUsername(String u) => _usernameRule.hasMatch(u.trim().toLowerCase());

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

/// "Continue with Google". Bản build này chưa cấu hình Google Sign-In (cần Web OAuth client ID), nên nút
/// báo lý do, giống app Kotlin khi chưa có client ID.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton(this.onError);
  final ValueChanged<String> onError;
  @override
  Widget build(BuildContext context) => AuthCard(
        center: true,
        gap: 12,
        onTap: () => onError(tr('Google sign-in is not configured for this build yet.')),
        children: const [Svg('reg/google', w: 20, h: 20), T('Continue with Google', 16, Z.navy, w: semiBold)],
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
        PrimaryButton('Log In', _login, enabled: username.isNotEmpty && password.isNotEmpty, loading: busy),
        _SwitchLink('New to Zenzy? ', 'Create an account', () => Nav.replace(const RegisterRoute())),
      ]);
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
      final r = await app.auth.register(username, password, dob);
      await app.onAuthenticated(r);
      if (name.trim().isNotEmpty) {
        try {
          app.me.value = await app.auth.updateProfile(displayName: name.trim());
        } catch (_) {}
      }
      Nav.root(const MapRoute());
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
    return _AuthScaffold('Create your account', [
      _GoogleButton((m) => setState(() => error = m)),
      const OrDivider(),
      Field(username, (v) => setState(() => username = v.trim().toLowerCase()), 'Username',
          icon: 'reg/user_round', maxLength: 30, error: usernameError, hint: tr('Friends find you by this name.')),
      Field(name, (v) => setState(() => name = v), 'Display name (optional)', icon: 'reg/user_round', maxLength: 50),
      Field(password, (v) => setState(() => password = v), 'Password',
          icon: 'reg/lock', password: true, maxLength: 128, error: passwordError, hint: tr('Use at least 8 characters.')),
      DateOfBirthField(dob, (v) => setState(() => dob = v)),
      if (error != null) T(error!, 13, Z.coral, w: semiBold),
      gap(4),
      PrimaryButton('Register', _register, enabled: validUsername(username) && password.length >= 8 && dob.isNotEmpty, loading: busy),
      _SwitchLink('Already have an account? ', 'Log In', () => Nav.replace(const LoginRoute())),
    ]);
  }
}

/// UC-01 bước 4: lần đầu đăng nhập Google, người dùng chọn username duy nhất và ngày sinh.
class GoogleProfilePage extends StatefulWidget {
  const GoogleProfilePage({super.key, required this.idToken, this.suggestedName});
  final String idToken;
  final String? suggestedName;
  @override
  State<GoogleProfilePage> createState() => _GoogleProfilePageState();
}

class _GoogleProfilePageState extends State<GoogleProfilePage> {
  late String username = (widget.suggestedName ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9_.]'), '');
  String dob = '';
  String? error;
  bool busy = false;

  @override
  Widget build(BuildContext context) => Screen(
        child: Col([
          const TopBar('Finish signing up', onBack: Nav.back),
          PageBody([
            const T('Choose a username and enter your date of birth. You only do this once.', 14, Z.secondary, lh: 1.5),
            Field(username, (v) => setState(() => username = v.trim().toLowerCase()), 'Username',
                icon: 'reg/user_round',
                maxLength: 30,
                error: username.isNotEmpty && !validUsername(username) ? tr('3–30 characters: letters, digits, _ or .') : null),
            DateOfBirthField(dob, (v) => setState(() => dob = v)),
            if (error != null) T(error!, 13, Z.coral, w: semiBold),
            PrimaryButton('Continue', () async {
              setState(() => busy = true);
              try {
                await finishLogin(await app.auth.google(widget.idToken, username: username, dob: dob));
              } catch (e) {
                if (mounted) setState(() => error = errorText(e));
              } finally {
                if (mounted) setState(() => busy = false);
              }
            }, enabled: validUsername(username) && dob.isNotEmpty, loading: busy),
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
