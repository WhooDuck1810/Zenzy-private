import 'package:flutter/widgets.dart';

import '../../data/api.dart';
import '../../data/models.dart';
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

const _feeds = [('FOR_YOU', 'For You'), ('FOLLOWING', 'Friends'), ('NEARBY', 'Nearby')];

/// Bảng tin phân trang theo con trỏ: 20 bài mới nhất, cuộn tới cuối thì tải 20 bài tiếp (UC-21).
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});
  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  int feed = 0;
  final posts = <Post>[];
  Ui<void> state = const Loading();
  String? cursor;
  bool loadingMore = false;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _reload();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 600) _more();
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> _reload({bool silent = false}) async {
    if (!silent) setState(() => state = const Loading());
    final which = feed;
    try {
      final f = await app.posts.feed(_feeds[which].$1, null, app.center.latitude, app.center.longitude);
      if (!mounted || which != feed) return;
      setState(() {
        posts
          ..clear()
          ..addAll(f.value.items);
        cursor = f.value.nextCursor;
        state = Ready(null, offline: f.offline);
      });
    } catch (e) {
      if (e is OfflineException) app.offline.value = true;
      if (mounted && which == feed) setState(() => state = Failed(e));
    }
  }

  Future<void> _more() async {
    final c = cursor;
    if (c == null || loadingMore) return;
    loadingMore = true;
    try {
      final f = await app.posts.feed(_feeds[feed].$1, c, app.center.latitude, app.center.longitude);
      if (!mounted) return;
      setState(() {
        posts.addAll(f.value.items.where((n) => !posts.any((p) => p.id == n.id)));
        cursor = f.value.nextCursor;
      });
    } catch (_) {
    } finally {
      loadingMore = false;
    }
  }

  void _replace(Post p) => setState(() {
        final i = posts.indexWhere((x) => x.id == p.id);
        if (i >= 0) posts[i] = p;
      });

  void _remove(String id) => setState(() => posts.removeWhere((p) => p.id == id));

  @override
  Widget build(BuildContext context) => TabScaffold(ZTab.feed, [
        ColoredBox(
          color: Z.white,
          child: Col([
            const StatusBarSpace(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 12, 6),
              child: Rw([
                const Expanded(child: Rw([Svg('s10/logo_dot'), T('zenzy', 22, Z.navy, w: extraBold)], gap: 8)),
                IconBtn('s11/pencil', 'Create post', () => Nav.go(const PostEditorRoute())),
                Watch([app.unreadNotifications],
                    builder: (_) => IconBtn('s10/bell', 'Notifications', () => Nav.go(const NotificationsRoute()),
                        bg: Z.canvas, badge: app.unreadNotifications.value > 0)),
              ], fill: true),
            ),
          ], fill: true),
        ),
        Tabs([for (final f in _feeds) tr(f.$2)], feed, (i) {
          setState(() => feed = i);
          _reload();
        }),
        Expanded(
          child: switch (state) {
            Loading() => const SkeletonList(),
            Failed(:final error) => ErrorState(errorText(error), _reload),
            Ready(:final offline) => Col([
                OfflineAware(offline, _reload),
                Expanded(
                  child: Refreshable(
                    onRefresh: () => _reload(silent: true),
                    child: posts.isEmpty
                        ? ListView(padding: EdgeInsets.zero, children: [
                            EmptyState('No posts yet', tr('Be the first to share something with your neighbourhood.'),
                                action: tr('Create post'), icon: 's11/pencil', onAction: () => Nav.go(const PostEditorRoute())),
                          ])
                        : ListView.separated(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                            itemCount: posts.length,
                            separatorBuilder: (_, _) => gap(14),
                            itemBuilder: (_, i) {
                              final p = posts[i];
                              return PostCard(p,
                                  key: ValueKey(p.id), onChange: _replace, onDeleted: () => _remove(p.id), onOpen: () => Nav.go(PostDetailRoute(p.id)));
                            },
                          ),
                  ),
                ),
              ], fill: true, max: true),
          },
        ),
      ]);
}

