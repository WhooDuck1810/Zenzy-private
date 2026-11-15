import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/state.dart';
import '../viewmodel/feed_view_model.dart';
import 'widgets/post_card.dart';

const _tabLabels = ['For You', 'Friends', 'Nearby'];

/// Bảng tin (UC-21). Chỉ vẽ giao diện và theo dõi việc cuộn; danh sách bài và phân trang nằm ở
/// [FeedViewModel].
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});
  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  late final vm = FeedViewModel(app.posts, app);
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Cuộn gần tới cuối: tải trang kế tiếp.
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 600) vm.loadMore();
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => TabScaffold(ZTab.feed, [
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
          Tabs([for (final l in _tabLabels) tr(l)], vm.tab.index, (i) => vm.selectTab(FeedTab.values[i])),
          Expanded(child: _body()),
        ]),
      );

  Widget _body() {
    if (vm.loading) return const SkeletonList();
    if (vm.loadError != null) return ErrorState(errorText(vm.loadError!), vm.reload);
    final posts = vm.posts;
    return Col([
      OfflineAware(vm.offline, vm.reload),
      Expanded(
        child: Refreshable(
          onRefresh: vm.refresh,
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
                        key: ValueKey(p.id),
                        actions: vm.actions,
                        onChange: vm.replace,
                        onDeleted: () => vm.remove(p.id),
                        onOpen: () => Nav.go(PostDetailRoute(p.id)));
                  },
                ),
        ),
      ),
    ], fill: true, max: true);
  }
}
