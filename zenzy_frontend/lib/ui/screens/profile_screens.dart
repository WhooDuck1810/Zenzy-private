import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/google_auth.dart';
import '../../data/api.dart' show ApiException, online;
import '../../data/models.dart';
import '../../data/realtime.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/bottom_nav.dart';
import '../design/design.dart';
import '../i18n.dart';
import '../nav.dart';
import '../../core/utils/validators.dart' show validEmail;
import '../shell.dart';
import '../state.dart';
import '../time.dart';
import '../../features/report/view/report_sheet.dart';

// ---------------------------------------------------------------------------------------------
// Thông báo (UC-22) — Figma 12
// ---------------------------------------------------------------------------------------------

(String, Color) _iconOf(AppNotification n) => switch (n.type) {
      'CHAT_MESSAGE' => ('s12/message_circle', blush),
      'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' => ('s12/calendar', sky),
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => ('s03/users', mint),
      'SHOP_REVIEW' => ('s12/ticket', peach),
      _ => ('s07/shield_check', Z.lavender),
    };

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final vm = LoadVM<NotificationPage>(app.notifications.list);
  StreamSubscription<RtEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = app.realtime.events.listen((e) {
      if (e is NewNotification) vm.reload(silent: true);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    vm.dispose();
    super.dispose();
  }

  void _open(AppNotification n) {
    app.notifications.read(n.id).catchError((_) {});
    vm.update((p) => p.withItems([for (final x in p.items) x.id == n.id ? x.markRead() : x]));
    final data = <String, String>{'type': n.type};
    for (final k in ['event_id', 'conversation_id', 'user_id', 'shop_id']) {
      final v = n.field(k);
      if (v != null) data[k] = v;
    }
    if (n.type == 'EVENT_JOIN_REQUEST') data.remove('user_id');
    openFromNotification(data);
  }

  @override
  Widget build(BuildContext context) => TabScaffold(null, [
        HeaderTitle('Notifications', actions: [
          IconBtn('s13/settings', 'Notification settings', () => Nav.go(const NotificationSettingsRoute()), bg: Z.canvas),
        ]),
        Bx(
          w: double.infinity,
          bg: Z.white,
          pad: const EdgeInsets.symmetric(horizontal: 24),
          align: Alignment.centerRight,
          child: Bx(
            minH: 40,
            align: Alignment.center,
            onTap: () async {
              try {
                await app.notifications.readAll();
                app.markNotificationsRead();
                vm.reload(silent: true);
              } catch (_) {}
            },
            child: const T('Mark all read', 13, Z.coral, w: semiBold),
          ),
        ),
        const ZDivider(),
        Expanded(
          child: ListenableBuilder(
            listenable: vm,
            builder: (context, _) => switch (vm.state) {
              Loading() => const SkeletonList(),
              Failed(:final error) => ErrorState(errorText(error), vm.reload),
              Ready(:final value, :final offline) => Col([
                  OfflineAware(offline, vm.reload),
                  Expanded(
                    child: Refreshable(
                      onRefresh: () => vm.reload(silent: true),
                      child: ListView(padding: EdgeInsets.zero, children: [
                        if (value.items.isEmpty)
                          EmptyState("You're all caught up", tr('Join requests, friend requests and moderation results will appear here.'), icon: 's10/bell'),
                        for (final n in value.items) ...[
                          Bx(
                            w: double.infinity,
                            bg: n.readAt == null ? const Color(0xFFFFFBFB) : Z.white,
                            pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            onTap: () => _open(n),
                            child: Rw([
                              Bx(w: 42, h: 42, circle: true, bg: _iconOf(n).$2, align: Alignment.center, child: Svg(_iconOf(n).$1, w: 20, h: 20, tint: _tintOf(n))),
                              Expanded(
                                child: Col([
                                  T(n.message, 13, Z.navy, w: n.readAt == null ? semiBold : medium, lh: 1.35),
                                  T(Time.ago(n.createdAt), 11, Z.secondary),
                                ], gap: 3),
                              ),
                              if (n.readAt == null) const Svg('s12/coral_dot'),
                            ], gap: 12, fill: true),
                          ),
                          const ZDivider(),
                        ],
                      ]),
                    ),
                  ),
                ], fill: true, max: true),
            },
          ),
        ),
      ]);
}

