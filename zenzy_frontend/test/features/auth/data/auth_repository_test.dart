import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/utils/validators.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/features/auth/data/auth_repository.dart';

import '../../../support/fake_api.dart';

const _authJson = {
  'user': {'id': 'u1', 'username': 'minh', 'display_name': 'Minh'},
  'tokens': {'access_token': 'a', 'refresh_token': 'r'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  late AuthRepository repo;

  setUp(() {
    api = FakeApi();
    repo = AuthRepository(api);
  });

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  test('register asks the server to email a code', () async {
    api.response = {'email': 'minh@example.com', 'expires_in': 900, 'dev_code': '123456'};
    final r = await repo.register('minh', 'secret123', '2004-10-10', 'minh@example.com');
    expect(sent(), ('POST', 'auth/register'));
    expect(api.sent.single.json, {'username': 'minh', 'password': 'secret123', 'date_of_birth': '2004-10-10', 'email': 'minh@example.com'});
    expect((r.email, r.expiresIn, r.devCode), ('minh@example.com', 900, '123456'));
  });

  test('verifySignup creates the account and returns the tokens', () async {
    api.response = _authJson;
    final r = await repo.verifySignup('minh@example.com', '123456');
    expect(sent(), ('POST', 'auth/register/verify'));
    expect(api.sent.single.json, {'email': 'minh@example.com', 'code': '123456'});
    expect((r.user.username, r.tokens.accessToken, r.tokens.refreshToken), ('minh', 'a', 'r'));
  });

  test('resendSignupCode asks for a new code', () async {
    api.response = {'email': 'minh@example.com'};
    final r = await repo.resendSignupCode('minh@example.com');
    expect(sent(), ('POST', 'auth/register/resend'));
    expect(r.expiresIn, 900, reason: 'default when the server omits it');
  });

  test('forgotPassword and resetPassword', () async {
    api.response = {'expires_in': 600};
    final r = await repo.forgotPassword('minh');
    expect(sent(), ('POST', 'auth/password/forgot'));
    expect(api.sent[0].json, {'login': 'minh'});
    expect((r.expiresIn, r.devCode), (600, null));

    api.response = null;
    await repo.resetPassword('minh', '123456', 'newsecret1');
    expect(sent(1), ('POST', 'auth/password/reset'));
    expect(api.sent[1].json, {'login': 'minh', 'code': '123456', 'new_password': 'newsecret1'});
  });

  test('login sends the credentials', () async {
    api.response = _authJson;
    final r = await repo.login('minh', 'secret123');
    expect(sent(), ('POST', 'auth/login'));
    expect(api.sent.single.json, {'username': 'minh', 'password': 'secret123'});
    expect(r.user.displayName, 'Minh');
  });

  test('google sends the ID token, plus the profile on first sign-in', () async {
    api.response = _authJson;
    await repo.google('tok');
    expect(sent(), ('POST', 'auth/google'));
    expect(api.sent[0].json, {'id_token': 'tok'});
    await repo.google('tok', username: 'minh', dob: '2004-10-10');
    expect(api.sent[1].json, {'id_token': 'tok', 'username': 'minh', 'date_of_birth': '2004-10-10'});
  });

  test('logout never throws, even offline', () async {
    api.failWith = OfflineException();
    await repo.logout('r');
    expect(sent(), ('POST', 'auth/logout'));
    expect(api.sent.single.json, {'refresh_token': 'r'});
  });

  test('me reads the profile, privacy and notification settings', () async {
    api.response = {
      'profile': {'id': 'u1', 'username': 'minh'},
      'privacy': {'ghost_mode': true},
      'notification_settings': {'CHAT_MESSAGE': false},
    };
    final f = await repo.me();
    expect(sent(), ('GET', 'me'));
    expect(f.offline, isFalse);
    expect(f.value.profile.displayName, 'minh', reason: 'falls back to the username');
    expect(f.value.privacy.ghostMode, isTrue);
    expect(f.value.notificationSettings, {'CHAT_MESSAGE': false});
  });

  test('updateProfile sends only the fields that changed', () async {
    api.response = {'id': 'u1', 'username': 'minh', 'display_name': 'Minh T'};
    final me = await repo.updateProfile(displayName: 'Minh T');
    expect(sent(), ('PATCH', 'me'));
    expect(api.sent[0].json, {'display_name': 'Minh T'});
    expect(me.displayName, 'Minh T');

    await repo.updateProfile(bio: 'hi', avatarUrl: 'http://x/a.jpg');
    expect(api.sent[1].json, {'bio': 'hi', 'avatar_url': 'http://x/a.jpg'});
  });

  test('updateProfile can clear the avatar and never sends the locked email', () async {
    api.response = {'id': 'u1', 'username': 'minh'};
    await repo.updateProfile(clearAvatar: true);
    expect(api.sent.single.json, {'avatar_url': null});
  });

  test('changePassword, deleteAccount and guardianConsent', () async {
    await repo.changePassword('old', 'newsecret1');
    expect(sent(), ('PUT', 'me/password'));
    expect(api.sent[0].json, {'current_password': 'old', 'new_password': 'newsecret1'});

    await repo.deleteAccount('pw', null);
    expect(sent(1), ('DELETE', 'me'));
    expect(api.sent[1].json, {'password': 'pw'}, reason: 'null fields are left out, the server refuses them');

    await repo.deleteAccount(null, 'tok');
    expect(api.sent[2].json, {'id_token': 'tok'});

    await repo.guardianConsent(true);
    expect(sent(3), ('PUT', 'me/guardian-consent'));
    expect(api.sent[3].json, {'confirmed': true});
  });

  test('usernameAvailable asks the server and reads the suggestions', () async {
    api.response = {'username': 'minh', 'available': false, 'suggestions': ['minh07', 'minh42']};
    final taken = await repo.usernameAvailable('minh');
    expect(sent(), ('GET', 'auth/username-available'));
    expect(api.sent.single.query, {'username': 'minh'});
    expect(taken.available, isFalse);
    expect(taken.suggestions, ['minh07', 'minh42']);

    api.response = {'username': 'new_one', 'available': true, 'suggestions': []};
    final free = await repo.usernameAvailable('new_one');
    expect(free.available, isTrue);
    expect(free.suggestions, isEmpty);
  });

  test('server errors pass through to the caller', () async {
    api.failWith = ApiException(401, 'INVALID_CREDENTIALS', 'Wrong', retryAfter: 30);
    await expectLater(
        repo.login('minh', 'bad'), throwsA(isA<ApiException>().having((e) => e.retryAfter, 'retryAfter', 30).having((e) => '$e', 'text', 'Wrong')));
  });

  group('validators', () {
    test('username: 3 to 30 of a-z 0-9 _ .', () {
      expect(validUsername('minh.01'), isTrue);
      expect(validUsername(' Minh_X '), isTrue, reason: 'trimmed and lowercased first');
      expect(validUsername('ab'), isFalse);
      expect(validUsername('has space'), isFalse);
      expect(validUsername('a' * 31), isFalse);
    });

    test('email', () {
      expect(validEmail(' minh@example.com '), isTrue);
      expect(validEmail('minh@example'), isFalse);
      expect(validEmail('minh example@x.io'), isFalse);
    });

    test('password and digitsOnly', () {
      expect(validPassword('1234567'), isFalse);
      expect(validPassword('12345678'), isTrue);
      expect(digitsOnly('12 a-34'), '1234');
    });
  });
}
