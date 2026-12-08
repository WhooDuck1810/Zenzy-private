import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../data/shop_repository.dart';

/// Một món đang nhập trên form menu.
class MenuDraft {
  MenuDraft([this.name = '', this.price = '', this.photoUrl]);
  String name;

  /// Chữ người dùng gõ ở ô giá (VND).
  String price;
  String? photoUrl;

  bool get valid => name.trim().isNotEmpty && double.tryParse(price) != null;
}

/// UC-14: tạo cửa hàng (ở trạng thái PENDING tới khi admin duyệt) hoặc sửa cửa hàng đang có.
class CreateShopViewModel extends ChangeNotifier {
  CreateShopViewModel(this._repo, {this.editingId, required this.latitude, required this.longitude}) {
    if (editing) _loadExisting();
  }

  final ShopRepository _repo;

  /// Id của cửa hàng đang sửa; null khi tạo mới.
  final String? editingId;
  bool get editing => editingId != null;

  String name = '';
  String description = '';
  String address = '';
  String hours = '';
  String? coverUrl;

  /// Bản thu nhỏ của ảnh bìa, cho ghim bản đồ.
  String? thumbUrl;
  double latitude;
  double longitude;

  /// Server nhận nhiều nhất chừng này chủ đề cho một quán.
  static const maxTopics = 3;
  final _topics = <String>[];

  /// Chủ đề server đang đoán cho quán này; chỉ có nghĩa khi chủ quán chưa chọn gì.
  List<String> guessedTopics = const [];
  final _menu = <MenuDraft>[];

  bool busy = false;
  bool coverUploading = false;

  /// Vị trí của món đang tải ảnh, -1 nếu không có.
  int photoUploadingFor = -1;

  /// Tăng mỗi khi các ô nhập phải dựng lại từ đầu (nạp dữ liệu cũ, xoá một món).
  int formVersion = 0;

  /// Lỗi của lần gửi gần nhất; dữ liệu đã nhập được giữ lại để thử lại.
  Object? error;

  bool _disposed = false;

  List<MenuDraft> get menu => List.unmodifiable(_menu);

  /// Mã sở thích chủ quán đã chọn, theo thứ tự chọn.
  List<String> get topics => List.unmodifiable(_topics);

  bool get canSubmit => name.trim().length >= 2 && address.trim().length >= 3 && _menu.every((m) => m.valid);

  // ---- nhập liệu ------------------------------------------------------------------------------

  void setName(String v) => _change(() => name = v);
  void setDescription(String v) => description = v;
  void setAddress(String v) => _change(() => address = v);
  void setHours(String v) => hours = v;
  void setLocation(double lat, double lng) => _change(() {
        latitude = lat;
        longitude = lng;
      });

  /// Bỏ hoặc thêm một chủ đề; đã đủ [maxTopics] thì không thêm và trả về false.
  bool toggleTopic(String id) {
    if (!_topics.remove(id)) {
      if (_topics.length >= maxTopics) return false;
      _topics.add(id);
    }
    _notify();
    return true;
  }

  void addItem() => _change(() => _menu.add(MenuDraft()));
  void setItemName(int i, String v) => _change(() => _menu[i].name = v);
  void setItemPrice(int i, String v) => _change(() => _menu[i].price = v);
  void removeItem(int i) => _change(() {
        _menu.removeAt(i);
        formVersion++;
      });

  // Ảnh do màn hình chọn và tải lên; ViewModel chỉ giữ trạng thái và kết quả.

  void startCoverUpload() => _change(() => coverUploading = true);

  /// [url] là null khi người dùng huỷ hoặc tải lỗi: giữ ảnh bìa cũ.
  void finishCoverUpload(String? url, [String? thumb]) => _change(() {
        coverUploading = false;
        if (url == null) return;
        coverUrl = url;
        thumbUrl = thumb;
      });

  void startItemPhotoUpload(int i) => _change(() => photoUploadingFor = i);

  void finishItemPhotoUpload(int i, String? url) => _change(() {
        // Món có thể đã bị xoá trong lúc tải.
        if (url != null && i < _menu.length) _menu[i].photoUrl = url;
        photoUploadingFor = -1;
      });

  Future<void> _loadExisting() async {
    try {
      final s = await _repo.detail(editingId!);
      if (_disposed) return;
      name = s.name;
      description = s.description;
      address = s.address;
      hours = s.hours;
      coverUrl = s.coverUrl;
      thumbUrl = s.thumbUrl;
      latitude = s.latitude;
      longitude = s.longitude;
      _topics
        ..clear()
        ..addAll(s.topics);
      guessedTopics = s.topics.isEmpty ? s.tags : const [];
      _menu
        ..clear()
        ..addAll([for (final m in s.menu) MenuDraft(m.name, m.price.round().toString(), m.photoUrl)]);
      formVersion++;
      _notify();
    } catch (_) {
      // Không tải được thì form để trống; người dùng vẫn nhập và lưu được.
    }
  }

  // ---- gửi ------------------------------------------------------------------------------------

  /// Nội dung gửi lên API.
  Map<String, dynamic> get payload => {
        'name': name.trim(),
        'description': description.trim(),
        'address': address.trim(),
        'hours': hours.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'cover_url': coverUrl,
        'thumb_url': thumbUrl,
        'topics': _topics,
        'menu': [
          for (final m in _menu) {'name': m.name.trim(), 'price': double.tryParse(m.price) ?? 0, 'photo_url': m.photoUrl},
        ],
      };

  /// Tạo hoặc lưu cửa hàng. Trả về cửa hàng đã lưu, hoặc null nếu form chưa hợp lệ hay server từ chối.
  Future<Shop?> submit() async {
    if (!canSubmit || busy) return null;
    busy = true;
    error = null;
    _notify();
    try {
      return editing ? await _repo.update(editingId!, payload) : await _repo.create(payload);
    } catch (e) {
      error = e;
      return null;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _change(VoidCallback f) {
    f();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
