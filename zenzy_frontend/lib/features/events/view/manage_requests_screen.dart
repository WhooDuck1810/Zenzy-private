import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../viewmodel/manage_requests_view_model.dart';

/// Người tổ chức xem yêu cầu và thành viên (UC-11: duyệt, từ chối, mời ra).
/// Chỉ vẽ giao diện; trạng thái và thao tác nằm ở [ManageRequestsViewModel].
class ParticipantsPage extends StatefulWidget {
  const ParticipantsPage({super.key, required this.eventId});
  final String eventId;
  @override
  State<ParticipantsPage> createState() => _ParticipantsPageState();
}

class _ParticipantsPageState extends State<ParticipantsPage> {
  late final vm = ManageRequestsViewModel(app.events, widget.eventId);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action) async {
    if (!await action() && vm.error != null) toast(errorText(vm.error!));
  }

  Future<void> _confirmRemove(Participant p) async {
    if (await showConfirm(tr('Remove member?'), "${p.user.displayName} ${tr("will be removed and can't request again.")}", tr('Remove'))) {
      _run(() => vm.remove(p));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Participants', onBack: Nav.back),
            Tabs([tr('Requests'), tr('Members'), tr('History')], vm.tab.index, (i) => vm.selectTab(ParticipantTab.values[i])),
            Expanded(
              child: switch (vm.state) {
                Loading() => const SkeletonList(),
                Failed(:final error) => ErrorState(errorText(error), vm.reload),
                Ready() => _list(vm.visible),
              },
            ),
          ], fill: true, max: true),
        ),
      );

  Widget _list(List<Participant> list) {
    final tab = vm.tab;
    if (list.isEmpty) {
      final requests = tab == ParticipantTab.requests;
      return SingleChildScrollView(
        child: EmptyState(
          requests ? 'No requests yet' : 'Nobody here yet',
          tr(requests ? 'People who want to join will appear here.' : 'Approved members will appear here.'),
          icon: 's03/users',
        ),
      );
    }
    return ListView(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), children: [
      for (final p in list) ...[
        Bx(
          w: double.infinity,
          r: 16,
          bg: Z.white,
          border: Z.line,
          pad: const EdgeInsets.all(12),
          child: Rw([
            Avatar(p.user, 40, onTap: () => Nav.go(ProfileRoute(p.user.id))),
            Expanded(
              child: Col([
                T(p.user.displayName, 14, Z.navy, w: bold),
                T(
                    tab == ParticipantTab.history
                        ? tr(p.status[0] + p.status.substring(1).toLowerCase())
                        : '@${p.user.username} · ${Time.ago(p.requestedAt)}',
                    12,
                    Z.secondary),
              ]),
            ),
            if (tab == ParticipantTab.requests) ...[
              Pill(tr('Decline'), () => _run(() => vm.decline(p)), filled: false),
              Pill(tr('Approve'), () => _run(() => vm.approve(p))),
            ],
            if (tab == ParticipantTab.members) Pill(tr('Remove'), () => _confirmRemove(p), filled: false),
          ], gap: 10, fill: true),
        ),
        gap(8),
      ],
    ]);
  }
}
