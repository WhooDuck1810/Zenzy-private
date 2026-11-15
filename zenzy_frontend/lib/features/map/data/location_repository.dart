import '../../../data/api.dart';

/// Gửi vị trí của chính người dùng lên server (spec 4.2, COMP-04). Server chỉ giữ vị trí mới nhất.
class LocationRepository {
  LocationRepository(this._api);
  final Api _api;

  Future<void> send(double lat, double lng, double? accuracy) =>
      _api.call('PUT', 'me/location', json: {'latitude': lat, 'longitude': lng, 'accuracy': accuracy});
}
