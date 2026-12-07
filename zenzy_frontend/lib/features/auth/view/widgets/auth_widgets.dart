import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show showDatePicker;
import 'package:flutter/widgets.dart';

import '../../../../data/api.dart' show ApiException;
import '../../../../data/google_auth.dart';
import '../../../../data/session.dart';
import '../../../../platform/google_button.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/bottom_nav.dart' show AuthCard, TermsText;
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/nav.dart';
import '../../viewmodel/google_sign_in_view_model.dart';

/// Câu báo lỗi cho các màn tài khoản. Tài khoản bị khoá tạm thì nói rõ còn bao lâu.
String authErrorText(Object e) {
  if (e is GoogleAuthException) return e.notConfigured ? tr(e.message) : e.message;
  if (e is ApiException && e.code == 'ACCOUNT_LOCKED' && e.retryAfter != null) {
    final wait = e.retryAfter!;
    return wait < 90
        ? tr('Too many wrong passwords. Try again in {n} seconds.').replaceFirst('{n}', '$wait')
        : tr('Too many wrong passwords. Try again in {n} minutes.').replaceFirst('{n}', '${(wait / 60).ceil()}');
  }
  return errorText(e);
}

/// Dòng lỗi màu đỏ dưới form; không vẽ gì khi không có lỗi.
class AuthError extends StatelessWidget {
  const AuthError(this.error, {super.key});
  final Object? error;
  @override
  Widget build(BuildContext context) => error == null ? const SizedBox.shrink() : T(authErrorText(error!), 13, Z.coral, w: semiBold);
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
            bg: Z.coralBright,
            shadow: zShadow(const Color(0x142F3C7E), 10, 10),
            align: Alignment.center,
            child: const Svg('t/logo', w: 36, h: 36),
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

/// Khung cuộn chung của màn đăng nhập / đăng ký.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold(this.title, this.children, {super.key});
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

class SwitchLink extends StatelessWidget {
  const SwitchLink(this.lead, this.link, this.onTap, {super.key});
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

String _two(int n) => n.toString().padLeft(2, '0');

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

/// "Continue with Google" (UC-01). Việc đăng nhập nằm ở [GoogleSignInViewModel]; nút chỉ mở hộp chọn tài
/// khoản Google và điều hướng theo kết quả. [onError] nhận lỗi để màn hình chứa nút hiển thị (null để xoá).
class GoogleButton extends StatefulWidget {
  const GoogleButton(this.onError, {super.key});
  final ValueChanged<Object?> onError;
  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  late final vm = GoogleSignInViewModel(app.auth, app);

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
      }, onError: (Object e) => widget.onError(e));
    }
  }

  @override
  void dispose() {
    _webSub?.cancel();
    vm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<GoogleIdentity?> Function() identity) async {
    if (vm.busy) return;
    widget.onError(null);
    switch (await vm.signIn(identity)) {
      case GoogleSignInOutcome.success:
        Nav.root(const MapRoute());
      case GoogleSignInOutcome.profileRequired:
        final g = vm.pending!;
        Nav.go(GoogleProfileRoute(g.idToken, g.suggestedName));
      case GoogleSignInOutcome.failed:
        widget.onError(vm.error);
      case GoogleSignInOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (kIsWeb && _webReady) {
            return SizedBox(
              height: 56,
              child: Center(child: vm.busy ? const T('Signing in…', 16, Z.navy, w: semiBold) : googleWebButton(width: 320)),
            );
          }
          return AuthCard(
            center: true,
            gap: 12,
            onTap: () => _run(GoogleAuth.instance.signIn),
            children: [
              const Svg('reg/google', w: 20, h: 20),
              T(vm.busy ? 'Signing in…' : 'Continue with Google', 16, Z.navy, w: semiBold),
            ],
          );
        },
      );
}