/// Icon trắng gốc của Figma cần tô màu để thấy được trên nền nhạt.
Color? _tintOf(AppNotification n) => switch (n.type) {
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => green,
      'CHAT_MESSAGE' || 'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' || 'SHOP_REVIEW' => null,
      _ => Z.purple,
    };

const _notificationTypes = [
  ('FRIEND_REQUEST', 'Friend requests'),
  ('FRIEND_ACCEPTED', 'Accepted friend requests'),
  ('EVENT_JOIN_REQUEST', 'Join requests to my events'),
  ('EVENT_REQUEST_RESULT', 'Answers to my join requests'),
  ('EVENT_UPDATE', 'Event changes and cancellations'),
  ('CHAT_MESSAGE', 'Chat messages'),
  ('SHOP_REVIEW', 'Shop review results'),
  ('MODERATION', 'Moderation results'),
  ('ACCOUNT', 'Account notices'),
];

class NotificationSettingsPage extends StatelessWidget {
  const NotificationSettingsPage({super.key});
  @override
  Widget build(BuildContext context) => Load<Map<String, bool>>(
        loader: () async => online(await app.notifications.settings()),
        builder: (context, vm) => Screen(
          child: Col([
            const TopBar('Notification settings', onBack: Nav.back),
            ...switch (vm.state) {
              Loading() => [const SkeletonList()],
              Failed(:final error) => [ErrorState(errorText(error), vm.reload)],
              Ready(:final value) => [
                  PageBody([
                    const T('Turn off a type to stop push notifications for it. The list in the app still updates.', 12, Z.secondary, lh: 1.4),
                    ZCard([
                      for (final (i, (type, label)) in _notificationTypes.indexed) ...[
                        if (i > 0) const ZDivider(),
                        SettingRow(tr(label),
                            trailing: Toggle(value[type] != false, label, (on) async {
                              vm.update((m) => {...m, type: on});
                              try {
                                await app.notifications.setSetting(type, on);
                              } catch (e) {
                                toast(errorText(e));
                                vm.reload(silent: true);
                              }
                            })),
                      ],
                    ], pad: 4, gap: 0),
                  ]),
                ],
            },
          ], fill: true, max: true),
        ),
      );
}

// ---------------------------------------------------------------------------------------------
// Hồ sơ (UC-02 xem, UC-05 thao tác xã hội) — Figma 13
// ---------------------------------------------------------------------------------------------

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, [this.onTap]);
  final int value;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Bx(onTap: onTap, child: Col([T('$value', 16, Z.navy, w: extraBold), T(label, 11, Z.purple)], gap: 4, cross: CrossAxisAlignment.center, fill: true)),
      );
}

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
                        : Padding(padding: const EdgeInsets.all(10), child: T(p.text, 11, Z.navy, maxLines: 6, lh: 1.35)),
                  ),
                ),
              ),
            for (var k = list.skip(i).take(3).length; k < 3; k++) const Expanded(child: SizedBox()),
          ], gap: 8, fill: true),
      ], gap: 8, fill: true),
    );
  }
}

class _SelfProfile extends StatefulWidget {
  const _SelfProfile();
  @override
  State<_SelfProfile> createState() => _SelfProfileState();
}

