import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository hồ sơ người dùng khác (spec 4.5, COMP-02): xem hồ sơ và tìm theo username.
class UserRepository {
  UserRepository(this._api);
  final Api _api;

  Future<UserProfile> profile(String id) async => UserProfile.fromJson(await _api.get('users/$id'));
  Future<List<UserProfile>> search(String username) async =>
      Paged.fromJson(await _api.get('users', {'username': username}), UserProfile.fromJson).items;
}
