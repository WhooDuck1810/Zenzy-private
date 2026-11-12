import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/models.dart';
import '../../data/realtime.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/bottom_nav.dart';
import '../design/design.dart';
import '../i18n.dart';
import '../nav.dart';
import '../shell.dart';
import '../state.dart';
import '../time.dart';
import 'shop_screens.dart' show showReport;

const _chatTabs = [(null, 'All'), ('GROUP', 'Groups'), ('EVENT', 'Event Chats')];

String conversationTitle(Conversation c) =>
    c.type == 'DIRECT' ? (c.otherUser?.displayName ?? c.name ?? tr('Chat')) : (c.name ?? tr('Group'));

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  int tab = 0;
  late LoadVM<Paged<Conversation>> vm = _vm();
  StreamSubscription<RtEvent>? _sub;

  LoadVM<Paged<Conversation>> _vm() => LoadVM(() => app.chat.conversations(_chatTabs[tab].$1));

  @override
  void initState() {
    super.initState();
    _sub = app.realtime.events.listen((e) {
      if (e is ChatMessage) vm.reload(silent: true);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    vm.dispose();
    super.dispose();
  }

  void _actions(Conversation c) {
    showSheet<void>((context, _) => Col([
          T(conversationTitle(c), 18, Z.navy, w: bold),
          SettingRow(tr(c.muted ? 'Unmute' : 'Mute'), icon: 's11/bell_off', onTap: () async {
            closeSheet(context);
            try {
              await app.chat.mute(c.id, !c.muted);
              vm.reload(silent: true);
            } catch (e) {
              toast(errorText(e));
            }
          }),
          SettingRow(tr('Remove from my list'), icon: 's11/trash_2', danger: true, onTap: () async {
            closeSheet(context);
            try {
              await app.chat.hide(c.id);
              vm.reload(silent: true);
            } catch (e) {
              toast(errorText(e));
            }
          }),
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) => TabScaffold(ZTab.chat, [
        HeaderTitle('Messages', actions: [
          IconBtn('s11/search', 'Find friends', () => Nav.go(const FriendsRoute(2)), bg: Z.canvas),
          IconBtn('s11/pencil', 'New message', () => Nav.go(const NewChatRoute()), bg: Z.canvas),
        ]),
        Tabs([for (final t in _chatTabs) tr(t.$2)], tab, (i) {
          vm.dispose();
          setState(() {
            tab = i;
            vm = _vm();
          });
        }),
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
                      child: value.items.isEmpty
                          ? ListView(padding: EdgeInsets.zero, children: [
                              EmptyState('No messages yet', tr('Connect with friends nearby to start chatting!'),
                                  action: tr('Start a chat'), icon: 's10/message_circle', onAction: () => Nav.go(const NewChatRoute())),
                            ])
                          : ListView(padding: EdgeInsets.zero, children: [for (final c in value.items) _row(c)]),
                    ),
                  ),
                ], fill: true, max: true),
            },
          ),
        ),
      ]);

  Widget _row(Conversation c) {
    final mine = c.lastMessage?.senderId == app.me.value?.id;
    return Col([
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Nav.go(ConversationRoute(c.id, conversationTitle(c), eventId: c.eventId, otherUserId: c.otherUser?.id)),
        onLongPress: () => _actions(c),
        child: Bx(
          w: double.infinity,
          bg: Z.white,
          pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Rw([
            if (c.type == 'DIRECT')
              Avatar(c.otherUser, 50)
            else
              Bx(
                w: 50,
                h: 50,
                circle: true,
                bg: c.type == 'EVENT' ? Z.coral : Z.purple,
                align: Alignment.center,
                child: Svg(c.type == 'EVENT' ? 's03/calendar_check' : 's03/users', w: 22, h: 22, tint: Z.white),
              ),
            Expanded(
              child: Col([
                Rw([
                  Expanded(child: T(conversationTitle(c) + (c.type != 'DIRECT' ? ' (${c.memberCount})' : ''), 15, Z.navy, w: bold, maxLines: 1)),
                  if (c.muted) const Svg('s11/bell_off', w: 14, h: 14),
                  T(Time.ago(c.lastMessage?.createdAt ?? c.updatedAt), 11, c.unreadCount > 0 ? Z.coral : Z.purple),
                ], gap: 6, fill: true),
                Rw([
                  Expanded(
                    child: T((mine ? '${tr('You')}: ' : '') + (c.lastMessage?.content ?? tr('No messages yet')), 13, c.unreadCount > 0 ? Z.navy : Z.purple,
                        maxLines: 1),
                  ),
                  if (c.unreadCount > 0)
                    Bx(r: 10, bg: Z.coral, pad: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), child: T('${c.unreadCount}', 11, Z.white, w: bold)),
                ], gap: 8, fill: true),
              ], gap: 4),
            ),
          ], gap: 12, fill: true),
        ),
      ),
      const ZDivider(),
    ], fill: true);
  }
}

/// Tên hiển thị của người gửi trong chat nhóm và chat sự kiện.
final _senderNames = <String, PublicUser>{};

