import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/google_auth.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/forgot_password_view_model.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/google_sign_in_view_model.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/guardian_consent_view_model.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/login_view_model.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/register_view_model.dart';
import 'package:zenzy_frontend/features/auth/viewmodel/verify_email_view_model.dart';

import '../fakes.dart';

void main() {
  late FakeAuthRepository repo;
  late FakeAuthSession session;

  setUp(() {
    repo = FakeAuthRepository();
    session = FakeAuthSession();
  });

  group('LoginViewModel', () {
    late LoginViewModel vm;
    setUp(() => vm = LoginViewModel(repo, session));
    tearDown(() => vm.dispose());

    test('needs both username and password', () {
      expect(vm.canSubmit, isFalse);
      vm.setUsername('  Minh ');
      expect(vm.username, 'Minh');
      expect(vm.canSubmit, isFalse);
      vm.setPassword('secret123');
      expect(vm.canSubmit, isTrue);
    });

    test('logs in with a lowercase username and starts the session', () async {
      vm
        ..setUsername('Minh')
        ..setPassword('secret123');
      expect(await vm.submit(), LoginOutcome.success);
      expect(repo.calls, ['login:minh|secret123']);
      expect(session.authenticated, hasLength(1));
      expect(vm.error, isNull);
      expect(vm.busy, isFalse);
    });

    test('keeps the error when the password is wrong', () async {
      repo.failWith = ApiException(401, 'INVALID_CREDENTIALS', 'Wrong');
      expect(await vm.submit(), LoginOutcome.failed);
      expect((vm.error as ApiException).code, 'INVALID_CREDENTIALS');
      expect(session.authenticated, isEmpty);
    });

    test('asks for a password reset after too many wrong passwords', () async {
      repo.failWith = ApiException(403, 'PASSWORD_RESET_REQUIRED', 'Reset');
      expect(await vm.submit(), LoginOutcome.passwordResetRequired);
    });

    test('is busy while logging in and ignores a second tap', () async {
      final first = vm.submit();
      expect(vm.busy, isTrue);
      expect(await vm.submit(), LoginOutcome.failed);
      expect(await first, LoginOutcome.success);
      expect(repo.calls, hasLength(1));
    });

    test('showError sets and clears an error from outside, and notifies', () {
      var count = 0;
      vm.addListener(() => count++);
      vm.showError(OfflineException());
      expect(vm.error, isA<OfflineException>());
      vm.showError(null);
      expect(vm.error, isNull);
      expect(count, 2);
    });

    test('does not notify after dispose', () async {
      final v = LoginViewModel(repo, session);
      final pending = v.submit();
      v.dispose();
      expect(await pending, LoginOutcome.success);
      expect(v.disposed, isTrue);
    });
  });

  group('RegisterViewModel', () {
    late RegisterViewModel vm;
    setUp(() => vm = RegisterViewModel(repo));
    tearDown(() => vm.dispose());

    void fillValid() => vm
      ..setUsername(' Minh.01 ')
      ..setDisplayName('Minh')
      ..setEmail(' Minh@Example.com ')
      ..setPassword('secret123')
      ..setDateOfBirth('2004-10-10');

    test('asks the server once the user stops typing and flags a taken username', () {
      fakeAsync((async) {
        repo.takenUsernames.add('minh');
        vm.setUsername('m');
        vm.setUsername('min');
        vm.setUsername('minh');
        async.elapse(RegisterViewModel.checkDelay - const Duration(milliseconds: 1));
        expect(repo.calls, isEmpty, reason: 'still typing');
        async.elapse(const Duration(milliseconds: 2));
        async.flushMicrotasks();
        expect(repo.calls, ['usernameAvailable:minh'], reason: 'only the last name is checked');
        expect((vm.usernameFree, vm.usernameTaken), (false, true));
        expect(vm.suggestions, ['minh01', 'minh02']);
        expect(vm.canSubmit, isFalse);
        vm.pickSuggestion('minh01');
        expect((vm.username, vm.usernameFree), ('minh01', null));
        expect(vm.suggestions, isEmpty);
        async.elapse(RegisterViewModel.checkDelay);
        async.flushMicrotasks();
        expect((vm.usernameFree, vm.usernameTaken), (true, false));
      });
    });

    test('a username that is not valid is not sent to the server', () {
      fakeAsync((async) {
        vm.setUsername('ab');
        async.elapse(RegisterViewModel.checkDelay * 2);
        expect(repo.calls, isEmpty);
      });
    });

    test('a check that fails leaves the field undecided and the form usable', () {
      fakeAsync((async) {
        repo.failOn['usernameAvailable'] = ApiException(429, 'RATE_LIMITED', 'slow down');
        vm.setUsername('minh');
        async.elapse(RegisterViewModel.checkDelay);
        async.flushMicrotasks();
        expect((vm.usernameFree, vm.usernameTaken), (null, false));
      });
    });

    test('typing on after a slow answer drops the stale result', () {
      fakeAsync((async) {
        repo.takenUsernames.add('minh');
        vm.setUsername('minh');
        async.elapse(RegisterViewModel.checkDelay);
        vm.setUsername('minhx');
        async.flushMicrotasks();
        expect(vm.usernameTaken, isFalse);
      });
    });

    test('shows field errors only after the user types', () {
      expect((vm.showUsernameError, vm.showEmailError, vm.showPasswordError), (false, false, false));
      vm
        ..setUsername('ab')
        ..setEmail('not-an-email')
        ..setPassword('short');
      expect((vm.showUsernameError, vm.showEmailError, vm.showPasswordError), (true, true, true));
      expect(vm.canSubmit, isFalse);
    });

    test('submit does nothing while the form is invalid', () async {
      expect(await vm.submit(), isNull);
      expect(repo.calls, isEmpty);
    });

    test('needs a date of birth', () {
      fillValid();
      vm.setDateOfBirth('');
      expect(vm.canSubmit, isFalse);
    });

    test('registers with a normalised username and email', () async {
      fillValid();
      expect(vm.username, 'minh.01');
      expect(vm.canSubmit, isTrue);
      final sent = await vm.submit();
      expect(sent?.email, 'minh@example.com');
      expect(repo.calls, ['register:minh.01|secret123|2004-10-10|minh@example.com']);
    });

    test('keeps the input and the error when the server refuses', () async {
      fillValid();
      repo.failWith = ApiException(409, 'USERNAME_TAKEN', 'Taken');
      expect(await vm.submit(), isNull);
      expect((vm.error as ApiException).code, 'USERNAME_TAKEN');
      expect(vm.username, 'minh.01');
    });
  });

  group('VerifyEmailViewModel', () {
    VerifyEmailViewModel create({String? devCode, String displayName = ''}) =>
        VerifyEmailViewModel(repo, session, sent: SignupCodeSent('minh@example.com', 900, devCode), displayName: displayName);

    test('prefills the code the dev server returns and keeps only digits', () {
      final vm = create(devCode: '123456');
      expect(vm.code, '123456');
      expect(vm.canSubmit, isTrue);
      vm.setCode('12a 3');
      expect(vm.code, '123');
      expect(vm.canSubmit, isFalse);
      vm.dispose();
    });

    test('creates the account and starts the session', () async {
      final vm = create(devCode: '123456');
      expect(await vm.verify(), VerifyOutcome.success);
      expect(repo.calls, ['verifySignup:minh@example.com|123456']);
      expect(session.authenticated, hasLength(1));
      expect(session.me, isNull);
      vm.dispose();
    });

    test('saves the display name after the account is created', () async {
      final vm = create(devCode: '123456', displayName: '  Minh Tran ');
      expect(await vm.verify(), VerifyOutcome.success);
      expect(repo.calls.last, 'updateProfile:Minh Tran');
      expect(session.me?.displayName, 'Minh Tran');
      vm.dispose();
    });

    test('a failed display name update does not block signing in', () async {
      repo.failOn['updateProfile'] = OfflineException();
      final vm = create(devCode: '123456', displayName: 'Minh');
      expect(await vm.verify(), VerifyOutcome.success);
      expect(session.me, isNull);
      vm.dispose();
    });

    test('a wrong code is a failure; too many wrong codes expire the signup', () async {
      final vm = create(devCode: '123456');
      repo.failWith = ApiException(400, 'INVALID_CODE', 'Wrong');
      expect(await vm.verify(), VerifyOutcome.failed);
      expect((vm.error as ApiException).code, 'INVALID_CODE');
      repo.failWith = ApiException(410, 'SIGNUP_EXPIRED', 'Expired');
      expect(await vm.verify(), VerifyOutcome.signupExpired);
      vm.dispose();
    });

    test('resend is allowed only after the 60 second cooldown, which then restarts', () {
      FakeAsync().run((async) {
        final vm = create();
        var notified = 0;
        vm.addListener(() => notified++);
        expect(vm.cooldown, 60);
        expect(vm.canResend, isFalse);
        vm.resend().then((ok) => expect(ok, isFalse));
        async.elapse(const Duration(seconds: 59));
        expect(vm.cooldown, 1);
        async.elapse(const Duration(seconds: 1));
        expect(vm.cooldown, 0);
        expect(vm.canResend, isTrue);
        expect(notified, greaterThanOrEqualTo(60));

        repo.signup = const SignupCodeSent('minh@example.com', 900, '654321');
        bool? result;
        vm.resend().then((ok) => result = ok);
        async.flushMicrotasks();
        expect(result, isTrue);
        expect(repo.calls, ['resendSignupCode:minh@example.com']);
        expect(vm.code, '654321');
        expect(vm.cooldown, 60);
        async.elapse(const Duration(seconds: 120));
        expect(vm.cooldown, 0, reason: 'the timer stops at zero');
        vm.dispose();
      });
    });

    test('a failed resend keeps the error and does not restart the cooldown', () {
      FakeAsync().run((async) {
        final vm = create();
        async.elapse(const Duration(seconds: 60));
        repo.failWith = OfflineException();
        bool? result;
        vm.resend().then((ok) => result = ok);
        async.flushMicrotasks();
        expect(result, isFalse);
        expect(vm.error, isA<OfflineException>());
        expect(vm.cooldown, 0);
        vm.dispose();
      });
    });

    test('dispose stops the countdown', () {
      FakeAsync().run((async) {
        final vm = create();
        vm.dispose();
        async.elapse(const Duration(seconds: 5));
        expect(vm.cooldown, 60);
        expect(async.periodicTimerCount, 0);
      });
    });
  });

  group('ForgotPasswordViewModel', () {
    late ForgotPasswordViewModel vm;
    setUp(() => vm = ForgotPasswordViewModel(repo));
    tearDown(() => vm.dispose());

    test('step 1 sends the code to a normalised login and moves to step 2', () async {
      expect(vm.canSendCode, isFalse);
      vm.setLogin(' Minh@Example.com ');
      expect(vm.canSendCode, isTrue);
      repo.reset = const ResetCodeSent(600, '111222');
      expect(await vm.sendCode(), isTrue);
      expect(repo.calls, ['forgotPassword:minh@example.com']);
      expect(vm.sent?.expiresIn, 600);
      expect(vm.code, '111222');
    });

    test('stays on step 1 when sending fails', () async {
      vm.setLogin('minh');
      repo.failWith = ApiException(429, 'RATE_LIMITED', 'Slow down');
      expect(await vm.sendCode(), isFalse);
      expect(vm.sent, isNull);
      expect((vm.error as ApiException).code, 'RATE_LIMITED');
    });

    test('step 2 validates the code, the password and the confirmation', () {
      vm
        ..setCode('12-34')
        ..setPassword('short')
        ..setConfirm('other');
      expect(vm.code, '1234');
      expect(vm.showPasswordError, isTrue);
      expect(vm.showConfirmError, isTrue);
      expect(vm.canReset, isFalse);
      vm
        ..setCode('123456')
        ..setPassword('newsecret1')
        ..setConfirm('newsecret1');
      expect((vm.showPasswordError, vm.showConfirmError), (false, false));
      expect(vm.canReset, isTrue);
    });

    test('reset does nothing while the form is invalid', () async {
      expect(await vm.reset(), isFalse);
      expect(repo.calls, isEmpty);
    });

    test('reset changes the password', () async {
      vm
        ..setLogin('Minh')
        ..setCode('123456')
        ..setPassword('newsecret1')
        ..setConfirm('newsecret1');
      expect(await vm.reset(), isTrue);
      expect(repo.calls, ['resetPassword:minh|123456|newsecret1']);
    });

    test('reset keeps the error when the code is wrong', () async {
      vm
        ..setLogin('minh')
        ..setCode('123456')
        ..setPassword('newsecret1')
        ..setConfirm('newsecret1');
      repo.failWith = ApiException(400, 'INVALID_CODE', 'Wrong');
      expect(await vm.reset(), isFalse);
      expect(vm.error, isA<ApiException>());
    });
  });

  group('GoogleSignInViewModel', () {
    const identity = GoogleIdentity('id-token', 'Minh', 'minh@gmail.com');
    late GoogleSignInViewModel vm;
    setUp(() => vm = GoogleSignInViewModel(repo, session));
    tearDown(() => vm.dispose());

    test('signs in with the Google ID token', () async {
      expect(await vm.signIn(() async => identity), GoogleSignInOutcome.success);
      expect(repo.calls, ['google:id-token|null']);
      expect(session.authenticated, hasLength(1));
    });

    test('does nothing when the user cancels the account picker', () async {
      expect(await vm.signIn(() async => null), GoogleSignInOutcome.cancelled);
      expect(repo.calls, isEmpty);
      expect(vm.error, isNull);
    });

    test('first sign-in asks for the profile and remembers the account', () async {
      repo.failWith = ApiException(409, 'PROFILE_REQUIRED', 'Profile');
      expect(await vm.signIn(() async => identity), GoogleSignInOutcome.profileRequired);
      expect(vm.pending?.idToken, 'id-token');
      expect(vm.error, isNull);
    });

    test('keeps a server error', () async {
      repo.failWith = OfflineException();
      expect(await vm.signIn(() async => identity), GoogleSignInOutcome.failed);
      expect(vm.error, isA<OfflineException>());
    });

    test('keeps the error when Google itself fails', () async {
      expect(await vm.signIn(() async => throw GoogleAuthException.notConfigured()), GoogleSignInOutcome.failed);
      expect((vm.error as GoogleAuthException).notConfigured, isTrue);
    });
  });

  group('GoogleProfileViewModel', () {
    late GoogleProfileViewModel vm;
    setUp(() => vm = GoogleProfileViewModel(repo, session, 'id-token'));
    tearDown(() => vm.dispose());

    test('needs a date of birth', () async {
      expect(vm.canSubmit, isFalse);
      expect(await vm.submit(), isFalse);
      expect(repo.calls, isEmpty);
    });

    test('finishes signing up with the date of birth', () async {
      vm.setDateOfBirth('2004-10-10');
      expect(await vm.submit(), isTrue);
      expect(repo.calls, ['google:id-token|2004-10-10']);
      expect(session.authenticated, hasLength(1));
    });

    test('keeps the error when the server refuses', () async {
      vm.setDateOfBirth('2004-10-10');
      repo.failWith = ApiException(422, 'VALIDATION', 'Bad');
      expect(await vm.submit(), isFalse);
      expect(vm.error, isA<ApiException>());
    });
  });

  group('GuardianConsentViewModel', () {
    late GuardianConsentViewModel vm;
    setUp(() => vm = GuardianConsentViewModel(repo, session));
    tearDown(() => vm.dispose());

    test('cannot submit until the guardian agrees', () async {
      expect(await vm.submit(), isFalse);
      expect(repo.calls, isEmpty);
    });

    test('toggle flips the agreement', () {
      vm.toggle();
      expect(vm.confirmed, isTrue);
      vm.toggle();
      expect(vm.confirmed, isFalse);
    });

    test('records consent and reloads the profile (NFR-20)', () async {
      vm.setConfirmed(true);
      expect(await vm.submit(), isTrue);
      expect(repo.calls, ['guardianConsent:true']);
      expect(session.refreshed, 1);
    });

    test('keeps the error and does not reload when the server refuses', () async {
      vm.setConfirmed(true);
      repo.failWith = OfflineException();
      expect(await vm.submit(), isFalse);
      expect(vm.error, isA<OfflineException>());
      expect(session.refreshed, 0);
    });
  });
}