class _SelfProfileState extends State<_SelfProfile> {
  int tab = 0;
  List<Post>? posts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await app.refreshMe();
    final id = app.me.value?.id;
    if (id == null) return;
    setState(() => posts = null);
    List<Post> r;
    try {
      r = tab == 0 ? await app.posts.byAuthor(id) : await app.posts.saved();
    } catch (_) {
      r = [];
    }
    if (mounted) setState(() => posts = r);
  }

  @override
  Widget build(BuildContext context) {
    final m = app.me.value;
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
                      PrimaryButton(tr('Edit Profile'), () => Nav.go(const EditProfileRoute())),
                      Rw([
                        Expanded(child: SecondaryButton(tr('Friends'), () => Nav.go(const FriendsRoute(0)), icon: 's03/users')),
                        Expanded(child: SecondaryButton(tr('My events'), () => Nav.go(const MyEventsRoute()), icon: 's03/calendar_check')),
                        Expanded(child: SecondaryButton(tr('My shop'), () => Nav.go(const MyShopsRoute()), icon: 'shop/store')),
                      ], gap: 8, fill: true),
                    ], gap: 12, fill: true),
                  ),
                ),
                Tabs([tr('Posts'), tr('Saved')], tab, (i) {
                  setState(() => tab = i);
                  _load();
                }),
                _PostGrid(posts, tab == 0 ? 'Your posts will appear here.' : 'Posts you save will appear here.'),
              ], fill: true),
            ),
          ),
        ),
    ]);
  }
}

class _OtherProfile extends StatefulWidget {
  const _OtherProfile(this.id);
  final String id;
  @override
  State<_OtherProfile> createState() => _OtherProfileState();
}

class _OtherProfileState extends State<_OtherProfile> {
  late final vm = LoadVM<UserProfile>(() async => online(await app.users.profile(widget.id)));
  List<Post>? posts;

  @override
  void initState() {
    super.initState();
    app.posts.byAuthor(widget.id).then((p) => mounted ? setState(() => posts = p) : null, onError: (_) => mounted ? setState(() => posts = []) : null);
  }

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() block) async {
    try {
      await block();
      vm.reload(silent: true);
    } catch (e) {
      toast(errorText(e));
    }
  }

  void _menu(UserProfile u) {
    showSheet<void>((context, _) => Col([
          T(u.user.displayName, 18, Z.navy, w: bold),
          if (u.friendshipStatus == 'FRIENDS')
            SettingRow(tr('Unfriend'), icon: 's03/user', onTap: () {
              closeSheet(context);
              _act(() => app.friends.remove(widget.id));
            }),
          if (u.friendshipStatus != 'BLOCKED')
            SettingRow(tr('Block'),
                subtitle: tr("They won't see your location, profile or events, and can't message you."),
                icon: 's05/eye_off',
                danger: true, onTap: () async {
              closeSheet(context);
              if (await showConfirm(tr('Block this user?'), tr('Your friendship ends. Unblocking later does not make you friends again.'), tr('Block'))) {
                _act(() async {
                  await app.friends.block(widget.id);
                  toast(tr('Blocked'));
                });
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
                  if (u.friendshipStatus != 'BLOCKED') ...[Tabs([tr('Posts')], 0, (_) {}), _PostGrid(posts, 'No posts yet.')],
                  const NavBarSpace(),
                ], fill: true),
              ),
          },
        ),
      );

  List<Widget> _socialActions(UserProfile u) => switch (u.friendshipStatus) {
        'FRIENDS' => [
            Rw([
              Expanded(
                child: PrimaryButton(tr('Message'), () => _act(() async {
                      final c = await app.chat.openDirect(widget.id);
                      Nav.go(ConversationRoute(c.id, u.user.displayName, otherUserId: widget.id));
                    }), icon: 's09/message_circle'),
              ),
              Expanded(
                child: SecondaryButton(tr(u.closeFriend ? 'Close friend ✓' : 'Add to close friends'), () => _act(() => app.friends.setClose(widget.id, !u.closeFriend)),
                    color: u.closeFriend ? Z.coral : Z.navy),
              ),
            ], gap: 8, fill: true),
          ],
        'PENDING_OUTGOING' => [SecondaryButton(tr('Request sent · Cancel'), () => _act(() => app.friends.remove(widget.id)))],
        'PENDING_INCOMING' => [
            Rw([
              Expanded(child: PrimaryButton(tr('Accept'), () => _act(() => app.friends.respond(u.friendRequestId!, true)))),
              Expanded(child: SecondaryButton(tr('Decline'), () => _act(() => app.friends.respond(u.friendRequestId!, false)))),
            ], gap: 8, fill: true),
          ],
        'BLOCKED' => [SecondaryButton(tr('Unblock'), () => _act(() => app.friends.unblock(widget.id)), color: Z.coral)],
        _ => [
            PrimaryButton(tr('Add friend'), () => _act(() async {
                  await app.friends.request(widget.id);
                  toast(tr('Friend request sent'));
                }), icon: 's03/users'),
          ],
      };
}

