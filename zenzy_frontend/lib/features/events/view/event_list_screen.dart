import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/event_list_view_model.dart';
import 'widgets/event_widgets.dart';

/// UC-10 / UC-11: sự kiện người dùng tổ chức hoặc đã tham gia.
/// Chỉ vẽ giao diện; trạng thái nằm ở [EventListViewModel].
class MyEventsPage extends StatefulWidget {
  const MyEventsPage({super.key});
  @override
  State<MyEventsPage> createState() => _MyEventsPageState();
}

class _MyEventsPageState extends State<MyEventsPage> {
  late final vm = EventListViewModel(app.events);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Stack(children: [
            Col([
              const TopBar('My events', onBack: Nav.back),
              Tabs([tr('Hosting'), tr('Joined')], vm.tab.index, (i) => vm.selectTab(MyEventsTab.values[i])),
              Expanded(
                child: switch (vm.state) {
                  Loading() => const SkeletonList(),
                  Failed(:final error) => ErrorState(errorText(error), vm.reload),
                  Ready() => _list(),
                },
              ),
            ], fill: true, max: true),
            Fab(() => Nav.go(const EventEditorRoute(live: true)), 'Create event'),
          ]),
        ),
      );

  Widget _list() {
    final hosting = vm.tab == MyEventsTab.hosting;
    final list = vm.visible;
    return Col([
      OfflineBanner(vm.offline, onRetry: vm.reload),
      Expanded(
        child: list.isEmpty
            ? SingleChildScrollView(
                child: EmptyState(
                  hosting ? 'No events yet' : 'Nothing joined yet',
                  tr(hosting
                      ? 'Create a live pin or schedule an event for your neighbourhood.'
                      : 'Find events on the map and request to join.'),
                  action: hosting ? tr('Create event') : tr('Open map'),
                  icon: 's03/calendar_check',
                  onAction: () => hosting ? Nav.go(const EventEditorRoute(live: false)) : Nav.tab(ZTab.map),
                ),
              )
            : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
                for (final e in list) ...[EventRow(e, () => Nav.go(EventDetailRoute(e.id))), gap(10)],
              ]),
      ),
    ], fill: true, max: true);
  }
}
