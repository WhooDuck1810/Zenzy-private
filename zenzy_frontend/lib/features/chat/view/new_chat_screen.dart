import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/new_chat_view_model.dart';

/// Bắt đầu chat 1-1 với một người bạn, hoặc tạo nhóm bạn bè.
/// Chỉ vẽ giao diện; lựa chọn và việc tạo hội thoại nằm ở [NewChatViewModel].
class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key, this.draft = ''});

  /// Tin soạn sẵn cho cuộc trò chuyện sắp mở (rủ bạn tới một cửa hàng).
  final String draft;
  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  late final vm = NewChatViewModel(app.chat, app.friends);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _tapFriend(FriendItem f) async {
    if (vm.group) return vm.toggle(f.user.id);
    final c = await vm.openDirect(f.user.id);
    if (c != null) {
      Nav.replace(ConversationRoute(c.id, f.user.displayName, otherUserId: f.user.id, draft: widget.draft));
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  Future<void> _createGroup() async {
    final c = await vm.createGroup();
    if (c != null) {
      Nav.replace(ConversationRoute(c.id, c.name ?? vm.groupName, draft: widget.draft));
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: Col([
            TopBar(widget.draft.isEmpty ? 'New message' : 'Invite a friend', onBack: Nav.back),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Segmented([tr('Direct'), tr('Group')], vm.group ? 1 : 0, (i) => vm.setGroup(i == 1)),
            ),
            if (vm.group)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Field(vm.groupName, vm.setGroupName, 'Group name', maxLength: 60)),
            ...switch (vm.state) {
              Loading() => [const SkeletonList()],
              Failed(:final error) => [ErrorState(errorText(error), vm.reload)],
              Ready() => [
                  if (vm.friends.isEmpty)
                    EmptyState('No friends yet', tr('You can chat with accepted friends.'),
                        action: tr('Find friends'), icon: 's03/users', onAction: () => Nav.go(const FriendsRoute(2))),
                  Expanded(
                    child: ListView(padding: EdgeInsets.zero, children: [
                      for (final f in vm.friends)
                        Bx(
                          minH: 60,
                          pad: const EdgeInsets.symmetric(horizontal: 20),
                          onTap: () => _tapFriend(f),
                          child: Rw([
                            Avatar(f.user, 42),
                            Expanded(child: Col([T(f.user.displayName, 14, Z.navy, w: bold), T('@${f.user.username}', 11, Z.secondary)])),
                            if (vm.group)
                              Bx(
                                w: 24,
                                h: 24,
                                r: 12,
                                bg: vm.isChosen(f.user.id) ? Z.coral : Z.white,
                                border: Z.coral,
                                align: Alignment.center,
                                child: vm.isChosen(f.user.id) ? const Svg('s07/check', w: 14, h: 14, tint: Z.white) : null,
                              ),
                          ], gap: 12, fill: true),
                        ),
                    ]),
                  ),
                  if (vm.group)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Col([
                        PrimaryButton('${tr('Create group')} (${vm.chosenCount})', _createGroup, enabled: vm.canCreateGroup),
                        const NavBarSpace(),
                      ], fill: true),
                    ),
                ],
            },
          ], fill: true, max: true),
        ),
      );
}
