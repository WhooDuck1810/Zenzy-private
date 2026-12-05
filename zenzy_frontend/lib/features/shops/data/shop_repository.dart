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
  /// Đánh giá của cửa hàng: tóm tắt sao, đánh giá của mình và một trang đánh giá của người khác.
  Future<ReviewPage> reviews(String id, {String? cursor}) async =>
      ReviewPage.fromJson(await _api.get('shops/$id/reviews', {'cursor': ?cursor}));

  /// Viết hoặc sửa đánh giá của mình (mỗi người một đánh giá cho mỗi cửa hàng).
  Future<Review> saveReview(String id, int rating, String text) async =>
      Review.fromJson(await _api.send('PUT', 'shops/$id/reviews/me', json: {'rating': rating, 'text': text}));

  Future<void> deleteReview(String id) => _api.call('DELETE', 'shops/$id/reviews/me');
  Future<Deal> endDeal(String id, String dealId) async =>
      Deal.fromJson(await _api.send('PATCH', 'shops/$id/deals/$dealId', json: {'status': 'CANCELLED'}));
}