class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key, required this.route});
  final ConversationRoute route;
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  ConversationRoute get r => widget.route;
  bool get isGroup => r.otherUserId == null;
  final messages = <Message>[];
  bool loading = true, offline = false;
  String? error, olderCursor;
  String draft = '';
  StreamSubscription<RtEvent>? _sub;
  final scroll = ScrollController();
  int _queuedBefore = 0;

  @override
  void initState() {
    super.initState();
    app.activeConversation = r.id;
    _load();
    _sub = app.realtime.events.listen((e) {
      if (e is ChatMessage && e.message.conversationId == r.id) {
        _merge([e.message]);
        app.chat.markRead(r.id);
      }
    });
    _queuedBefore = app.chat.queued.value.length;
    app.chat.queued.addListener(_onQueue);
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 300) _older();
    });
  }

  @override
  void dispose() {
    if (app.activeConversation == r.id) app.activeConversation = null;
    _sub?.cancel();
    app.chat.queued.removeListener(_onQueue);
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final f = await app.chat.messages(r.id);
      if (!mounted) return;
      messages.clear();
      _merge(f.value.items);
      olderCursor = f.value.nextBefore;
      offline = f.offline;
    } catch (e) {
      error = errorText(e);
    }
    if (mounted) setState(() => loading = false);
    app.chat.markRead(r.id);
  }

  /// Tin gửi từ hàng đợi offline quay về qua socket; làm mới khi hàng đợi trống.
  void _onQueue() {
    final q = app.chat.queued.value;
    if (q.length < _queuedBefore && !q.any((m) => m.conversationId == r.id)) {
      app.chat.messages(r.id).then((f) {
        _merge(f.value.items);
        if (mounted) setState(() => offline = f.offline);
      }, onError: (_) {});
    }
    _queuedBefore = q.length;
    if (mounted) setState(() {});
  }

  Future<void> _older() async {
    final before = olderCursor;
    if (before == null) return;
    olderCursor = null;
    try {
      final f = await app.chat.messages(r.id, before: before);
      _merge(f.value.items);
      olderCursor = f.value.nextBefore;
    } catch (_) {}
  }

  void _merge(List<Message> items) {
    final ids = messages.map((m) => m.id).toSet();
    messages.addAll(items.where((m) => !ids.contains(m.id)));
    messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (isGroup) _loadNames();
    if (mounted) setState(() {});
  }

  void _loadNames() {
    final me = app.me.value?.id;
    for (final id in messages.map((m) => m.senderId).toSet()) {
      if (id == me || _senderNames.containsKey(id)) continue;
      _senderNames[id] = PublicUser(id: id, username: '', displayName: '');
      app.users.profile(id).then((p) {
        _senderNames[id] = p.user;
        if (mounted) setState(() {});
      }, onError: (_) {
        _senderNames.remove(id);
      });
    }
  }

  Future<void> _send() async {
    final text = draft.trim();
    if (text.isEmpty) return;
    setState(() => draft = '');
    try {
      final m = await app.chat.send(r.id, text);
      if (!m.pending) _merge([m]);
    } catch (e) {
      if (mounted) setState(() => draft = text);
      toast(errorText(e));
    }
  }

  void _menu() {
    showSheet<void>((context, _) => Col([
          if (r.otherUserId != null) ...[
            SettingRow(tr('View profile'), icon: 's03/user', onTap: () {
              closeSheet(context);
              Nav.go(ProfileRoute(r.otherUserId));
            }),
            SettingRow(tr('Report user'), icon: 's05/eye_off', danger: true, onTap: () {
              closeSheet(context);
              showReport('USER', r.otherUserId!);
            }),
          ],
          if (r.eventId != null)
            SettingRow(tr('View event'), icon: 's03/calendar_check', onTap: () {
              closeSheet(context);
              Nav.go(EventDetailRoute(r.eventId!));
            }),
          SettingRow(tr('Mute'), icon: 's11/bell_off', onTap: () async {
            closeSheet(context);
            try {
              await app.chat.mute(r.id, true);
              toast(tr('Muted'));
            } catch (e) {
              toast(errorText(e));
            }
          }),
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) {
    final me = app.me.value?.id;
    final queued = app.chat.queued.value;
    final pending = queued.where((m) => m.conversationId == r.id).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final shown = [...pending, ...messages];
    return Screen(
      child: ImePadding(
        child: Col([
          TopBar(r.title,
              onBack: Nav.back,
              subtitle: isGroup ? tr(r.eventId != null ? 'Event chat' : 'Group chat') : null,
              actions: [IconBtn('conv/ellipsis_vertical', 'More', _menu, bg: Z.white)]),
          OfflineBanner(offline || queued.isNotEmpty, onRetry: app.chat.flush),
          Expanded(
            child: loading
                ? const SkeletonList(rows: 3)
                : error != null && shown.isEmpty
                    ? ErrorState(error!, () => Nav.replace(r))
                    : shown.isEmpty
                        ? SingleChildScrollView(
                            child: EmptyState('Say hi 👋', tr('Messages are delivered instantly when your friend is online.'), icon: 's10/message_circle'),
                          )
                        : ListView.separated(
                            controller: scroll,
                            reverse: true,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) => gap(10),
                            itemBuilder: (_, i) {
                              final m = shown[i];
                              final mine = m.pending || m.senderId == me;
                              return Padding(
                                key: ValueKey(m.id),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Col([
                                  if (!mine && isGroup)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: T(_senderNames[m.senderId]?.displayName ?? '', 11, Z.purple, w: semiBold),
                                    ),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 290),
                                    child: Bx(
                                      br: BorderRadius.only(
                                        topLeft: const Radius.circular(18),
                                        topRight: const Radius.circular(18),
                                        bottomLeft: Radius.circular(mine ? 18 : 5),
                                        bottomRight: Radius.circular(mine ? 5 : 18),
                                      ),
                                      bg: mine ? Z.coral : Z.lavender,
                                      pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      child: T(m.content, 14, mine ? Z.white : Z.navy, lh: 1.45),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: T(m.pending ? tr('Waiting for connection…') : Time.clock(m.createdAt), 10, m.pending ? Z.coral : Z.secondary),
                                  ),
                                ], gap: 4, cross: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, fill: true),
                              );
                            },
                          ),
          ),
          ColoredBox(
            color: Z.white,
            child: Col([
              const ZDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Rw([
                  Expanded(child: Field(draft, (v) => setState(() => draft = v), isGroup ? 'Message the group...' : 'Message...', maxLength: 2000)),
                  Semantics(
                    button: true,
                    label: tr('Send'),
                    child: Bx(
                      w: 48,
                      h: 48,
                      r: 16,
                      bg: draft.trim().isEmpty ? Z.lavender : Z.coral,
                      shadow: zShadow(alpha(Z.coral, 0.25), 8, 4),
                      align: Alignment.center,
                      onTap: _send,
                      child: const Svg('conv/arrow_up'),
                    ),
                  ),
                ], gap: 10, fill: true),
              ),
              const NavBarSpace(),
            ], fill: true),
          ),
        ], fill: true, max: true),
      ),
    );
  }
}

