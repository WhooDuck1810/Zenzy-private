import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/profile/data/user_repository.dart';

import '../../../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('UserRepository', () {
    test('profile and search', () async {
      final repo = UserRepository(api);
      api.response = {..._user, 'bio': 'hello', 'friendship_status': 'ACCEPTED', 'close_friend': true};
      final p = await repo.profile('u2');
      expect(sent(), ('GET', 'users/u2'));
      expect((p.user.username, p.bio, p.friendshipStatus, p.closeFriend), ('lan', 'hello', 'ACCEPTED', true));

      api.response = _page([_user]);
      final found = await repo.search('lan');
      expect(sent(1), ('GET', 'users'));
      expect(api.sent[1].query, {'username': 'lan'});
      expect(found.single.friendshipStatus, 'NONE');
    });
  });
}
