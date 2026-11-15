import 'package:flutter/foundation.dart';

import '../../../data/api.dart';
import '../../../data/models.dart';
import '../../../data/repositories.dart' show FriendRepository;
import '../../../services/location_service.dart';
import '../data/privacy_repository.dart';
import '../data/privacy_store.dart';

enum PrivacySaveOutcome {
  saved,
  failed,

  /// Người dưới 16 tuổi: phải có phụ huynh đồng ý trước khi bật chia sẻ vị trí (NFR-20).
  guardianConsentRequired,

  /// Không gửi gì: đang lưu dở, hoặc cài đặt bị khoá vì đang ở Ghost Mode.
  ignored,
}

/// Số giờ chia sẻ có thể chọn; null là "đến khi tắt".
const shareDurations = <double?>[1, 8, 24, null];

/// Quyền riêng tư vị trí (UC-07 Ghost Mode, UC-23 người xem và thời hạn).
class PrivacyViewModel extends ChangeNotifier {
  PrivacyViewModel(
    this._repo,
    this._store,
    this._friends,
    this._location, {
    DateTime Function() now = DateTime.now,
  }) : _now = now {
    _store.privacy.addListener(_notify);
    _init();
  }

  final PrivacyRepository _repo;
  final PrivacyStore _store;
  final FriendRepository _friends;
  final LocationService _location;
  final DateTime Function() _now;

  bool hasPermission = true;
  bool busy = false;
  List<FriendItem> friends = const [];

  /// Lỗi của lần lưu gần nhất, null nếu thành công.
  Object? error;

  bool _disposed = false;

  Privacy get privacy => _store.privacy.value;
  bool get ghost => privacy.ghostMode;

  Future<void> _init() async {
    _location.hasLocationPermission().then((ok) {
      hasPermission = ok;
      _notify();
    });
    // Hai phần dưới chỉ làm mới dữ liệu đang hiện; lỗi thì giữ nguyên cái đang có.
    _repo.get().then((p) {
      if (!_disposed) _store.setPrivacy(p);
    }, onError: (_) {});
    _friends.friends().then((f) {
      friends = f.value.items;
      _notify();
    }, onError: (_) {});
  }

  /// Những người bạn đang bị ẩn vị trí.
  List<FriendItem> get hiddenFriends => [
        for (final f in friends)
          if (privacy.hiddenFrom.contains(f.user.id)) f,
      ];

  /// Mục của [shareDurations] ứng với thời hạn đang đặt.
  int get durationIndex {
    final until = DateTime.tryParse(privacy.shareUntil ?? '');
    if (until == null) return shareDurations.length - 1;
    final left = until.difference(_now()).inSeconds;
    for (var i = 0; i < shareDurations.length; i++) {
      final h = shareDurations[i];
      if (h != null && left <= h * 3600 + 60) return i;
    }
    return shareDurations.length - 1;
  }

  // ---- thao tác -------------------------------------------------------------------------------

  /// Bật / tắt Ghost Mode (SEQ-02).
  Future<PrivacySaveOutcome> setGhostMode(bool on) => _save({'ghost_mode': on});

  Future<PrivacySaveOutcome> setSharing(bool on) async {
    if (ghost) return PrivacySaveOutcome.ignored;
    if (on && privacy.guardianConsentRequired) return PrivacySaveOutcome.guardianConsentRequired;
    return _save({'sharing_enabled': on, 'ghost_mode': false});
  }

  /// [audience] là `FRIENDS` hoặc `CLOSE_FRIENDS`.
  Future<PrivacySaveOutcome> setAudience(String audience) async {
    if (ghost) return PrivacySaveOutcome.ignored;
    return _save({'audience': audience});
  }

  /// Chọn thời hạn chia sẻ theo vị trí trong [shareDurations]; việc này cũng bật chia sẻ.
  Future<PrivacySaveOutcome> setDuration(int index) async {
    if (ghost) return PrivacySaveOutcome.ignored;
    final h = shareDurations[index];
    final until = h == null ? null : _now().toUtc().add(Duration(seconds: (h * 3600).round())).toIso8601String();
    return _save({'share_until': until, 'sharing_enabled': true});
  }

  Future<PrivacySaveOutcome> setPrecise(bool on) async {
    if (ghost) return PrivacySaveOutcome.ignored;
    return _save({'precise': on});
  }

  Future<PrivacySaveOutcome> setDiscoverable(bool on) => _save({'discoverable': on});

  Future<PrivacySaveOutcome> setHiddenFrom(Iterable<String> userIds) => _save({'hidden_from': userIds.toList()});

  /// Xin quyền vị trí; true nếu được cấp.
  Future<bool> requestPermission() async {
    final ok = await _location.requestLocationPermission();
    hasPermission = ok;
    _notify();
    return ok;
  }

  Future<PrivacySaveOutcome> _save(Map<String, dynamic> fields) async {
    if (busy) return PrivacySaveOutcome.ignored;
    busy = true;
    error = null;
    _notify();
    try {
      _store.setPrivacy(await _repo.update(fields));
      return PrivacySaveOutcome.saved;
    } catch (e) {
      if (e is ApiException && e.code == 'GUARDIAN_CONSENT_REQUIRED') return PrivacySaveOutcome.guardianConsentRequired;
      error = e;
      return PrivacySaveOutcome.failed;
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
    _store.privacy.removeListener(_notify);
    super.dispose();
  }
}
