import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/time.dart';
import '../viewmodel/privacy_view_model.dart';

/// Nhãn của từng mục trong `shareDurations`.
const _durationLabels = ['1 h', '8 h', '24 h', 'Until off'];

/// Quyền riêng tư vị trí (UC-07 Ghost Mode, UC-23 người xem và thời hạn) — Figma 07.
/// Chỉ vẽ giao diện; cài đặt và việc lưu nằm ở [PrivacyViewModel].
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  late final vm = PrivacyViewModel(app.privacyRepo, app, app.friends, app);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  /// Chờ một lần lưu của ViewModel rồi điều hướng / báo lỗi theo kết quả.
  Future<void> _run(Future<PrivacySaveOutcome> save) async {
    switch (await save) {
      case PrivacySaveOutcome.guardianConsentRequired:
        Nav.go(const GuardianConsentRoute());
      case PrivacySaveOutcome.failed:
        if (vm.error != null) toast(errorText(vm.error!));
      case PrivacySaveOutcome.saved || PrivacySaveOutcome.ignored:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final p = vm.privacy;
      final ghost = vm.ghost;
      final hidden = vm.hiddenFriends;
      return Screen(
        child: Col(
          [
            const TopBar('Location Privacy', onBack: Nav.back),
            PageBody([
              Bx(
                w: double.infinity,
                r: 16,
                bg: Z.navy,
                pad: const EdgeInsets.all(16),
                child: Rw(
                  [
                    const Bx(w: 42, h: 46, r: 14, bg: Z.purple, align: Alignment.center, child: Svg('s07/shield_check')),
                    Expanded(
                      child: Col([
                        const T('Your location. Your rules.', 15, Z.white, w: semiBold),
                        T(tr('Only your latest position is kept, for 15 minutes. No location history.'), 11, const Color(0xFFB9BCD0), lh: 1.5),
                      ], gap: 5),
                    ),
                  ],
                  gap: 14,
                  fill: true,
                ),
              ),
              if (!vm.hasPermission)
                ZCard([
                  const T('Location permission is off', 14, Z.navy, w: bold),
                  const T("Zenzy needs your location to show you on friends' maps and find events near you.", 12, Z.secondary, lh: 1.4),
                  PrimaryButton(tr('Allow location'), vm.requestPermission),
                ]),
              // Ghost mode (2 chạm từ bản đồ: nút thanh trượt → công tắc)
              Bx(
                w: double.infinity,
                r: 16,
                bg: Z.white,
                border: ghost ? Z.purple : Z.line,
                bw: 1.5,
                shadow: zShadow(const Color(0x1233275C), 16, 4),
                pad: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Rw(
                  [
                    const Svg('s05/ghost', tint: Z.purple),
                    const Expanded(child: Col([T('Ghost Mode', 15, Z.navy, w: semiBold), T('(Hide location completely)', 11, Z.secondary)], gap: 4)),
                    Toggle(ghost, 'Ghost Mode', (v) => _run(vm.setGhostMode(v))),
                  ],
                  gap: 12,
                  fill: true,
                ),
              ),
              Opacity(
                opacity: ghost ? 0.5 : 1,
                child: Col(
                  [
                    ZCard([
                      SettingRow(
                        tr('Share my location'),
                        subtitle: p.sharingEnabled
                            ? (p.shareUntil != null ? '${tr('Until')} ${Time.range(p.shareUntil, null)}' : tr('Until you turn it off'))
                            : tr("Off — friends can't see you"),
                        trailing: Toggle(p.sharingEnabled, 'Share my location', (on) => _run(vm.setSharing(on)), enabled: !ghost),
                      ),
                    ], pad: 4),
                    Col(
                      [
                        const T('Who can see my location', 13, Z.navy, w: semiBold),
                        ZCard(
                          [
                            for (final (value, icon, label) in const [
                              ('FRIENDS', 's07/users1', 'Friends Only'),
                              ('CLOSE_FRIENDS', 's07/lock_keyhole', 'Close Friends'),
                            ])
                              Bx(
                                w: double.infinity,
                                minH: 48,
                                r: 10,
                                bg: p.audience == value ? const Color(0xFFF5F2FD) : Z.white,
                                pad: const EdgeInsets.symmetric(horizontal: 12),
                                onTap: () => _run(vm.setAudience(value)),
                                child: Rw(
                                  [
                                    Svg(icon),
                                    Expanded(child: T(label, 13, Z.navy, w: p.audience == value ? semiBold : medium)),
                                    if (p.audience == value) const Svg('s07/check'),
                                  ],
                                  gap: 10,
                                  fill: true,
                                ),
                              ),
                          ],
                          pad: 4,
                          gap: 0,
                        ),
                      ],
                      gap: 8,
                      fill: true,
                    ),
                    Col(
                      [
                        const T('Share for', 13, Z.navy, w: semiBold),
                        Segmented([for (final l in _durationLabels) tr(l)], vm.durationIndex, (i) => _run(vm.setDuration(i))),
                        const T('Sharing stops automatically when the time is up.', 11, Z.secondary),
                      ],
                      gap: 8,
                      fill: true,
                    ),
                    Col(
                      [
                        SectionTitle(tr('Hidden from'), action: tr('Edit list'), onAction: () => _editHidden()),
                        const T('These friends won’t see your location.', 11, Z.secondary),
                        ZCard([
                          if (hidden.isEmpty) T(tr('Nobody — all chosen friends can see you.'), 12, Z.secondary),
                          for (final f in hidden)
                            Rw(
                              [
                                Avatar(f.user, 32),
                                Expanded(child: Col([T(f.user.displayName, 12, Z.navy, w: semiBold), T('@${f.user.username}', 10, Z.secondary)])),
                                const Svg('s07/eye_off'),
                              ],
                              gap: 10,
                              fill: true,
                            ),
                        ], pad: 12),
                      ],
                      gap: 10,
                      fill: true,
                    ),
                    ZCard([
                      SettingRow(
                        tr('Precise location'),
                        subtitle: tr('Share an exact spot when visible. Off: about 1 km.'),
                        trailing: Toggle(p.precise, 'Precise location', (v) => _run(vm.setPrecise(v)), enabled: !ghost),
                      ),
                    ], pad: 4),
                    ZCard([
                      SettingRow(
                        tr('Let others find me by search'),
                        subtitle: tr('Off: people find you only by typing your exact username.'),
                        trailing: Toggle(p.discoverable, 'Let others find me by search', (v) => _run(vm.setDiscoverable(v))),
                      ),
                    ], pad: 4),
                  ],
                  gap: 16,
                  fill: true,
                ),
              ),
              const Rw(
                [Svg('s07/lock_keyhole1'), T('Ghost Mode overrides all sharing settings.', 10, Z.secondary)],
                gap: 5,
                fill: true,
                main: MainAxisAlignment.center,
              ),
            ]),
          ],
          fill: true,
          max: true,
        ),
      );
    },
  );

  void _editHidden() {
    final friends = vm.friends;
    final chosen = {...vm.privacy.hiddenFrom};
    showSheet<void>(
      (context, setSheet) => Col(
        [
          T(tr('Hide my location from'), 18, Z.navy, w: extraBold),
          if (friends.isEmpty) T(tr('You have no friends yet.'), 13, Z.secondary),
          for (final f in friends)
            Bx(
              minH: 52,
              onTap: () => setSheet(() => chosen.contains(f.user.id) ? chosen.remove(f.user.id) : chosen.add(f.user.id)),
              child: Rw(
                [
                  Avatar(f.user, 36),
                  Expanded(child: T(f.user.displayName, 14, Z.navy, w: semiBold)),
                  Toggle(chosen.contains(f.user.id), f.user.displayName, (on) => setSheet(() => on ? chosen.add(f.user.id) : chosen.remove(f.user.id))),
                ],
                gap: 10,
                fill: true,
              ),
            ),
          PrimaryButton(tr('Save'), () {
            closeSheet(context);
            _run(vm.setHiddenFrom(chosen));
          }),
        ],
        gap: 14,
        fill: true,
      ),
    );
  }
}
