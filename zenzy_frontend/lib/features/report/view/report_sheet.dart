import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../viewmodel/report_view_model.dart';

/// Nhãn của từng mục trong `reportReasons`.
const _reasonLabels = ['Spam', 'Scam', 'Harassment', 'Illegal content', 'Sensitive content', 'Other'];

/// UC-16: mở form báo cáo một bài đăng, sự kiện, cửa hàng hoặc người dùng. [onReported] chạy sau khi gửi
/// thành công. Lựa chọn và việc gửi nằm ở [ReportViewModel].
void showReport(String targetType, String targetId, {VoidCallback? onReported}) {
  final vm = ReportViewModel(app.reports, targetType: targetType, targetId: targetId);

  Future<void> send(BuildContext context) async {
    final outcome = await vm.submit();
    if (outcome == ReportOutcome.failed) {
      if (vm.error != null) toast(errorText(vm.error!));
      return;
    }
    toast(tr(outcome == ReportOutcome.sent ? 'Thanks. The report was sent to our moderators.' : 'You already reported this.'));
    onReported?.call();
    if (context.mounted) closeSheet(context);
  }

  showSheet<void>((context, _) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Col([
          T(tr('Report'), 20, Z.navy, w: extraBold),
          const T('Why are you reporting this? Our moderators review every report.', 13, Z.secondary, lh: 1.4),
          for (final (i, code) in reportReasons.indexed)
            Bx(
              w: double.infinity,
              minH: 48,
              r: 12,
              bg: vm.reason == code ? const Color(0xFFF5F2FD) : Z.white,
              border: vm.reason == code ? Z.purple : Z.line,
              pad: const EdgeInsets.symmetric(horizontal: 14),
              onTap: () => vm.selectReason(code),
              child: Rw([Expanded(child: T(_reasonLabels[i], 14, Z.navy, w: semiBold)), if (vm.reason == code) const Svg('s07/check')], fill: true),
            ),
          Field(vm.note, vm.setNote, 'Add a note (optional)', maxLength: 500),
          PrimaryButton(tr('Send report'), () => send(context), enabled: vm.reason != null, loading: vm.busy),
        ], gap: 14, fill: true),
      )).whenComplete(vm.dispose);
}