/// UC-02: sửa tên hiển thị, ảnh đại diện và giới thiệu.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  /// Đổi email cần xác nhận lại (mật khẩu, hoặc đăng nhập Google lại với tài khoản chỉ dùng Google),
  /// vì email nhận mã quên mật khẩu. Trả về (mật khẩu, id token) hoặc null nếu huỷ.
  Future<(String?, String?)?> _confirmEmailChange(Me? me) async {
    var password = '';
    final google = me?.hasPassword == false;
    final ok = await showConfirm(
      tr('Confirm email change'),
      tr('Your email receives password reset codes, so changing it needs confirmation.'),
      tr('Confirm'),
      danger: false,
      content: google
          ? const T('Google account: you will be asked to sign in with Google again to confirm.', 12, Z.secondary)
          : Field('', (v) => password = v, 'Enter your password to confirm', password: true),
    );
    if (!ok) return null;
    if (!google) return password.isEmpty ? null : (password, null);
    try {
      final g = await GoogleAuth.instance.signIn();
      return g == null ? null : (null, g.idToken);
    } on GoogleAuthException catch (e) {
      toast(e.notConfigured ? tr(e.message) : e.message);
      return null;
    }
  }

  late String name = app.me.value?.displayName ?? '';
  late String bio = app.me.value?.bio ?? '';
  late String email = app.me.value?.email ?? '';
  late String? avatar = app.me.value?.avatarUrl;
  bool busy = false, uploading = false;
  // Mở màn này lúc hồ sơ chưa tải xong (mở lạnh): điền lại các ô khi hồ sơ về, nếu người dùng chưa gõ gì.
  bool _seeded = app.me.value != null;

  @override
  void initState() {
    super.initState();
    app.me.addListener(_meChanged);
  }

  @override
  void dispose() {
    app.me.removeListener(_meChanged);
    super.dispose();
  }

  void _meChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final me = app.me.value;
    if (!_seeded && me != null) {
      _seeded = true;
      if (name.isEmpty) name = me.displayName;
      if (bio.isEmpty) bio = me.bio;
      if (email.isEmpty) email = me.email ?? '';
      avatar ??= me.avatarUrl;
    }
    final preview = me?.asPublic().copyWith(displayName: name.trim().isEmpty ? me.displayName : name, avatarUrl: avatar, clearAvatar: avatar == null);
    return Screen(
      bg: Z.white,
      child: ImePadding(
        child: Col([
          const TopBar('Edit Profile', onBack: Nav.back),
          Scroll(
            pad: const EdgeInsets.all(20),
            child: Col([
              Bx(
                onTap: () async {
                  setState(() => uploading = true);
                  final url = await pickAndUpload('AVATAR');
                  if (mounted) {
                    setState(() {
                    uploading = false;
                    if (url != null) avatar = url;
                  });
                  }
                },
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(children: [
                    Avatar(preview, 100),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Bx(
                        w: 34,
                        h: 34,
                        circle: true,
                        bg: Z.coral,
                        border: Z.white,
                        bw: 2,
                        align: Alignment.center,
                        child: Svg(uploading ? 's04/loader_circle' : 'cshop/camera', w: 16, h: 16, tint: Z.white),
                      ),
                    ),
                  ]),
                ),
              ),
              if (avatar != null) Bx(minH: 40, align: Alignment.center, onTap: () => setState(() => avatar = null), child: const T('Remove photo', 12, Z.coral, w: semiBold)),
              Field(name, (v) => setState(() => name = v), 'Display name', label: tr('Display name'), maxLength: 50),
              Field(bio, (v) => setState(() => bio = v), 'A few words about you', label: tr('Bio'), singleLine: false, minHeight: 90, maxLength: 200),
              SizedBox(width: double.infinity, child: T('${bio.length}/200', 11, Z.secondary)),
              Field(email, (v) => setState(() => email = v.trim()), 'Email', label: tr('Email'), keyboard: TextInputType.emailAddress, maxLength: 254,
                  error: email.isNotEmpty && !validEmail(email) ? tr('Enter a valid email address.') : null,
                  hint: tr('Used to reset your password if you forget it.')),
            ], gap: 16, cross: CrossAxisAlignment.center, fill: true),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Col([
              PrimaryButton(tr('Save'), () async {
                final newEmail = email.trim().toLowerCase();
                String? password, idToken;
                if (newEmail != (me?.email ?? '')) {
                  final reauth = await _confirmEmailChange(me);
                  if (reauth == null) return;
                  (password, idToken) = reauth;
                }
                setState(() => busy = true);
                try {
                  app.me.value = await app.auth.updateProfile(
                      displayName: name.trim().isEmpty ? null : name.trim(),
                      bio: bio.trim(),
                      avatarUrl: avatar,
                      clearAvatar: avatar == null,
                      email: newEmail,
                      currentPassword: password,
                      idToken: idToken);
                  await app.refreshMe();
                  toast(tr('Profile saved'));
                  Nav.back();
                } catch (e) {
                  toast(errorText(e));
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              }, enabled: (name.trim().isNotEmpty || me != null) && !uploading && (email.isEmpty || validEmail(email)), loading: busy),
              const NavBarSpace(),
            ], fill: true),
          ),
        ], fill: true, max: true),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Bạn bè (UC-05): bạn bè, lời mời, tìm người
// ---------------------------------------------------------------------------------------------

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  late int tab = widget.initialTab;
  final friendsVm = LoadVM<Paged<FriendItem>>(() => app.friends.friends('ACCEPTED'));
  final pendingVm = LoadVM<Paged<FriendItem>>(() => app.friends.friends('PENDING'));
  String q = '';
  List<UserProfile> results = [];
  Timer? _debounce;

  @override
  void dispose() {
    friendsVm.dispose();
    pendingVm.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String v) {
    q = v.toLowerCase();
    _debounce?.cancel();
    if (q.trim().length < 3) {
      setState(() => results = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      List<UserProfile> r;
      try {
        r = await app.users.search(q.trim());
      } catch (e) {
        r = [];
        if (e is ApiException && e.status == 429) toast(errorText(e));
      }
      if (mounted) setState(() => results = r);
    });
  }

  Future<void> _act(Future<void> Function() block) async {
    try {
      await block();
      friendsVm.reload(silent: true);
      pendingVm.reload(silent: true);
    } catch (e) {
      toast(errorText(e));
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
            Expanded(child: Col([T(u.displayName, 14, Z.navy, w: bold), T(sub, 11, Z.secondary)])),
            ...trailing,
          ], gap: 10, fill: true),
        ),
        const ZDivider(),
      ], fill: true);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([friendsVm, pendingVm]),
        builder: (context, _) {
          final pendingCount = pendingVm.value?.items.where((f) => f.direction == 'INCOMING').length ?? 0;
          return Screen(
            child: Col([
              TopBar('Friends', onBack: Nav.back, actions: [IconBtn('s05/eye_off', 'Blocked users', () => Nav.go(const BlocksRoute()))]),
              Tabs([tr('Friends'), tr('Requests') + (pendingCount > 0 ? ' ($pendingCount)' : ''), tr('Add friends')], tab, (i) => setState(() => tab = i)),
              Expanded(child: switch (tab) { 0 => _friends(), 1 => _pending(), _ => _find() }),
            ], fill: true, max: true),
          );
        },
      );

  Widget _friends() => switch (friendsVm.state) {
        Loading() => const SkeletonList(),
        Failed(:final error) => ErrorState(errorText(error), friendsVm.reload),
        Ready(:final value) when value.items.isEmpty => SingleChildScrollView(
            child: EmptyState('No friends yet', tr('Search people by username to send a friend request.'),
                action: tr('Add friends'), icon: 's03/users', onAction: () => setState(() => tab = 2)),
          ),
        Ready(:final value) => ListView(padding: EdgeInsets.zero, children: [
            for (final f in value.items)
              _row(f.user, '@${f.user.username}', [
                Pill(tr(f.closeFriend ? 'Close ✓' : 'Close friend'), () => _act(() => app.friends.setClose(f.user.id, !f.closeFriend)),
                    filled: f.closeFriend, color: Z.purple),
              ]),
          ]),
      };

  Widget _pending() => switch (pendingVm.state) {
        Loading() => const SkeletonList(),
        Failed(:final error) => ErrorState(errorText(error), pendingVm.reload),
        Ready(:final value) when value.items.isEmpty => SingleChildScrollView(
            child: EmptyState('No pending requests', tr('Friend requests you send or receive appear here.'), icon: 's03/users'),
          ),
        Ready(:final value) => ListView(padding: EdgeInsets.zero, children: [
            for (final f in value.items)
              _row(f.user, tr(f.direction == 'INCOMING' ? 'Wants to be your friend' : 'Request sent'), [
                if (f.direction == 'INCOMING') ...[
                  Pill(tr('Decline'), () => _act(() => app.friends.respond(f.requestId, false)), filled: false),
                  Pill(tr('Accept'), () => _act(() => app.friends.respond(f.requestId, true))),
                ] else
                  Pill(tr('Cancel'), () => _act(() => app.friends.remove(f.user.id)), filled: false),
              ]),
          ]),
      };

  Widget _find() => Col([
        Padding(padding: const EdgeInsets.all(16), child: Field(q, _search, 'Search by username', icon: 's03/search', maxLength: 30)),
        if (q.trim().isNotEmpty && q.trim().length < 3)
          T(tr('Type at least 3 characters of the username'), 12, Z.secondary)
        else if (q.trim().isNotEmpty && results.isEmpty)
          EmptyState('No results', tr('Check the username and try again.'), icon: 's03/search'),
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            for (final u in results)
              _row(u.user, '@${u.user.username}', [
                Pill(tr('Add'), () => _act(() async {
                      await app.friends.request(u.user.id);
                      toast(tr('Friend request sent'));
                    })),
              ]),
          ]),
        ),
      ], fill: true, max: true);
}

