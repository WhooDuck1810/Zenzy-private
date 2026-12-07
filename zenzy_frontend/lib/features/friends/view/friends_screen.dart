import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/friends_view_model.dart';
import '../../notifications/view/notification_permission.dart';

/// Bạn bè (UC-05): bạn bè, lời mời, tìm người. Chỉ vẽ giao diện; danh sách, tìm kiếm và thao tác nằm ở
/// [FriendsViewModel].
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  late final vm = FriendsViewModel(app.friends, app.users, tab: FriendsTab.values[widget.initialTab.clamp(0, FriendsTab.values.length - 1)]);

  @override
  void initState() {
    super.initState();
    vm.addListener(_onChanged);
  }

  @override
  void dispose() {
    vm.removeListener(_onChanged);
    vm.dispose();
    super.dispose();
  }

  /// Tìm người bị giới hạn tần suất: báo cho người dùng một lần.
  void _onChanged() {
    final e = vm.takeSearchError();
    if (e != null) toast(errorText(e));
  }

  Future<void> _run(Future<bool> action, {String? ok}) async {
    if (await action) {
      if (ok != null) toast(tr(ok));
      // Spec 3.2: hỏi quyền thông báo sau lời mời kết bạn / yêu cầu tham gia đầu tiên (một lần).
      if (ok == 'Friend request sent') askNotificationPermission();
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  Widget _row(PublicUser u, String sub, List<Widget> trailing) => Col([
        Bx(
          w: double.infinity,
          minH: 64,
          bg: Z.white,
          pad: const EdgeInsets.symmetric(horizontal: 20),
          onTap: () => Nav.go(ProfileRoute(u.id)),
          child: Rw([
            Avatar(u, 44),
            Expanded(child: Col([T(u.displayName, 14, Z.navy, w: bold), T(sub, 12, Z.secondary)])),
            ...trailing,
          ], gap: 10, fill: true),
        ),
        const ZDivider(),
      ], fill: true);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final incoming = vm.incomingCount;
          return Screen(
            child: Col([
              TopBar('Friends', onBack: Nav.back, actions: [IconBtn('s05/eye_off', 'Blocked users', () => Nav.go(const BlocksRoute()))]),
              Tabs([tr('Friends'), tr('Requests') + (incoming > 0 ? ' ($incoming)' : ''), tr('Add friends')], vm.tab.index,
                  (i) => vm.selectTab(FriendsTab.values[i])),
              Expanded(child: switch (vm.tab) { FriendsTab.friends => _friends(), FriendsTab.requests => _pending(), FriendsTab.find => _find() }),
            ], fill: true, max: true),
          );
        },
      );

  Widget _friends() => switch (vm.friendsState) {
        Loading() => const SkeletonList(),
        Failed(:final error) => ErrorState(errorText(error), vm.reloadFriends),
        Ready() when vm.friends.isEmpty => SingleChildScrollView(
            child: EmptyState('No friends yet', tr('Search people by username to send a friend request.'),
                action: tr('Add friends'), icon: 's03/users', onAction: () => vm.selectTab(FriendsTab.find)),
          ),
        Ready() => ListView(padding: EdgeInsets.zero, children: [
            for (final f in vm.friends)
              _row(f.user, '@${f.user.username}', [
                Pill(tr(f.closeFriend ? 'Close ✓' : 'Close friend'), () => _run(vm.toggleCloseFriend(f)), filled: f.closeFriend, color: Z.purple),
              ]),
          ]),
      };

  Widget _pending() => switch (vm.pendingState) {
        Loading() => const SkeletonList(),
        Failed(:final error) => ErrorState(errorText(error), vm.reloadPending),
        Ready() when vm.pending.isEmpty => SingleChildScrollView(
            child: EmptyState('No pending requests', tr('Friend requests you send or receive appear here.'), icon: 's03/users'),
          ),
        Ready() => ListView(padding: EdgeInsets.zero, children: [
            for (final f in vm.pending)
              _row(f.user, tr(f.direction == 'INCOMING' ? 'Wants to be your friend' : 'Request sent'), [
                if (f.direction == 'INCOMING') ...[
                  Pill(tr('Decline'), () => _run(vm.decline(f)), filled: false),
                  Pill(tr('Accept'), () => _run(vm.accept(f))),
                ] else
                  Pill(tr('Cancel'), () => _run(vm.cancelRequest(f)), filled: false),
              ]),
          ]),
      };

  Widget _find() => Col([
        Padding(padding: const EdgeInsets.all(16), child: Field(vm.query, vm.setQuery, 'Search by username', icon: 's03/search', maxLength: 30)),
        if (vm.queryTooShort)
          T(tr('Type at least 3 characters of the username'), 12, Z.secondary)
        else if (vm.noResults)
          EmptyState('No results', tr('Check the username and try again.'), icon: 's03/search'),
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            for (final u in vm.results)
              _row(u.user, '@${u.user.username}', [
                Pill(tr('Add'), () => _run(vm.sendRequest(u.user.id), ok: 'Friend request sent')),
              ]),
          ]),
        ),
      ], fill: true, max: true);
}
