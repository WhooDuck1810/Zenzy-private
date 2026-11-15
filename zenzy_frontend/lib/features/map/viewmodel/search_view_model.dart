import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../../../data/repositories.dart' show UserRepository;
import '../../../services/location_service.dart';
import '../data/map_repository.dart';

enum SearchFilter { all, shops, events, people }

/// UC-04: tìm cửa hàng, sự kiện và người dùng. Gõ xong [debounce] mới gọi server.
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

  /// Cửa hàng và sự kiện tìm được; null khi chưa tìm lần nào.
  List<SearchHit>? results;
  List<UserProfile> people = const [];

  /// Lỗi của lần tìm gần nhất, null nếu thành công.
  Object? error;

  Timer? _timer;
  bool _disposed = false;

  /// Đã tìm xong và không có kết quả nào.
  bool get noResults => query.trim().isNotEmpty && results != null && results!.isEmpty && people.isEmpty;

  void setQuery(String v) {
    query = v;
    _schedule();
  }

  void setFilter(SearchFilter f) {
    filter = f;
    _notify();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (query.trim().isEmpty) {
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
    final type = switch (f) { SearchFilter.shops => 'SHOP', SearchFilter.events => 'EVENT', _ => null };
    try {
      final c = _location.center;
      final hits = f == SearchFilter.people ? <SearchHit>[] : await _repo.search(q, c.latitude, c.longitude, type: type);
      var found = <UserProfile>[];
      if ((f == SearchFilter.all || f == SearchFilter.people) && q.length >= minPeopleQuery) {
        // Tìm người là phần phụ: lỗi ở đây (ví dụ bị giới hạn tần suất) không làm mất kết quả địa điểm.
        try {
          found = await _users.search(q.toLowerCase());
        } catch (_) {}
      }
      // Người dùng đã gõ tiếp trong lúc chờ: bỏ kết quả cũ.
      if (_disposed || q != query.trim()) return;
      results = hits;
      people = found;
      error = null;
    } catch (e) {
      if (_disposed) return;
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
