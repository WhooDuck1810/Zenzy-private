import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../../profile/data/user_repository.dart';
import '../../../services/location_service.dart';
import '../data/map_repository.dart';

extension on Set<String> {
  void toggle(String v) {
    if (!remove(v)) add(v);
  }
}

enum SearchFilter { all, shops, events, people }

/// Loại sự kiện lọc được, theo thứ tự hiện trên màn hình.
const searchEventTypes = ['SPORTS', 'STUDY', 'EVENT', 'OTHER'];

/// UC-04: tìm cửa hàng, sự kiện và người dùng. Gõ xong [debounce] mới gọi server.
/// Bộ lọc: loại sự kiện, cửa hàng có ưu đãi, khoảng cách. Có bộ lọc thì ô tìm để trống cũng liệt kê những gì quanh đây.
class SearchViewModel extends ChangeNotifier {
  SearchViewModel(
    this._repo,
    this._users,
    this._location, {
    String query = '',
    this.debounce = const Duration(milliseconds: 300),
  }) : query = query {
    if (query.isNotEmpty) search();
  }

  /// Server chỉ tìm người khi có ít nhất chừng này ký tự (chống dò danh sách người dùng).
  static const minPeopleQuery = 3;

  final MapRepository _repo;
  final UserRepository _users;
  final LocationService _location;
  final Duration debounce;

  String query;
  SearchFilter filter = SearchFilter.all;

  /// Loại sự kiện đã chọn (rỗng = mọi loại). Chỉ dùng ở mục Tất cả và Sự kiện.
  Set<String> eventTypes = {};

  /// Chỉ cửa hàng đang có flash deal. Chỉ dùng ở mục Tất cả và Cửa hàng.
  bool dealsOnly = false;

  /// Bán kính tìm (km), null = mọi khoảng cách.
  int? radiusKm;

  /// Thanh trượt khoảng cách: 1 tới [maxRadiusKm] km, nấc cuối cùng là "mọi khoảng cách".
  static const maxRadiusKm = 20;

  /// Cửa hàng và sự kiện tìm được; null khi chưa tìm lần nào.
  List<SearchHit>? results;
  List<UserProfile> people = const [];

  /// Vài nơi và sự kiện gần nhất, hiện khi chưa gõ gì; null khi chưa tải xong.
  List<SearchHit>? nearby;

  /// Bán kính (mét) của phần gợi ý [nearby].
  static const nearbyRadius = 5000;

  /// Chưa tìm gì: màn hình hiện gợi ý thay vì để trống.
  bool get idle => query.trim().isEmpty && !filtersActive;

  /// Gợi ý cho mục đang chọn.
  List<SearchHit> get suggestions => [
        for (final h in nearby ?? const <SearchHit>[])
          if (filter == SearchFilter.all || (filter == SearchFilter.shops) == (h.type == 'SHOP')) h,
      ].take(8).toList();

  /// Tải [nearby]. Đây là phần phụ nên lỗi được bỏ qua.
  Future<void> loadNearby() async {
    final c = _location.center;
    try {
      nearby = await _repo.search('', c.latitude, c.longitude, radius: nearbyRadius);
    } catch (_) {
      nearby = const [];
    }
    _notify();
  }

  /// Lỗi của lần tìm gần nhất, null nếu thành công.
  Object? error;

  Timer? _timer;
  bool _disposed = false;

  int _generation = 0;

  bool get showsEventTypes => filter == SearchFilter.all || filter == SearchFilter.events;
  bool get showsDeals => filter == SearchFilter.all || filter == SearchFilter.shops;
  bool get showsDistance => filter != SearchFilter.people;

  /// Có bộ lọc nào đang áp dụng cho mục hiện tại.
  bool get filtersActive =>
      (showsEventTypes && eventTypes.isNotEmpty) || (showsDeals && dealsOnly) || (showsDistance && radiusKm != null);

  /// Đã tìm xong và không có kết quả nào.
  bool get noResults => (query.trim().isNotEmpty || filtersActive) && results != null && results!.isEmpty && people.isEmpty;

  void toggleEventType(String type) {
    eventTypes = {...eventTypes}..toggle(type);
    _notify();
    _schedule();
  }

  void toggleDeals() {
    dealsOnly = !dealsOnly;
    _notify();
    _schedule();
  }

  /// [km] null = mọi khoảng cách.
  void setRadiusKm(int? km) {
    if (km == radiusKm) return;
    radiusKm = km;
    _notify();
    _schedule();
  }

  void clearFilters() {
    eventTypes = {};
    dealsOnly = false;
    radiusKm = null;
    _notify();
    _schedule();
  }

  void setQuery(String v) {
    query = v;
    _schedule();
  }

  /// Gợi ý tìm nhanh: điền [q] vào ô tìm rồi tìm ngay.
  Future<void> quickSearch(String q) {
    _timer?.cancel();
    query = q;
    _notify();
    return search();
  }

  void setFilter(SearchFilter f) {
    filter = f;
    _notify();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (query.trim().isEmpty && !filtersActive) {
      _generation++;
      results = null;
      people = const [];
      _notify();
      return;
    }
    _timer = Timer(debounce, search);
  }

  Future<void> search() async {
    final q = query.trim();
    final f = filter;
    final gen = ++_generation;
    final type = switch (f) { SearchFilter.shops => 'SHOP', SearchFilter.events => 'EVENT', _ => null };
    try {
      final c = _location.center;
      final hits = f == SearchFilter.people || (q.isEmpty && !filtersActive)
          ? <SearchHit>[]
          : await _repo.search(q, c.latitude, c.longitude,
              type: type,
              eventTypes: showsEventTypes ? eventTypes : const {},
              dealsOnly: showsDeals && dealsOnly,
              radius: showsDistance && radiusKm != null ? radiusKm! * 1000 : null);
      var found = <UserProfile>[];
      if ((f == SearchFilter.all || f == SearchFilter.people) && q.length >= minPeopleQuery) {
        // Tìm người là phần phụ: lỗi ở đây (ví dụ bị giới hạn tần suất) không làm mất kết quả địa điểm.
        try {
          found = await _users.search(q.toLowerCase());
        } catch (_) {}
      }
      // Người dùng đã gõ tiếp hoặc đổi bộ lọc trong lúc chờ: bỏ kết quả cũ.
      if (_disposed || q != query.trim() || gen != _generation) return;
      results = hits;
      people = found;
      error = null;
    } catch (e) {
      if (_disposed || gen != _generation) return;
      error = e;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
