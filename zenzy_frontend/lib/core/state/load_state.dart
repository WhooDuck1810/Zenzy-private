import 'package:flutter/foundation.dart';

import '../../data/api.dart';

/// True khi lần tải dữ liệu gần nhất thất bại vì mất mạng (điều khiển các banner offline).
final offlineStatus = ValueNotifier(false);

/// Trạng thái của một khối dữ liệu trên màn hình (spec 4.5: đang tải, rỗng, lỗi, đã tải).
sealed class Ui<T> {
  const Ui();
}

class Loading<T> extends Ui<T> {
  const Loading();
}

class Ready<T> extends Ui<T> {
  const Ready(this.value, {this.offline = false});
  final T value;
  final bool offline;
}

class Failed<T> extends Ui<T> {
  const Failed(this.error);
  final Object error;
}

/// Giữ dữ liệu của một màn hình. [loader] trả về giá trị, có thể đánh dấu là lấy từ bộ nhớ đệm offline.
/// Không phụ thuộc widget, nên ViewModel dùng được và unit test được (spec 4.5, NFR-18).
class LoadVM<T> extends ChangeNotifier {
  LoadVM(this.loader) {
    reload();
  }

  final Future<Fetched<T>> Function() loader;
  Ui<T> state = Loading<T>();
  bool _disposed = false;
  int _generation = 0;

  T? get value => switch (state) { Ready<T>(:final value) => value, _ => null };

  Future<void> reload({bool silent = false}) async {
    if (!silent || state is! Ready<T>) _set(Loading<T>());
    final gen = ++_generation;
    try {
      final f = await loader();
      if (gen != _generation) return;
      offlineStatus.value = f.offline;
      _set(Ready(f.value, offline: f.offline));
    } catch (e) {
      if (gen != _generation) return;
      if (e is OfflineException) offlineStatus.value = true;
      final prev = state;
      _set(silent && prev is Ready<T> ? prev : Failed<T>(e));
    }
  }

  /// Thay đổi cục bộ (like, tham gia...) mà không tải lại.
  void update(T Function(T) transform) {
    final s = state;
    if (s is Ready<T>) _set(Ready(transform(s.value), offline: s.offline));
  }

  void _set(Ui<T> s) {
    if (_disposed) return;
    state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