/// Bắt đầu chat 1-1 với một người bạn, hoặc tạo nhóm bạn bè.
class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key});
  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  bool group = false;
  String name = '';
  final chosen = <String>{};

  @override
  Widget build(BuildContext context) => Load<Paged<FriendItem>>(
        loader: app.friends.friends,
        builder: (context, vm) => Screen(
          bg: Z.white,
          child: Col([
            const TopBar('New message', onBack: Nav.back),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Segmented([tr('Direct'), tr('Group')], group ? 1 : 0, (i) => setState(() => group = i == 1)),
            ),
            if (group) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Field(name, (v) => setState(() => name = v), 'Group name', maxLength: 60)),
            ...switch (vm.state) {
              Loading() => [const SkeletonList()],
              Failed(:final error) => [ErrorState(errorText(error), vm.reload)],
              Ready(:final value) => [
                  if (value.items.isEmpty)
                    EmptyState('No friends yet', tr('You can chat with accepted friends.'),
                        action: tr('Find friends'), icon: 's03/users', onAction: () => Nav.go(const FriendsRoute(2))),
                  Expanded(
                    child: ListView(padding: EdgeInsets.zero, children: [
                      for (final f in value.items)
                        Bx(
                          minH: 60,
                          pad: const EdgeInsets.symmetric(horizontal: 20),
                          onTap: () async {
                            if (group) {
                              setState(() => chosen.contains(f.user.id) ? chosen.remove(f.user.id) : chosen.add(f.user.id));
                              return;
                            }
                            try {
                              final c = await app.chat.openDirect(f.user.id);
                              Nav.replace(ConversationRoute(c.id, f.user.displayName, otherUserId: f.user.id));
                            } catch (e) {
                              toast(errorText(e));
                            }
                          },
                          child: Rw([
                            Avatar(f.user, 42),
                            Expanded(child: Col([T(f.user.displayName, 14, Z.navy, w: bold), T('@${f.user.username}', 11, Z.secondary)])),
                            if (group)
                              Bx(
                                w: 24,
                                h: 24,
                                r: 12,
                                bg: chosen.contains(f.user.id) ? Z.coral : Z.white,
                                border: Z.coral,
                                align: Alignment.center,
                                child: chosen.contains(f.user.id) ? const Svg('s07/check', w: 14, h: 14, tint: Z.white) : null,
                              ),
                          ], gap: 12, fill: true),
                        ),
                    ]),
                  ),
                  if (group)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Col([
                        PrimaryButton('${tr('Create group')} (${chosen.length})', () async {
                          try {
                            final c = await app.chat.createGroup(name.trim(), chosen.toList());
                            Nav.replace(ConversationRoute(c.id, c.name ?? name));
                          } catch (e) {
                            toast(errorText(e));
                          }
                        }, enabled: chosen.isNotEmpty && name.trim().isNotEmpty),
                        const NavBarSpace(),
                      ], fill: true),
                    ),
                ],
            },
          ], fill: true, max: true),
        ),
      );
}
