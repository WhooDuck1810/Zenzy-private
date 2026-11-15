import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../data/event_repository.dart';

enum MyEventsTab { hosting, joined }

/// UC-10 / UC-11: sự kiện người dùng tổ chức hoặc đã tham gia.
class EventListViewModel extends ChangeNotifier {
  EventListViewModel(EventRepository repo) {
    events = LoadVM<MyEvents>(repo.mine)..addListener(notifyListeners);
  }

  late final LoadVM<MyEvents> events;

  MyEventsTab tab = MyEventsTab.hosting;

  Ui<MyEvents> get state => events.state;

  /// Dữ liệu đang hiện lấy từ bộ nhớ đệm vì mất mạng (NFR-05).
  bool get offline => switch (events.state) { Ready<MyEvents>(:final offline) => offline, _ => false };

  void selectTab(MyEventsTab t) {
    if (tab == t) return;
    tab = t;
    notifyListeners();
  }

  /// Danh sách của tab đang chọn.
  List<Event> get visible {
    final v = events.value;
    if (v == null) return const [];
    return tab == MyEventsTab.hosting ? v.hosted : v.joined;
  }

  Future<void> reload() => events.reload();

  @override
  void dispose() {
    events.dispose();
    super.dispose();
  }
}
