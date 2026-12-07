import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../interests.dart';
import '../viewmodel/interests_view_model.dart';

/// Chọn sở thích. [onboarding]: bước ngay sau khi đăng ký, bỏ qua được; xong thì vào bản đồ.
/// Mở từ Hồ sơ / Cài đặt thì lưu xong quay lại.
class InterestsPage extends StatefulWidget {
  const InterestsPage({super.key, this.onboarding = false});
  final bool onboarding;
  @override
  State<InterestsPage> createState() => _InterestsPageState();
}

class _InterestsPageState extends State<InterestsPage> {
  late final vm = InterestsViewModel(app.auth, app);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  void _done() => widget.onboarding ? Nav.root(const MapRoute()) : Nav.back();

  Future<void> _save() async {
    if (await vm.save()) {
      if (!widget.onboarding) toast(tr('Interests saved'));
      _done();
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            TopBar(widget.onboarding ? 'What are you into?' : 'My interests',
                onBack: widget.onboarding ? null : Nav.back,
                actions: [
                  if (widget.onboarding)
                    Bx(minH: 44, pad: const EdgeInsets.symmetric(horizontal: 8), align: Alignment.center, onTap: _done, child: const T('Skip', 14, Z.secondary, w: semiBold)),
                ]),
            PageBody([
              const T('Pick a few. The map can then show the events and shops that match them first, so it stays easy to read.', 13,
                  Z.secondary, lh: 1.45),
              for (final g in interestGroups)
                Col([
                  Rw([Svg(g.icon, w: 16, h: 16, tint: Z.purple), T(g.label, 15, Z.navy, w: bold)], gap: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in g.items.entries) SelectChip(e.value, vm.isSelected(e.key), () => vm.toggle(e.key), icon: 't/${e.key}'),
                  ]),
                ], gap: 10, fill: true),
            ]),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.paddingOf(context).bottom),
              child: PrimaryButton(
                vm.selected.isEmpty ? tr(widget.onboarding ? 'Continue without interests' : 'Save') : '${tr('Save')} · ${vm.selected.length}',
                _save,
                loading: vm.busy,
              ),
            ),
          ], fill: true),
        ),
      );
}
