import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Báo cáo (spec 4.5, COMP-10, UC-16). Mỗi người chỉ báo cáo một mục một lần; gửi
/// lại thì server trả `created: false` (SEQ-05).
class ReportRepository {
  ReportRepository(this._api);
  final Api _api;

  Future<ReportResult> report(String targetType, String targetId, String reason, String note) async => ReportResult.fromJson(await _api.send(
      'POST', 'reports',
      json: {'target_type': targetType, 'target_id': targetId, 'reason': reason, 'note': note}, key: Api.newKey()));
}
