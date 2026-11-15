import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/blocklist_view_model.dart';

/// Người đã chặn (UC-05). Chỉ vẽ giao diện; danh sách nằm ở [BlocklistViewModel].
class BlocksPage extends StatefulWidget {
  const BlocksPage({super.key});
  @override
  State<BlocksPage> createState() => _BlocksPageState();
}

class _BlocksPageState extends State<BlocksPage> {
  late final vm = BlocklistViewModel(app.friends);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _unblock(String userId) async {
    if (!await vm.unblock(userId) && vm.error != null) toast(errorText(vm.error!));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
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
                          Pill(tr('Unblock'), () => _unblock(b.user.id), filled: false),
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
