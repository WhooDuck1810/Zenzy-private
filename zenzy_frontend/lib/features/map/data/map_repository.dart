import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Bản đồ (spec 4.5, COMP-04): bạn bè, sự kiện, cửa hàng quanh một điểm và tìm kiếm.
class MapRepository {
  MapRepository(this._api);
  final Api _api;

  /// Một endpoint gộp cho bản đồ (SEQ-01); mất mạng thì trả bản đã lưu (NFR-05).
  /// [types] giới hạn loại trả về, ví dụ `friends`. [personalized]: chỉ giữ sự kiện và cửa hàng hợp sở thích.
  Future<Fetched<Nearby>> nearby(double lat, double lng, {int radius = 5000, String? types, bool personalized = false}) => _api.getCached(
      'nearby', 'map/nearby', Nearby.fromJson, {
    'latitude': lat,
    'longitude': lng,
    'radius': radius,
    'types': types,
    if (personalized) 'personalized': 'true',
  });

  /// Tìm cửa hàng và sự kiện (UC-04). [type] là `SHOP`, `EVENT` hoặc null cho cả hai. Bộ lọc: [eventTypes]
  /// (`SPORTS`, `STUDY`...), [dealsOnly] (cửa hàng đang có flash deal), [radius] (mét). [q] rỗng thì liệt kê mọi thứ
  /// quanh vị trí theo bộ lọc, gần nhất trước.
  Future<List<SearchHit>> search(String q, double? lat, double? lng,
          {String? type, Set<String> eventTypes = const {}, bool dealsOnly = false, int? radius}) async =>
      Paged.fromJson(
              await _api.get('search', {
                'q': q,
                'latitude': lat,
                'longitude': lng,
                'type': type,
                if (eventTypes.isNotEmpty) 'event_types': (eventTypes.toList()..sort()).join(','),
                if (dealsOnly) 'deals_only': 'true',
                'radius': ?radius,
              }),
              SearchHit.fromJson)
          .items;
}
