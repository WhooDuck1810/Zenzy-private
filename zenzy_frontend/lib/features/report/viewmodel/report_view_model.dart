import 'package:flutter/foundation.dart';

import '../data/report_repository.dart';

/// Lý do báo cáo mà API nhận, theo thứ tự hiện trên form.
const reportReasons = ['SPAM', 'SCAM', 'HARASSMENT', 'ILLEGAL', 'SENSITIVE', 'OTHER'];

enum ReportOutcome {
  /// Báo cáo mới đã tới người kiểm duyệt.
  sent,

  /// Người này đã báo cáo mục này rồi; server không tạo thêm (SEQ-05).
  alreadyReported,
  failed,
}

/// UC-16: báo cáo một bài đăng, sự kiện, cửa hàng hoặc người dùng.
class ReportViewModel extends ChangeNotifier {
  ReportViewModel(this._repo, {required this.targetType, required this.targetId});

  final ReportRepository _repo;

  /// `POST`, `EVENT`, `SHOP` hoặc `USER`.
  final String targetType;
  final String targetId;

  String? reason;
  String note = '';
  bool busy = false;

  /// Lỗi của lần gửi gần nhất, null nếu chưa có.
  Object? error;

  bool _disposed = false;

  bool get canSubmit => reason != null && !busy;

  void selectReason(String code) {
    reason = code;
    _notify();
  }

  void setNote(String v) => note = v;

  Future<ReportOutcome> submit() async {
    if (!canSubmit) return ReportOutcome.failed;
    busy = true;
    error = null;
    _notify();
    try {
      final r = await _repo.report(targetType, targetId, reason!, note.trim());
      return r.created ? ReportOutcome.sent : ReportOutcome.alreadyReported;
    } catch (e) {
      error = e;
      return ReportOutcome.failed;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
