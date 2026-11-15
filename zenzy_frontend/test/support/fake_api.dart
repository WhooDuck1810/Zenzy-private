import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/token_store.dart';

/// Một request mà [FakeApi] đã nhận.
class Sent {
  Sent(this.method, this.path, this.query, this.json, this.key);
  final String method;
  final String path;
  final Map<String, dynamic>? query;
  final Object? json;
  final String? key;
}

/// Api giả: không gọi mạng, trả [response] cho mọi request và ghi lại request đã nhận.
class FakeApi extends Api {
  FakeApi() : super('http://test.local/v1', TokenStore());

  final sent = <Sent>[];
  dynamic response;
  Object? failWith;

  @override
  Future<dynamic> raw(String method, String path, {Map<String, dynamic>? query, Object? json, String? idempotencyKey}) async {
    sent.add(Sent(method, path, query, json, idempotencyKey));
    final e = failWith;
    if (e != null) throw e;
    return response;
  }
}
