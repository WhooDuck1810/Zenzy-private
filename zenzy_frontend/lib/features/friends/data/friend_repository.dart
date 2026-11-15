import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Bạn bè (spec 4.5, COMP-02, UC-05): bạn bè, lời mời, bạn thân và chặn.
class FriendRepository {
  FriendRepository(this._api);
  final Api _api;

  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) =>
      _api.getCached('friends_$status', 'friends', (j) => Paged.fromJson(j, FriendItem.fromJson), {'status': status});
  Future<void> request(String userId) => _api.call('POST', 'friends/requests', json: {'receiver_id': userId});
  Future<void> respond(String requestId, bool accept) =>
      _api.call('PATCH', 'friends/requests/$requestId', json: {'action': accept ? 'ACCEPT' : 'REJECT'});
  Future<void> remove(String userId) => _api.call('DELETE', 'friends/$userId');
  Future<void> setClose(String userId, bool close) => _api.call('PUT', 'friends/$userId/close', json: {'close': close});
  Future<List<BlockItem>> blocks() async => Paged.fromJson(await _api.get('blocks'), BlockItem.fromJson).items;
  Future<void> block(String userId) => _api.call('POST', 'blocks', json: {'user_id': userId});
  Future<void> unblock(String userId) => _api.call('DELETE', 'blocks/$userId');
}
