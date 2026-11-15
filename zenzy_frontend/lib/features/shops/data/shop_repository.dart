import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Cửa hàng (spec 4.5, COMP-06): hồ sơ, menu và flash deal (UC-12 đến UC-15).
class ShopRepository {
  ShopRepository(this._api);
  final Api _api;

  Future<Shop> detail(String id) async => Shop.fromJson(await _api.get('shops/$id'));
  Future<List<Shop>> mine() async => Paged.fromJson(await _api.get('me/shops'), Shop.fromJson).items;
  Future<Shop> create(Map<String, dynamic> fields) async => Shop.fromJson(await _api.send('POST', 'shops', json: fields));
  Future<Shop> update(String id, Map<String, dynamic> fields) async => Shop.fromJson(await _api.send('PATCH', 'shops/$id', json: fields));
  Future<List<Deal>> deals(String id, {String status = 'ACTIVE'}) async =>
      Paged.fromJson(await _api.get('shops/$id/deals', {'status': status}), Deal.fromJson).items;
  Future<Deal> createDeal(String id, String title, String discount, String? start, String end) async => Deal.fromJson(
      await _api.send('POST', 'shops/$id/deals', json: {'title': title, 'discount': discount, 'start_time': start, 'end_time': end}));
  Future<Deal> endDeal(String id, String dealId) async =>
      Deal.fromJson(await _api.send('PATCH', 'shops/$id/deals/$dealId', json: {'status': 'CANCELLED'}));
}
