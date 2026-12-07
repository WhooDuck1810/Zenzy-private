import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/time.dart';
import '../../map/view/widgets/place_visuals.dart';
import '../../../ui/shell.dart';
import '../../../ui/state.dart';
import '../../interests/interests.dart';
import '../../report/view/report_sheet.dart';
import '../viewmodel/profile_view_model.dart';
import '../../notifications/view/notification_permission.dart';

/// Hồ sơ (UC-02 xem, UC-05 thao tác xã hội) — Figma 13. Hồ sơ của chính mình hay của người khác.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, this.userId});
  final String? userId;
  @override
  Widget build(BuildContext context) => Watch([app.me], builder: (context) {
        final me = app.me.value;
        if (userId == null || userId == me?.id) return const _SelfProfile();
        return _OtherProfile(userId!);
      });
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, [this.onTap]);
  final int value;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Bx(onTap: onTap, child: Col([T('$value', 16, Z.navy, w: extraBold), T(label, 12, Z.purple)], gap: 4, cross: CrossAxisAlignment.center, fill: true)),
      );
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader(this.user, this.bio, {this.onSettings, this.onBack});
  final PublicUser user;
  final String bio;
  final VoidCallback? onSettings;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Col([
        Bx(
          w: double.infinity,
          h: 140,
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1A3F), Color(0xFF12122B)]),
          child: Col([
            const StatusBarSpace(darkIcons: false),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Rw([
                onBack != null ? IconBtn('s07/arrow_left', 'Back', onBack!, bg: Z.white) : const SizedBox(width: 48),
                if (onSettings != null) IconBtn('s13/settings', 'Settings', onSettings!, bg: Z.white),
              ], fill: true, main: MainAxisAlignment.spaceBetween),
            ),
          ], fill: true),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Col([
            Transform.translate(
              offset: const Offset(0, -45),
              child: Bx(w: 92, h: 92, circle: true, bg: Z.white, border: Z.line, bw: 2, align: Alignment.center, child: Avatar(user, 84)),
            ),
            Transform.translate(
              offset: const Offset(0, -35),
              child: Col([
                T(user.displayName, 22, Z.navy, w: extraBold),
                T('@${user.username}', 13, Z.secondary),
                if (bio.trim().isNotEmpty) T(bio, 13, Z.purple, lh: 1.45),
              ], gap: 4, fill: true),
            ),
          ], fill: true),
        ),
      ], fill: true);
}

class _PostGrid extends StatelessWidget {
  const _PostGrid(this.posts, this.empty);
  final List<Post>? posts;
  final String empty;
  @override
  Widget build(BuildContext context) {
    final list = posts;
    if (list == null) return const SkeletonList(rows: 2);
    if (list.isEmpty) return EmptyState('Nothing here yet', tr(empty), icon: 's11/pencil');
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Col([
        for (var i = 0; i < list.length; i += 3)
          Rw([
            for (final p in list.skip(i).take(3))
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Bx(
                    r: 12,
                    bg: Z.lavender,
                    clip: true,
                    onTap: () => Nav.go(PostDetailRoute(p.id)),
                    child: p.photoUrls.isNotEmpty
                        ? NetImage(p.photoUrls.first)
                        : Padding(padding: const EdgeInsets.all(10), child: T(p.text, 12, Z.navy, maxLines: 6, lh: 1.35)),
                  ),
                ),
              ),
            for (var k = list.skip(i).take(3).length; k < 3; k++) const Expanded(child: SizedBox()),
          ], gap: 8, fill: true),
      ], gap: 8, fill: true),
    );
  }
}