class BlocksPage extends StatelessWidget {
  const BlocksPage({super.key});
  @override
  Widget build(BuildContext context) => Load<List<BlockItem>>(
        loader: () async => online(await app.friends.blocks()),
        builder: (context, vm) => Screen(
          child: Col([
            const TopBar('Blocked users', onBack: Nav.back),
            Expanded(
              child: switch (vm.state) {
                Loading() => const SkeletonList(),
                Failed(:final error) => ErrorState(errorText(error), vm.reload),
                Ready(:final value) when value.isEmpty => SingleChildScrollView(
                    child: EmptyState('Nobody blocked', tr("People you block can't see you, message you or send requests."), icon: 's05/eye_off'),
                  ),
                Ready(:final value) => ListView(padding: EdgeInsets.zero, children: [
                    for (final b in value) ...[
                      Bx(
                        w: double.infinity,
                        minH: 64,
                        bg: Z.white,
                        pad: const EdgeInsets.symmetric(horizontal: 20),
                        child: Rw([
                          Avatar(b.user, 40),
                          Expanded(child: Col([T(b.user.displayName, 14, Z.navy, w: bold), T('@${b.user.username}', 11, Z.secondary)])),
                          Pill(tr('Unblock'), () async {
                            try {
                              await app.friends.unblock(b.user.id);
                              vm.reload(silent: true);
                            } catch (e) {
                              toast(errorText(e));
                            }
                          }, filled: false),
                        ], gap: 12, fill: true),
                      ),
                      const ZDivider(),
                    ],
                  ]),
              },
            ),
          ], fill: true, max: true),
        ),
      );
}

