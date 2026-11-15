import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../../friends/data/friend_repository.dart';

/// Danh sách người đã chặn (UC-05). Bỏ chặn không khôi phục lại tình bạn.
class BlocklistViewModel extends ChangeNotifier {
  BlocklistViewModel(this._repo) {
    _blocks = LoadVM<List<BlockItem>>(() async => online(await _repo.blocks()))..addListener(notifyListeners);
  }

  final FriendRepository _repo;
  late final LoadVM<List<BlockItem>> _blocks;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Ui<List<BlockItem>> get state => _blocks.state;

  Future<void> reload() => _blocks.reload();

  Future<bool> unblock(String userId) async {
    error = null;
    try {
      await _repo.unblock(userId);
      _blocks.reload(silent: true);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  @override
  void dispose() {
    _blocks.dispose();
    super.dispose();
  }
}
