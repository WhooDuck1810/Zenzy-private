import 'package:flutter/foundation.dart';

import '../../../services/location_service.dart';
import '../../../data/models.dart';
import '../data/post_repository.dart';

/// Tạo (≤ 500 ký tự, tối đa 4 ảnh) hoặc sửa bài. Bị từ chối vì từ cấm (BR-01) thì giữ nguyên bản nháp;
/// idempotency key giữ nguyên qua các lần thử lại để không đăng trùng (NFR-06).
class CreatePostViewModel extends ChangeNotifier {
  CreatePostViewModel(this._repo, this._location, {this.editingId, String initialText = ''}) : text = initialText {
    _key = _repo.newKey();
  }

  static const maxLength = 500;
  static const maxPhotos = 4;

  final PostRepository _repo;
  final LocationService _location;

  /// Id của bài đang sửa; null khi tạo mới. Khi sửa chỉ đổi được chữ.
  final String? editingId;
  bool get editing => editingId != null;

  String text;
  String placeName = '';
  final _photos = <String>[];

  /// Gắn khu vực hiện tại để bài hiện trong tab Gần đây.
  bool attachLocation = false;

  bool busy = false;
  bool uploading = false;

  /// Lỗi của lần đăng gần nhất, null nếu chưa có.
  Object? error;

  /// Thông báo lỗi của lần tải ảnh gần nhất, null nếu chưa có.
  String? uploadError;

  late String _key;
  bool _disposed = false;

  List<String> get photos => List.unmodifiable(_photos);
  bool get canAddPhoto => _photos.length < maxPhotos && !uploading;
  bool get atLimit => text.length >= maxLength;

  /// Cần có chữ hoặc ảnh, và không đang đăng hay tải ảnh.
  bool get canSubmit => !busy && !uploading && (text.trim().isNotEmpty || _photos.isNotEmpty);

  void setText(String v) => _change(() => text = v);
  void setPlaceName(String v) => placeName = v;
  void setAttachLocation(bool v) => _change(() => attachLocation = v);
  void removePhotoAt(int i) => _change(() => _photos.removeAt(i));

  /// Bắt đầu chọn và tải một ảnh; false nếu đã đủ ảnh hoặc đang tải.
  bool startUpload() {
    if (!canAddPhoto) return false;
    uploading = true;
    uploadError = null;
    _notify();
    return true;
  }

  /// Kết thúc việc tải ảnh: [url] của ảnh, hoặc null nếu người dùng huỷ hay tải lỗi.
  void finishUpload(String? url, {String? errorMessage}) {
    uploading = false;
    if (url != null && _photos.length < maxPhotos) _photos.add(url);
    if (errorMessage != null) uploadError = errorMessage;
    _notify();
  }

  /// True khi bài vừa đăng / sửa đang bị giữ lại chờ admin duyệt (bộ lọc AI hoặc đang bị báo cáo).
  bool waitingForReview = false;

  /// Đăng bài mới hoặc lưu bài đang sửa. Trả về true nếu thành công.
  Future<bool> submit() async {
    if (!canSubmit) return false;
    busy = true;
    error = null;
    uploadError = null;
    _notify();
    try {
      final Post saved;
      if (editing) {
        saved = await _repo.edit(editingId!, text.trim());
      } else {
        final at = attachLocation ? _location.center : null;
        final place = placeName.trim();
        saved = await _repo.create(text.trim(), List.of(_photos), place.isEmpty ? null : place, at?.latitude, at?.longitude, _key);
        _key = _repo.newKey();
      }
      waitingForReview = saved.waitingForReview;
      return true;
    } catch (e) {
      error = e;
      return false;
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