/// Những gì đang "sống" của mình: ai đang thấy vị trí, và sự kiện sắp tới.
class _LiveCard extends StatelessWidget {
  const _LiveCard(this.next);
  final Event? next;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: app.privacy,
        builder: (context, p, _) {
          final sharing = p.sharingEnabled && !p.ghostMode;
          final e = next;
          return Bx(
            w: double.infinity,
            r: 16,
            bg: Z.lavender,
            pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Col([
              Bx(
                minH: 52,
                onTap: () => Nav.go(const PrivacyRoute()),
                child: Rw([
                  Bx(
                    w: 36,
                    h: 36,
                    circle: true,
                    bg: sharing ? mint : Z.white,
                    align: Alignment.center,
                    child: Svg(p.ghostMode ? 's05/ghost' : 's09/map_pin', w: 18, h: 18, tint: sharing ? green : Z.purple),
                  ),
                  Expanded(
                    child: Col([
                      T(p.ghostMode ? 'Ghost mode on' : (sharing ? 'Sharing your location' : "You're not sharing your location"), 13, Z.navy, w: bold),
                      T(
                          !sharing
                              ? tr(p.ghostMode ? 'Nobody sees your location' : 'Choose who can see you and for how long.')
                              : [
                                  tr(p.audience == 'CLOSE_FRIENDS' ? 'Close Friends' : 'Friends'),
                                  p.shareUntil == null ? tr('Until you turn it off') : '${tr('Until')} ${Time.clock(p.shareUntil)}',
                                ].join(' · '),
                          12,
                          Z.secondary),
                    ], gap: 2),
                  ),
                ], gap: 10, fill: true),
              ),
              if (e != null)
                Bx(
                  minH: 52,
                  onTap: () => Nav.go(EventDetailRoute(e.id)),
                  child: Rw([
                    PlaceThumb.event(e, 36),
                    Expanded(
                      child: Col([
                        T(e.title, 13, Z.navy, w: bold, maxLines: 1),
                        T(e.isLive ? tr('Happening right now') : Time.range(e.startTime, e.endTime), 12, Z.secondary, maxLines: 1),
                      ], gap: 2),
                    ),
                  ], gap: 10, fill: true),
                ),
            ], fill: true),
          );
        },
      );
}

/// Hồ sơ của chính mình. Chỉ vẽ giao diện; trạng thái nằm ở [ProfileViewModel].
class _SelfProfile extends StatefulWidget {
  const _SelfProfile();
  @override
  State<_SelfProfile> createState() => _SelfProfileState();
}

class _SelfProfileState extends State<_SelfProfile> {
  late final vm = ProfileViewModel(app, app.posts, events: app.events);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final m = vm.me;
          return TabScaffold(ZTab.profile, [
            if (m == null)
              const SkeletonList()
            else
              Expanded(
                child: ColoredBox(
                  color: Z.white,
                  child: SingleChildScrollView(
                    child: Col([
                      _ProfileHeader(m.asPublic(), m.bio, onSettings: () => Nav.go(const SettingsRoute())),
                      Transform.translate(
                        offset: const Offset(0, -20),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Col([
                            Bx(
                              w: double.infinity,
                              r: 12,
                              border: Z.line,
                              pad: const EdgeInsets.symmetric(vertical: 12),
                              child: Rw([
                                _Stat(m.friendsCount, tr('Friends'), () => Nav.go(const FriendsRoute(0))),
                                _Stat(m.eventsJoined, tr('Events joined'), () => Nav.go(const MyEventsRoute())),
                                _Stat(m.postsCount, tr('Posts')),
                              ], fill: true),
                            ),
                            _LiveCard(vm.nextEvent),
                            _Interests(m.interests),
                            SecondaryButton(tr('Edit Profile'), () => Nav.go(const EditProfileRoute()), icon: 's11/pencil'),
                            Rw([
                              Expanded(child: SecondaryButton(tr('Friends'), () => Nav.go(const FriendsRoute(0)), icon: 's03/users')),
                              Expanded(child: SecondaryButton(tr('Events'), () => Nav.go(const MyEventsRoute()), icon: 's03/calendar_check')),
                              Expanded(child: SecondaryButton(tr('Shop'), () => Nav.go(const MyShopsRoute()), icon: 'shop/store')),
                            ], gap: 8, fill: true),
                          ], gap: 12, fill: true),
                        ),
                      ),
                      Tabs([tr('Posts'), tr('Saved')], vm.tab.index, (i) => vm.selectTab(ProfileTab.values[i])),
                      _PostGrid(vm.posts, vm.tab == ProfileTab.posts ? 'Your posts will appear here.' : 'Posts you save will appear here.'),
                    ], fill: true),
                  ),
                ),
              ),
          ]);
        },
      );
}

/// Hồ sơ của người khác kèm thao tác xã hội. Trạng thái nằm ở [UserProfileViewModel].
class _OtherProfile extends StatefulWidget {
  const _OtherProfile(this.id);
  final String id;
  @override
  State<_OtherProfile> createState() => _OtherProfileState();
}

class _OtherProfileState extends State<_OtherProfile> {
  late final vm = UserProfileViewModel(app.users, app.friends, app.posts, app.chat, widget.id);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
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

