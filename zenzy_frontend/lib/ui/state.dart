import 'package:flutter/widgets.dart';

import '../data/api.dart';
import '../data/session.dart';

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
      app.offline.value = f.offline;
      _set(Ready(f.value, offline: f.offline));
    } catch (e) {
      if (gen != _generation) return;
      if (e is OfflineException) app.offline.value = true;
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

/// Tạo một [LoadVM] gắn với vòng đời của widget và dựng lại khi trạng thái đổi.
class Load<T> extends StatefulWidget {
  const Load({super.key, required this.loader, required this.builder});
  final Future<Fetched<T>> Function() loader;
  final Widget Function(BuildContext context, LoadVM<T> vm) builder;

  @override
  State<Load<T>> createState() => _LoadState<T>();
}

class _LoadState<T> extends State<Load<T>> {
  late final LoadVM<T> vm = LoadVM<T>(widget.loader);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: vm, builder: (context, _) => widget.builder(context, vm));
}

/// Dựng lại khi một trong các [ValueListenable] đổi.
class Watch extends StatelessWidget {
  const Watch(this.listenables, {super.key, required this.builder});
  final List<Listenable> listenables;
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge(listenables), builder: (c, _) => builder(c));
}
