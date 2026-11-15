import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Quyền riêng tư vị trí (spec 4.5, COMP-03): Ghost Mode, người xem, thời hạn.
class PrivacyRepository {
  PrivacyRepository(this._api);
  final Api _api;

  Future<Privacy> get() async => Privacy.fromJson(await _api.get('me/privacy'));

  /// Đổi một hay nhiều cài đặt; server trả về toàn bộ cài đặt sau khi đổi (SEQ-02).
  Future<Privacy> update(Map<String, dynamic> fields) async => Privacy.fromJson(await _api.send('PUT', 'me/privacy', json: fields));
}
