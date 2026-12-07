import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/design/nearby_design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/time.dart';
import '../viewmodel/nearby_view_model.dart';
import 'map_helpers.dart';

/// Nearby: danh sách bạn bè đang hiện (Figma 04 đang tải · 05 ghost mode · 06 lỗi kết nối).
/// Chỉ vẽ giao diện; trạng thái nằm ở [NearbyViewModel].
class NearbyPage extends StatefulWidget {
  const NearbyPage({super.key});
  @override
  State<NearbyPage> createState() => _NearbyPageState();
}

class _NearbyPageState extends State<NearbyPage> {
  late final vm = NearbyViewModel(app.map, app, app, app.privacyRepo);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _leaveGhost() async {
    if (!await vm.leaveGhostMode() && vm.error != null) toast(errorText(vm.error!));
  }

  Widget _design(NearbyState state, VoidCallback onPrimary) =>
      NearbyScreen(state, onPrimary: onPrimary, onPrivacy: () => Nav.go(const PrivacyRoute()), onTab: Nav.tab, onAdd: showCreateChooser);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => switch (vm.phase) {
          NearbyPhase.ghost => _design(NearbyState.ghost, _leaveGhost),
          NearbyPhase.loading => _design(NearbyState.loading, () {}),
          NearbyPhase.failed => _design(NearbyState.error, vm.reload),
          NearbyPhase.ready => _list(),
        },
      );

  Widget _list() {
    final friends = vm.friends;
    return TabScaffold(ZTab.map, [
      TopBar('Nearby', onBack: Nav.back, subtitle: tr('Your people, a little closer.'), actions: [
        IconBtn('s04/sliders_horizontal', 'Location privacy', () => Nav.go(const PrivacyRoute()), tint: Z.purple),
      ]),
      OfflineAware(vm.offline, vm.reload),
      if (friends.isEmpty)
        Expanded(
          child: SingleChildScrollView(
            child: EmptyState('A little quiet here', tr('None of your friends are sharing their location right now.'),
                action: tr('Find friends'), icon: 's03/users', onAction: () => Nav.go(const FriendsRoute(2))),
          ),
        )
      else
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
            gap(10),
            const T('Around you', 18, Z.navy, w: extraBold),
            gap(10),
            for (final f in friends) ...[
              Bx(
                w: double.infinity,
                r: 16,
                bg: Z.white,
                border: Z.line,
                pad: const EdgeInsets.all(14),
                onTap: () => showOnMap(LatLon(f.latitude, f.longitude)),
                child: Rw([
                  Avatar(f.user, 44),
                  Expanded(
                    child: Col([
                      T(f.user.displayName, 14, Z.navy, w: bold),
                      T('${tr('Last updated')} ${Time.ago(f.updatedAt)}', 12, Z.secondary),
                    ], gap: 3),
                  ),
                  T(Time.distance(vm.distanceTo(f)), 12, Z.purple, w: semiBold),
                ], gap: 12, fill: true),
              ),
              gap(10),
            ],
          ]),
        ),
    ]);
  }
}
