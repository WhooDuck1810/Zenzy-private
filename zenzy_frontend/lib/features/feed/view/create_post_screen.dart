import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/state.dart';
import '../viewmodel/create_post_view_model.dart';

/// Tạo hoặc sửa bài. Chỉ vẽ form và mở thư viện ảnh; bản nháp, kiểm tra và việc đăng nằm ở
/// [CreatePostViewModel].
class PostEditorPage extends StatefulWidget {
  const PostEditorPage({super.key, this.id, this.text = ''});
  final String? id;
  final String text;
  @override
  State<PostEditorPage> createState() => _PostEditorPageState();
}

class _PostEditorPageState extends State<PostEditorPage> {
  late final vm = CreatePostViewModel(app.posts, app, editingId: widget.id, initialText: widget.text);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (!await vm.submit()) return;
    toast(tr(vm.waitingForReview ? 'Posted. An admin will check it before others can see it.' : vm.editing ? 'Saved' : 'Posted'));
    Nav.back();
  }

  Future<void> _addPhoto() async {
    if (!vm.startUpload()) return;
    String? failed;
    final url = await pickAndUpload('POST_PHOTO', onError: (m) => failed = m);
    vm.finishUpload(url, errorMessage: failed);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final error = vm.uploadError ?? (vm.error == null ? null : errorText(vm.error!));
          return Screen(
            bg: Z.white,
            child: ImePadding(
              child: Col([
                TopBar(vm.editing ? 'Edit post' : 'Create post', onBack: Nav.back, actions: [
                  Pill(tr(vm.editing ? 'Save' : 'Post'), _post, enabled: vm.canSubmit),
                ]),
                PageBody([
                  Watch([app.me], builder: (_) {
                    final me = app.me.value;
                    if (me == null) return const SizedBox.shrink();
                    return Rw([Avatar(me.asPublic(), 40), T(me.displayName, 14, Z.navy, w: bold)], gap: 10);
                  }),
                  if (error != null) T(error, 13, Z.coral, w: semiBold),
                  Field(vm.text, vm.setText, "What's happening around you?",
                      singleLine: false, minHeight: 140, maxLength: CreatePostViewModel.maxLength),
                  T('${vm.text.length}/${CreatePostViewModel.maxLength}', 12, vm.atLimit ? Z.coral : Z.secondary),
                  if (!vm.editing) ...[
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final (i, url) in vm.photos.indexed)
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
                                onTap: () => vm.removePhotoAt(i),
                                child: const Svg('s14/x_circle', w: 16, h: 16),
                              ),
                            ),
                          ]),
                        ),
                      if (vm.photos.length < CreatePostViewModel.maxPhotos)
                        Bx(
                          w: 76,
                          h: 76,
                          r: 12,
                          bg: Z.canvas,
                          border: Z.inputBorder,
                          align: Alignment.center,
                          onTap: _addPhoto,
                          child: Col([
                            Svg(vm.uploading ? 's04/loader_circle' : 'cshop/camera'),
                            T(vm.uploading ? '…' : '${vm.photos.length}/${CreatePostViewModel.maxPhotos}', 12, Z.secondary),
                          ], gap: 4, cross: CrossAxisAlignment.center),
                        ),
                    ]),
                    Field(vm.placeName, vm.setPlaceName, 'Add a place (optional)', icon: 's10/map_pin', maxLength: 120),
                    ZCard([
                      SettingRow(tr('Show in the Nearby feed'),
                          subtitle: tr('Attach your current area so people nearby see this post.'),
                          trailing: Toggle(vm.attachLocation, 'Show in the Nearby feed', vm.setAttachLocation)),
                    ], pad: 4),
                  ],
                ], gap: 14),
              ], fill: true, max: true),
            ),
          );
        },
      );
}