// ---------------------------------------------------------------------------------------------
// Cài đặt: ngôn ngữ, quyền riêng tư, thông báo, mật khẩu, đăng xuất, xoá tài khoản
// ---------------------------------------------------------------------------------------------

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => Watch([app.me, I18n.instance], builder: (context) {
        final me = app.me.value;
        return Screen(
          child: Col([
            const TopBar('Settings', onBack: Nav.back),
            PageBody([
              const T('Account', 13, Z.secondary, w: bold),
              ZCard([
                SettingRow(tr('Edit Profile'), icon: 's11/pencil', onTap: () => Nav.go(const EditProfileRoute())),
                const ZDivider(),
                if (me?.hasPassword != false) ...[
                  SettingRow(tr('Change password'), icon: 's02/lock', onTap: () => Nav.go(const ChangePasswordRoute())),
                  const ZDivider(),
                ],
                SettingRow(tr('Friends and requests'), icon: 's03/users', onTap: () => Nav.go(const FriendsRoute(0))),
                const ZDivider(),
                SettingRow(tr('Blocked users'), icon: 's05/eye_off', onTap: () => Nav.go(const BlocksRoute())),
              ], pad: 4, gap: 0),
              const T('Privacy and notifications', 13, Z.secondary, w: bold),
              ZCard([
                SettingRow(tr('Location Privacy'), subtitle: tr('Ghost Mode, who can see you, time limit'), icon: 's07/shield_check', onTap: () => Nav.go(const PrivacyRoute())),
                const ZDivider(),
                SettingRow(tr('Notification settings'), icon: 's10/bell', onTap: () => Nav.go(const NotificationSettingsRoute())),
              ], pad: 4, gap: 0),
              const T('Language', 13, Z.secondary, w: bold),
              Segmented(const ['English', 'Tiếng Việt'], I18n.instance.vietnamese ? 1 : 0, (i) => I18n.instance.set(i == 1)),
              gap(4),
              SecondaryButton(tr('Log out'), () async {
                if (await showConfirm(tr('Log out?'), tr('You can log back in any time.'), tr('Log out'), danger: false)) {
                  await app.logout();
                  Nav.root(const LoginRoute());
                }
              }),
              SecondaryButton(tr('Delete account'), () => _delete(me), color: Z.coral),
              const SizedBox(width: double.infinity, child: T('Zenzy 1.0', 11, Z.secondary)),
            ]),
          ], fill: true, max: true),
        );
      });

  Future<void> _delete(Me? me) async {
    var password = '';
    final google = me?.hasPassword == false;
    final ok = await showConfirm(
      tr('Delete your account?'),
      tr("Your profile, posts, events, shops, messages and photos are permanently deleted. This can't be undone."),
      tr('Delete'),
      content: google
          ? const T('Google account: you will be asked to sign in with Google again to confirm.', 12, Z.secondary)
          : Field('', (v) => password = v, 'Enter your password to confirm', password: true),
    );
    if (!ok) return;
    try {
      String? idToken;
      if (google) {
        final g = await GoogleAuth.instance.signIn();
        if (g == null) return;
        idToken = g.idToken;
      }
      await app.auth.deleteAccount(password.isEmpty ? null : password, idToken);
      await GoogleAuth.instance.signOut();
      await app.endSession();
      Nav.root(const SplashRoute());
    } on GoogleAuthException catch (e) {
      toast(e.notConfigured ? tr(e.message) : e.message);
    } catch (e) {
      toast(errorText(e));
    }
  }
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  String current = '', next = '';
  String? error;
  bool busy = false;

  @override
  Widget build(BuildContext context) => Screen(
        bg: Z.white,
        child: Col([
          const TopBar('Change password', onBack: Nav.back),
          PageBody([
            Field(current, (v) => setState(() => current = v), 'Current password', label: tr('Current password'), password: true),
            Field(next, (v) => setState(() => next = v), 'New password',
                label: tr('New password'), password: true, error: next.isNotEmpty && next.length < 8 ? tr('Use at least 8 characters.') : null),
            if (error != null) T(error!, 13, Z.coral, w: semiBold),
            PrimaryButton(tr('Save'), () async {
              setState(() => busy = true);
              try {
                await app.auth.changePassword(current, next);
                toast(tr('Password changed'));
                Nav.back();
              } catch (e) {
                if (mounted) setState(() => error = errorText(e));
              } finally {
                if (mounted) setState(() => busy = false);
              }
            }, enabled: current.isNotEmpty && next.length >= 8, loading: busy),
          ]),
        ], fill: true, max: true),
      );
}