  Future<void> _message(UserProfile u) async {
    final c = await vm.openChat();
    if (c != null) {
      Nav.go(ConversationRoute(c.id, u.user.displayName, otherUserId: widget.id));
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  void _menu(UserProfile u) {
    showSheet<void>((context, _) => Col([
          T(u.user.displayName, 18, Z.navy, w: bold),
          if (u.friendshipStatus == 'FRIENDS')
            SettingRow(tr('Unfriend'), icon: 's03/user', onTap: () {
              closeSheet(context);
              _run(vm.removeFriend());
            }),
          if (u.friendshipStatus != 'BLOCKED')
            SettingRow(tr('Block'),
                subtitle: tr("They won't see your location, profile or events, and can't message you."),
                icon: 's05/eye_off',
                danger: true, onTap: () async {
              closeSheet(context);
              if (await showConfirm(tr('Block this user?'), tr('Your friendship ends. Unblocking later does not make you friends again.'), tr('Block'))) {
                _run(vm.block(), ok: 'Blocked');
              }
            }),
          SettingRow(tr('Report user'), icon: 's07/shield_check', danger: true, onTap: () {
            closeSheet(context);
            showReport('USER', widget.id);
          }),
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: switch (vm.state) {
            Loading() => const Col([TopBar('Profile', onBack: Nav.back), SkeletonList()], fill: true),
            Failed() => Col([
                const TopBar('Profile', onBack: Nav.back),
                EmptyState('User not found', tr('This profile is not available.'), icon: 's03/user'),
              ], fill: true),
            Ready(value: final u) => SingleChildScrollView(
                child: Col([
                  _ProfileHeader(u.user, u.bio, onSettings: () => _menu(u), onBack: Nav.back),
                  Transform.translate(
                    offset: const Offset(0, -20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Col([
                        Bx(
                          w: double.infinity,
                          r: 12,
                          border: Z.line,
                          pad: const EdgeInsets.symmetric(vertical: 12),
                          child: Rw([_Stat(u.friendsCount, tr('Friends')), _Stat(u.eventsJoined, tr('Events joined')), _Stat(u.postsCount, tr('Posts'))],
                              fill: true),
                        ),
                        ..._socialActions(u),
                      ], gap: 12, fill: true),
                    ),
                  ),
                  if (u.friendshipStatus != 'BLOCKED') ...[Tabs([tr('Posts')], 0, (_) {}), _PostGrid(vm.posts, 'No posts yet.')],
                  const NavBarSpace(),
                ], fill: true),
              ),
          },
        ),
      );

  List<Widget> _socialActions(UserProfile u) => switch (u.friendshipStatus) {
        'FRIENDS' => [
            Rw([
              Expanded(child: PrimaryButton(tr('Message'), () => _message(u), icon: 's09/message_circle')),
              Expanded(
                child: SecondaryButton(tr(u.closeFriend ? 'Close friend ✓' : 'Add to close friends'), () => _run(vm.toggleCloseFriend(u)),
                    color: u.closeFriend ? Z.coral : Z.navy),
              ),
            ], gap: 8, fill: true),
          ],
        'PENDING_OUTGOING' => [SecondaryButton(tr('Request sent · Cancel'), () => _run(vm.removeFriend()))],
        'PENDING_INCOMING' => [
            Rw([
              Expanded(child: PrimaryButton(tr('Accept'), () => _run(vm.respond(u, true)))),
              Expanded(child: SecondaryButton(tr('Decline'), () => _run(vm.respond(u, false)))),
            ], gap: 8, fill: true),
          ],
        'BLOCKED' => [SecondaryButton(tr('Unblock'), () => _run(vm.unblock()), color: Z.coral)],
        _ => [PrimaryButton(tr('Add friend'), () => _run(vm.addFriend(), ok: 'Friend request sent'), icon: 's03/users')],
      };
}

/// Sở thích của chính mình: chạm để sửa. Chưa có thì mời chọn (bản đồ dùng chúng để lọc).
class _Interests extends StatelessWidget {
  const _Interests(this.ids);
  final List<String> ids;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        onTap: () => Nav.go(const InterestsRoute()),
        child: ids.isEmpty
            ? const Rw([
                Svg('s08/star', w: 16, h: 16),
                Expanded(child: T('Add your interests to see matching events and shops first', 12, Z.purple, w: semiBold)),
                T('Add', 12, Z.coral, w: bold),
              ], gap: 8, fill: true)
            : Wrap(spacing: 6, runSpacing: 6, children: [for (final id in ids) Tag(tr(interestLabel(id)))]),
      );
}
