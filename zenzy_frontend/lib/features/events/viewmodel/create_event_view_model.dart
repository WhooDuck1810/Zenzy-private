import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../data/event_repository.dart';

/// Loại sự kiện mà API nhận, theo thứ tự hiện trên form.
const eventTypeCodes = ['EVENT', 'SPORTS', 'STUDY', 'OTHER'];

/// Số giờ một live pin có thể tồn tại.
const liveDurations = [1, 2, 4, 8];

/// Form tạo hoặc sửa sự kiện / live pin (UC-11, SEQ-03): giữ dữ liệu nhập, kiểm tra hợp lệ và gửi lên
/// server. Idempotency key giữ nguyên qua các lần thử lại để không bao giờ tạo trùng (NFR-06).
class CreateEventViewModel extends ChangeNotifier {
  CreateEventViewModel(
    this._repo, {
    this.editingId,
    required this.live,
    required this.latitude,
    required this.longitude,
    DateTime Function() now = DateTime.now,
  }) : _now = now {
    final t = _now().add(const Duration(days: 1));
    start = DateTime(t.year, t.month, t.day, 17, 0);
    end = DateTime(t.year, t.month, t.day, 18, 30);
    _key = _repo.newKey();
    if (editing) _loadExisting();
  }

  final EventRepository _repo;
  final DateTime Function() _now;

  /// Id của sự kiện đang sửa; null khi tạo mới.
  final String? editingId;
  bool get editing => editingId != null;

  bool live;
  String title = '';
  String description = '';
  String placeName = '';

  /// Chữ người dùng gõ ở ô "số người tối đa"; trống nghĩa là không giới hạn.
  String maxText = '';
  int typeIndex = 0;
  bool everyone = true;
  int durationHours = 1;
  late DateTime start;
  late DateTime end;
  double latitude;
  double longitude;

  /// Ảnh sự kiện và bản thu nhỏ cho ghim bản đồ; null khi không có ảnh.
  String? coverUrl;
  String? thumbUrl;
  bool coverUploading = false;

  /// Người dùng đã đổi hoặc bỏ ảnh. Khi sửa, chỉ gửi ảnh nếu nó đổi, để không xoá nhầm ảnh đang có.
  bool _coverChanged = false;

  /// Người dùng đã tự chọn điểm trên bản đồ (không thì là vị trí hiện tại).
  bool placePicked = false;

  bool busy = false;

  /// Lỗi của lần gửi gần nhất; dữ liệu đã nhập được giữ lại để thử lại (UC-11).
  Object? error;

  late String _key;
  bool _disposed = false;

  // ---- kiểm tra hợp lệ ------------------------------------------------------------------------

  bool get titleValid {
    final n = title.trim().length;
    return n >= 3 && n <= 80;
  }

  /// Chỉ báo lỗi tiêu đề khi người dùng đã gõ gì đó.
  bool get showTitleError => title.isNotEmpty && !titleValid;

  int? get maxParticipants => int.tryParse(maxText);

  bool get maxValid {
    if (maxText.isEmpty) return true;
    final m = maxParticipants;
    return m != null && m >= 1 && m <= 1000;
  }

  /// Live pin tự tính giờ kết thúc; sự kiện có lịch thì kết thúc phải sau bắt đầu.
  bool get timesValid => live || end.isAfter(start);

  bool get canSubmit => titleValid && maxValid && timesValid && !busy && !coverUploading;

  // ---- nhập liệu ------------------------------------------------------------------------------

  void setLive(bool v) => _change(() => live = v);
  void setType(int i) => _change(() => typeIndex = i);
  void setTitle(String v) => _change(() => title = v);
  void setDescription(String v) => description = v;
  void setPlaceName(String v) => placeName = v;
  void setMaxText(String v) => _change(() => maxText = v);
  void setEveryone(bool v) => _change(() => everyone = v);
  void setDurationHours(int h) => _change(() => durationHours = h);
  void setStart(DateTime v) => _change(() => start = v);
  void setEnd(DateTime v) => _change(() => end = v);
  void setLocation(double lat, double lng) => _change(() {
        latitude = lat;
        longitude = lng;
        placePicked = true;
      });

  // Ảnh do màn hình chọn và tải lên; ViewModel chỉ giữ trạng thái và kết quả.

  void startCoverUpload() => _change(() => coverUploading = true);

  /// [url] là null khi người dùng huỷ hoặc tải lỗi: giữ ảnh cũ.
  void finishCoverUpload(String? url, [String? thumb]) => _change(() {
        coverUploading = false;
        if (url == null) return;
        coverUrl = url;
        thumbUrl = thumb;
        _coverChanged = true;
      });

  void removeCover() => _change(() {
        coverUrl = null;
        thumbUrl = null;
        _coverChanged = true;
      });

  void _change(VoidCallback f) {
    f();
    _notify();
  }

  Future<void> _loadExisting() async {
    try {
      final e = await _repo.detail(editingId!);
      if (_disposed) return;
      title = e.title;
      description = e.description;
      placeName = e.placeName;
      final i = eventTypeCodes.indexOf(e.type);
      typeIndex = i < 0 ? 0 : i;
      everyone = e.audience == 'EVERYONE';
      maxText = e.maxParticipants?.toString() ?? '';
      live = e.isLive;
      latitude = e.latitude;
      longitude = e.longitude;
      placePicked = true;
      if (!_coverChanged) {
        coverUrl = e.coverUrl;
        thumbUrl = e.thumbUrl;
      }
      start = DateTime.tryParse(e.startTime)?.toLocal() ?? start;
      end = DateTime.tryParse(e.endTime)?.toLocal() ?? end;
      _notify();
    } catch (_) {
      // Không tải được thì form để trống; người dùng vẫn sửa và lưu được.
    }
  }

  // ---- gửi ------------------------------------------------------------------------------------

  /// Nội dung gửi lên API. Thời gian luôn ở UTC (NFR-19).
  Map<String, dynamic> get payload => {
        'title': title.trim(),
        'type': eventTypeCodes[typeIndex],
        'description': description.trim(),
        'place_name': placeName.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'audience': everyone ? 'EVERYONE' : 'CLOSE_FRIENDS',
        'max_participants': maxParticipants,
        if (_coverChanged) 'cover_url': coverUrl,
        if (_coverChanged) 'thumb_url': thumbUrl,
        if (live && !editing) 'end_time': _now().toUtc().add(Duration(hours: durationHours)).toIso8601String(),
        if (!live) 'start_time': start.toUtc().toIso8601String(),
        if (!live) 'end_time': end.toUtc().toIso8601String(),
      };

  /// Tạo hoặc lưu sự kiện. Trả về sự kiện đã lưu, hoặc null nếu form chưa hợp lệ hay server từ chối
  /// (khi đó xem [error]).
  Future<Event?> submit() async {
    if (!canSubmit) return null;
    busy = true;
    error = null;
    _notify();
    try {
      final saved = editing ? await _repo.update(editingId!, payload) : await _repo.create(payload, _key);
      _key = _repo.newKey();
      return saved;
    } catch (e) {
      error = e;
      return null;
    } finally {
      busy = false;
      _notify();
    }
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
