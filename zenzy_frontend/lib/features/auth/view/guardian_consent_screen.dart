import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../viewmodel/guardian_consent_view_model.dart';

/// NFR-20: phụ huynh / người giám hộ đồng ý trước khi người dưới 16 tuổi bật chia sẻ vị trí.
/// Chỉ vẽ giao diện; trạng thái nằm ở [GuardianConsentViewModel].
class GuardianConsentPage extends StatefulWidget {
  const GuardianConsentPage({super.key});
  @override
  State<GuardianConsentPage> createState() => _GuardianConsentPageState();
}

class _GuardianConsentPageState extends State<GuardianConsentPage> {
  late final vm = GuardianConsentViewModel(app.auth, app);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (await vm.submit()) {
      toast(tr('Consent recorded. You can now share your location.'));
      Nav.back();
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Parent or guardian consent', onBack: Nav.back),
            PageBody([
              const ZCard([
                T('Because you are under 16, a parent or guardian must agree before you share your location with friends.', 14, Z.navy, lh: 1.5),
                T('Location is only shared with the friends you choose, never stored as history, and you can stop at any time with Ghost Mode.',
                    13, Z.secondary, lh: 1.5),
              ]),
              Bx(
                onTap: vm.toggle,
                child: Rw([
                  Toggle(vm.confirmed, 'I am the parent or guardian and I agree', vm.setConfirmed),
                  const Expanded(child: T('I am the parent or guardian and I agree', 14, Z.navy, w: semiBold)),
                ], gap: 10, fill: true),
              ),
              PrimaryButton('Confirm consent', _confirm, enabled: vm.confirmed),
            ]),
          ], fill: true, max: true),
        ),
      );
}
