import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../../../models/lat_lon.dart';
import '../../../services/location_service.dart';
import '../../privacy/data/privacy_repository.dart';
import '../../privacy/data/privacy_store.dart';
import '../data/map_repository.dart';

enum NearbyPhase {
  /// Đang ở Ghost Mode: không hiện ai, mời tắt Ghost Mode.
  ghost,
  loading,
  failed,
  ready,
}

/// Danh sách bạn bè đang chia sẻ vị trí quanh người dùng, gần nhất trước.
class NearbyViewModel extends ChangeNotifier {
  NearbyViewModel(this._repo, this._location, this._privacy, this._privacyRepo) {
    _nearby = LoadVM<Nearby>(() {
      final c = _location.center;
      return _repo.nearby(c.latitude, c.longitude, types: 'friends');
    })
      ..addListener(notifyListeners);
    _privacy.privacy.addListener(notifyListeners);
  }

  final MapRepository _repo;
  final LocationService _location;
  final PrivacyStore _privacy;
  final PrivacyRepository _privacyRepo;
  late final LoadVM<Nearby> _nearby;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  NearbyPhase get phase {
    if (_privacy.privacy.value.ghostMode) return NearbyPhase.ghost;
    return switch (_nearby.state) {
      Loading<Nearby>() => NearbyPhase.loading,
      Failed<Nearby>() => NearbyPhase.failed,
      Ready<Nearby>() => NearbyPhase.ready,
    };
  }

  /// Dữ liệu đang hiện lấy từ bộ nhớ đệm vì mất mạng (NFR-05).
  bool get offline => switch (_nearby.state) { Ready<Nearby>(:final offline) => offline, _ => false };

  double distanceTo(FriendLocation f) => LatLon(f.latitude, f.longitude).distanceTo(_location.center);

  /// Bạn bè đang hiện, gần nhất trước.
  List<FriendLocation> get friends =>
      [...?_nearby.value?.friends]..sort((a, b) => distanceTo(a).compareTo(distanceTo(b)));

  Future<void> reload() => _nearby.reload();

  /// Tắt Ghost Mode rồi tải lại danh sách (UC-07).
  Future<bool> leaveGhostMode() async {
    error = null;
    try {
      _privacy.setPrivacy(await _privacyRepo.update({'ghost_mode': false}));
      _nearby.reload();
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  @override
  void dispose() {
    _privacy.privacy.removeListener(notifyListeners);
    _nearby.dispose();
    super.dispose();
  }
}
