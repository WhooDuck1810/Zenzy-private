import 'package:flutter/widgets.dart';

import '../core/state/load_state.dart';
import '../data/api.dart';

export '../core/state/load_state.dart';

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
