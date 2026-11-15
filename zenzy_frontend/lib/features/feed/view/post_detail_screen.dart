import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../viewmodel/post_detail_view_model.dart';
import 'widgets/post_card.dart';

/// Chi tiết bài đăng và bình luận. Chỉ vẽ giao diện; trạng thái nằm ở [PostDetailViewModel].
class PostDetailPage extends StatefulWidget {
  const PostDetailPage({super.key, required this.id});
  final String id;
  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late final vm = PostDetailViewModel(app.posts, widget.id);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!vm.canSend) return;
    if (!await vm.sendComment() && vm.error != null) toast(errorText(vm.error!));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final comments = vm.comments;
          return Screen(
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
                            child: PostCard(value,
                                actions: vm.actions, onChange: vm.replacePost, onDeleted: Nav.back, onOpen: () {}, full: true),
                          ),
                          Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: T('${tr('Comments')} · ${comments.length}', 15, Z.navy, w: bold)),
                          gap(10),
                          if (comments.isEmpty)
                            Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                child: T(tr('No comments yet. Say something nice!'), 13, Z.secondary)),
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
                              Expanded(child: Field(vm.draft, vm.setDraft, 'Write a comment…', maxLength: 500)),
                              Semantics(
                                button: true,
                                label: tr('Send'),
                                child: Bx(
                                  w: 48,
                                  h: 48,
                                  r: 16,
                                  bg: vm.draft.trim().isEmpty ? Z.lavender : Z.coral,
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
          );
        },
      );
}