/// Một bài đăng với like, bình luận, lưu và menu của chủ bài / báo cáo.
class PostCard extends StatelessWidget {
  const PostCard(this.p, {super.key, required this.onChange, required this.onDeleted, required this.onOpen, this.full = false});
  final Post p;
  final ValueChanged<Post> onChange;
  final VoidCallback onDeleted;
  final VoidCallback onOpen;
  final bool full;

  void _menu() {
    showSheet<void>((context, _) => Col([
          if (p.isMine) ...[
            SettingRow(tr('Edit post'), icon: 's11/pencil', onTap: () {
              closeSheet(context);
              Nav.go(PostEditorRoute(id: p.id, text: p.text));
            }),
            SettingRow(tr('Delete post'), icon: 'cshop/trash_2', danger: true, onTap: () async {
              closeSheet(context);
              if (await showConfirm(tr('Delete this post?'), tr('It will be removed for everyone.'), tr('Delete'))) {
                try {
                  await app.posts.delete(p.id);
                  onDeleted();
                } catch (e) {
                  toast(errorText(e));
                }
              }
            }),
          ] else ...[
            // Bài đã báo cáo rời khỏi bảng tin của người báo cáo ngay.
            SettingRow(tr('Report post'), icon: 's05/eye_off', danger: true, onTap: () {
              closeSheet(context);
              showReport('POST', p.id, onReported: onDeleted);
            }),
            if (p.author != null)
              SettingRow(tr('View profile'), icon: 's03/user', onTap: () {
                closeSheet(context);
                Nav.go(ProfileRoute(p.author!.id));
              }),
          ],
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: Z.line,
        shadow: zShadow(softShadow, 6, 2),
        pad: const EdgeInsets.all(16),
        child: Col([
          Rw([
            Avatar(p.author, 40, onTap: p.author == null ? null : () => Nav.go(ProfileRoute(p.author!.id))),
            Expanded(
              child: Col([
                T(p.author?.displayName ?? '', 14, Z.navy, w: bold),
                Rw([
                  T(Time.ago(p.createdAt), 11, Z.purple),
                  if ((p.placeName ?? '').trim().isNotEmpty) ...[const Svg('s10/dot'), Flexible(child: T(p.placeName!, 11, Z.coral, w: semiBold, maxLines: 1))],
                ], gap: 6),
              ], gap: 2),
            ),
            Semantics(button: true, label: tr('More'), child: Bx(w: 44, h: 44, align: Alignment.center, onTap: _menu, child: const Svg('s10/ellipsis'))),
          ], gap: 10, fill: true),
          if (p.text.trim().isNotEmpty) Bx(onTap: onOpen, child: T(p.text, 14, Z.navy, lh: 20 / 14, maxLines: full ? null : 8)),
          if (p.photoUrls.length == 1)
            Bx(onTap: onOpen, child: NetImage(p.photoUrls.first, w: double.infinity, h: 220, r: 12))
          else if (p.photoUrls.isNotEmpty)
            for (var i = 0; i < p.photoUrls.length; i += 2)
              Rw([
                for (final u in p.photoUrls.skip(i).take(2))
                  Expanded(child: AspectRatio(aspectRatio: 1, child: Bx(onTap: onOpen, child: NetImage(u, r: 12)))),
                if (p.photoUrls.length - i == 1) const Expanded(child: SizedBox()),
              ], gap: 6, fill: true),
          Rw([
            Bx(
              minH: 44,
              pad: const EdgeInsets.only(right: 12),
              onTap: () async {
                final on = !p.likedByMe;
                onChange(p.copyWith(likedByMe: on, likeCount: p.likeCount + (on ? 1 : -1)));
                try {
                  await app.posts.like(p.id, on);
                } catch (e) {
                  onChange(p);
                  toast(errorText(e));
                }
              },
              child: Rw([
                Svg('s10/heart_off', tint: p.likedByMe ? Z.coral : null),
                T('${p.likeCount}', 13, p.likedByMe ? Z.coral : Z.purple, w: semiBold),
              ], gap: 6),
            ),
            Bx(
              minH: 44,
              pad: const EdgeInsets.only(right: 12),
              onTap: onOpen,
              child: Rw([const Svg('s10/message_circle'), T('${p.commentCount}', 13, Z.purple, w: semiBold)], gap: 6),
            ),
            const Spacer(),
            Semantics(
              button: true,
              label: tr('Save'),
              child: Bx(
                w: 44,
                h: 44,
                align: Alignment.center,
                onTap: () async {
                  final on = !p.savedByMe;
                  onChange(p.copyWith(savedByMe: on));
                  try {
                    await app.posts.save(p.id, on);
                    toast(tr(on ? 'Saved' : 'Removed from saved'));
                  } catch (e) {
                    onChange(p);
                    toast(errorText(e));
                  }
                },
                child: Svg('s10/bookmark', tint: p.savedByMe ? Z.coral : null),
              ),
            ),
          ], gap: 4, fill: true),
        ], gap: 12, fill: true),
      );
}

/// Tạo (≤ 500 ký tự, tối đa 4 ảnh) hoặc sửa bài. Bị từ chối vì từ cấm (BR-01) thì giữ nguyên bản nháp.
class PostEditorPage extends StatefulWidget {
  const PostEditorPage({super.key, this.id, this.text = ''});
  final String? id;
  final String text;
  @override
  State<PostEditorPage> createState() => _PostEditorPageState();
}

class _PostEditorPageState extends State<PostEditorPage> {
  bool get editing => widget.id != null;
  late String text = widget.text;
  String place = '';
  final photos = <String>[];
  String key = Api.newKey();
  String? error;
  bool busy = false, uploading = false, attachLocation = false;

  Future<void> _post() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (editing) {
        await app.posts.edit(widget.id!, text.trim());
      } else {
        final pos = attachLocation ? app.center : null;
        await app.posts.create(text.trim(), List.of(photos), place.trim().isEmpty ? null : place.trim(), pos?.latitude, pos?.longitude, key);
        key = Api.newKey();
      }
      toast(tr(editing ? 'Saved' : 'Posted'));
      Nav.back();
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Screen(
        bg: Z.white,
        child: ImePadding(
          child: Col([
            TopBar(editing ? 'Edit post' : 'Create post', onBack: Nav.back, actions: [
              Pill(tr(editing ? 'Save' : 'Post'), _post, enabled: !busy && !uploading && (text.trim().isNotEmpty || photos.isNotEmpty)),
            ]),
            PageBody([
              Watch([app.me], builder: (_) {
                final me = app.me.value;
                if (me == null) return const SizedBox.shrink();
                return Rw([Avatar(me.asPublic(), 40), T(me.displayName, 14, Z.navy, w: bold)], gap: 10);
              }),
              if (error != null) T(error!, 13, Z.coral, w: semiBold),
              Field(text, (v) => setState(() => text = v), "What's happening around you?", singleLine: false, minHeight: 140, maxLength: 500),
              T('${text.length}/500', 11, text.length >= 500 ? Z.coral : Z.secondary),
              if (!editing) ...[
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (i, url) in photos.indexed)
                    SizedBox(
                      width: 76,
                      height: 76,
                      child: Stack(children: [
                        Positioned.fill(child: NetImage(url, r: 12)),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Bx(
                            w: 24,
                            h: 24,
                            circle: true,
                            bg: Z.white,
                            align: Alignment.center,
                            onTap: () => setState(() => photos.removeAt(i)),
                            child: const Svg('s14/x_circle', w: 16, h: 16),
                          ),
                        ),
                      ]),
                    ),
                  if (photos.length < 4)
                    Bx(
                      w: 76,
                      h: 76,
                      r: 12,
                      bg: Z.canvas,
                      border: Z.lavender,
                      align: Alignment.center,
                      onTap: () async {
                        setState(() => uploading = true);
                        final url = await pickAndUpload('POST_PHOTO', onError: (m) => setState(() => error = m));
                        if (mounted) {
                          setState(() {
                          uploading = false;
                          if (url != null) photos.add(url);
                        });
                        }
                      },
                      child: Col([
                        Svg(uploading ? 's04/loader_circle' : 'cshop/camera'),
                        T(uploading ? '…' : '${photos.length}/4', 10, Z.secondary),
                      ], gap: 4, cross: CrossAxisAlignment.center),
                    ),
                ]),
                Field(place, (v) => place = v, 'Add a place (optional)', icon: 's10/map_pin', maxLength: 120),
                ZCard([
                  SettingRow(tr('Show in the Nearby feed'),
                      subtitle: tr('Attach your current area so people nearby see this post.'),
                      trailing: Toggle(attachLocation, 'Show in the Nearby feed', (v) => setState(() => attachLocation = v))),
                ], pad: 4),
              ],
            ], gap: 14),
          ], fill: true, max: true),
        ),
      );
}

