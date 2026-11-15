import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/report/data/report_repository.dart';

import '../../support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('ReportRepository (UC-16)', () {
    test('report sends the target, reason and an idempotency key', () async {
      api.response = {'created': true};
      final r = await ReportRepository(api).report('POST', 'p1', 'SPAM', 'ads');
      expect(sent(), ('POST', 'reports'));
      expect(api.sent.single.json, {'target_type': 'POST', 'target_id': 'p1', 'reason': 'SPAM', 'note': 'ads'});
      expect(api.sent.single.key, isNotEmpty);
      expect(r.created, isTrue);
    });
  });
}