class PostDetailPage extends StatefulWidget {
  const PostDetailPage({super.key, required this.id});
  final String id;
  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late final vm = LoadVM<Post>(() async => online(await app.posts.one(widget.id)));
  final comments = <Comment>[];
  String draft = '';
  bool sending = false;

  @override
  void initState() {
    super.initState();
    app.posts.comments(widget.id).then((c) {
      if (mounted) setState(() => comments.addAll(c));
    }, onError: (_) {});
  }

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (draft.trim().isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final c = await app.posts.comment(widget.id, draft.trim());
      setState(() {
        comments.add(c);
        draft = '';
      });
      vm.update((p) => p.copyWith(commentCount: p.commentCount + 1));
    } catch (e) {
      toast(errorText(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: ImePadding(
            child: Col([
              const TopBar('Post', onBack: Nav.back),
              ...switch (vm.state) {
                Loading() => [const SkeletonList(rows: 2)],
                Failed(:final error) => [ErrorState(errorText(error), vm.reload)],
                Ready(:final value) => [
                    Expanded(
                      child: ListView(padding: EdgeInsets.zero, children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: PostCard(value, onChange: (p) => vm.update((_) => p), onDeleted: Nav.back, onOpen: () {}, full: true),
                        ),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: T('${tr('Comments')} · ${comments.length}', 15, Z.navy, w: bold)),
                        gap(10),
                        if (comments.isEmpty)
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: T(tr('No comments yet. Say something nice!'), 13, Z.secondary)),
                        for (final c in comments) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Rw([
                              Avatar(c.author, 32, onTap: c.author == null ? null : () => Nav.go(ProfileRoute(c.author!.id))),
                              Expanded(
                                child: Bx(
                                  r: 14,
                                  bg: Z.white,
                                  pad: const EdgeInsets.all(10),
                                  child: Col([
                                    Rw([T(c.author?.displayName ?? '', 12, Z.navy, w: bold), T(Time.ago(c.createdAt), 11, Z.secondary)], gap: 6),
                                    T(c.text, 13, Z.navy, lh: 1.4),
                                  ], gap: 3, fill: true),
                                ),
                              ),
                            ], gap: 10, fill: true, cross: CrossAxisAlignment.start),
                          ),
                          gap(10),
                        ],
                        gap(12),
                      ]),
                    ),
                    ColoredBox(
                      color: Z.white,
                      child: Col([
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Rw([
                            Expanded(child: Field(draft, (v) => setState(() => draft = v), 'Write a comment…', maxLength: 500)),
                            Semantics(
                              button: true,
                              label: tr('Send'),
                              child: Bx(
                                w: 48,
                                h: 48,
                                r: 16,
                                bg: draft.trim().isEmpty ? Z.lavender : Z.coral,
                                align: Alignment.center,
                                onTap: _send,
                                child: const Svg('conv/arrow_up'),
                              ),
                            ),
                          ], gap: 8, fill: true),
                        ),
                        const NavBarSpace(),
                      ], fill: true),
                    ),
                  ],
              },
            ], fill: true, max: true),
          ),
        ),
      );
}
