import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'local_files.dart';
import 'models.dart';
import 'token_store.dart';

/// Lỗi do API trả về: `{ code, message, timestamp }` (spec 5.3.1).
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, {this.retryAfter});
  final int status;
  final String code;
  final String message;

  /// Giây phải chờ trước khi thử lại (ví dụ tài khoản bị khoá tạm vì sai mật khẩu).
  final int? retryAfter;
  @override
  String toString() => message;
}

/// Lỗi mạng (mất kết nối, quá thời gian). Màn hình hiện trạng thái offline cho lỗi này.
class OfflineException implements Exception {
  OfflineException([this.cause]);
  final Object? cause;
  @override
  String toString() => 'No connection';
}

/// Một giá trị từ API, hoặc từ bộ nhớ đệm trên máy khi mất mạng (NFR-05).
class Fetched<T> {
  const Fetched(this.value, {this.offline = false});
  final T value;
  final bool offline;
}

Fetched<T> online<T>(T v) => Fetched(v);

/// HTTP client cho Zenzy REST API: gắn Bearer token mọi request, tự làm mới token (xoay vòng) khi gặp 401
/// (NFR-08), idempotency key cho các thao tác ghi có thể thử lại (NFR-06), và lưu kết quả đọc ra file để
/// dùng khi offline (NFR-05).
class Api {
  Api(String baseUrl, this.tokens)
      : base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
        _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(seconds: 20),
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ));

  final String base;
  final TokenStore tokens;
  final Dio _dio;

  /// Gọi khi refresh token không còn hợp lệ: người dùng phải đăng nhập lại.
  VoidCallback onSessionExpired = () {};

  /// Chờ trước mỗi lần tự thử lại khi mạng chập chờn (giãn dần). Chỉ thử lại thao tác an toàn khi gửi hai lần: đọc (GET),
  /// hoặc ghi có idempotency key (NFR-06).
  List<Duration> retryDelays = const [Duration(milliseconds: 400), Duration(milliseconds: 1200)];

  Future<String?>? _refreshing;

  static String newKey() => const Uuid().v4();

  String url(String path) => base + (path.startsWith('/') ? path.substring(1) : path);

  /// Trả về access token hợp lệ sau khi [stale] bị từ chối: nếu nơi khác đã làm mới thì dùng lại,
  /// không thì làm mới đúng một lần. Refresh token chỉ dùng được một lần (xoay vòng), nên mọi lần làm mới
  /// đều phải qua đây.
  Future<String?> refreshIfStale(String? stale) async {
    final current = tokens.access;
    if (current != null && current != stale) return current;
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<String?> _refresh() async {
    final refresh = tokens.refresh;
    if (refresh == null) return null;
    try {
      final res = await _dio.post<String>(url('auth/refresh'),
          data: jsonEncode({'refresh_token': refresh}), options: Options(contentType: 'application/json'));
      final code = res.statusCode ?? 0;
      if (code >= 200 && code < 300) {
        final t = Tokens.fromJson(asJson(jsonDecode(res.data ?? '{}')));
        await tokens.save(t.accessToken, t.refreshToken);
        return t.accessToken;
      }
      // Chỉ kết thúc phiên nếu trong lúc đó không ai xoay vòng cặp token.
      if ((code == 401 || code == 403) && tokens.refresh == refresh) {
        await tokens.clear();
        onSessionExpired();
      }
      return null;
    } on DioException {
      return null;
    }
  }

  /// Gọi API và trả về JSON đã giải mã (null nếu 204). Ném [ApiException] / [OfflineException].
  Future<dynamic> raw(String method, String path, {Map<String, dynamic>? query, Object? json, String? idempotencyKey}) async {
    final q = <String, dynamic>{
      for (final e in (query ?? const <String, dynamic>{}).entries)
        if (e.value != null) e.key: e.value.toString(),
    };
    Future<Response<String>> once(String? token) {
      final headers = <String, dynamic>{
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
        if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
      };
      return _dio.request<String>(
        url(path),
        queryParameters: q,
        data: json != null ? jsonEncode(json) : (method == 'GET' ? null : '{}'),
        options: Options(method: method, headers: headers, contentType: 'application/json'),
      );
    }

    final canRetry = method == 'GET' || idempotencyKey != null;
    Future<Response<String>> send(String? token) async {
      for (var i = 0;; i++) {
        final last = !canRetry || i >= retryDelays.length;
        try {
          final res = await once(token);
          // 502-504 từ proxy: server đang khởi động lại.
          if (last || !const {502, 503, 504}.contains(res.statusCode)) return res;
        } on DioException catch (e) {
          // Quá thời gian thì người dùng đã chờ lâu rồi: báo ngay, không thử lại.
          if (last || (e.type != DioExceptionType.connectionError && e.type != DioExceptionType.unknown)) rethrow;
        }
        await Future<void>.delayed(retryDelays[i]);
      }
    }

    try {
      final sent = tokens.access;
      var res = await send(sent);
      if (res.statusCode == 401 && !path.startsWith('auth/')) {
        final fresh = await refreshIfStale(sent);
        if (fresh != null) res = await send(fresh);
      }
      final status = res.statusCode ?? 0;
      final text = res.data ?? '';
      if (status < 200 || status >= 300) throw _errorOf(status, text);
      if (text.isEmpty) return null;
      return jsonDecode(text);
    } on DioException catch (e) {
      debugPrint('ZenzyApi $method $path failed: ${e.type} ${e.message}');
      throw OfflineException(e);
    }
  }

  ApiException _errorOf(int status, String text) {
    try {
      final o = asJson(jsonDecode(text));
      final retry = o['retry_after'];
      return ApiException(status, str(o['code'], 'HTTP_$status'), str(o['message'], 'Error $status'),
          retryAfter: retry is num ? retry.toInt() : null);
    } catch (_) {
      return ApiException(status, 'HTTP_$status', 'Error $status');
    }
  }

  Future<Json> get(String path, [Map<String, dynamic>? query]) async => asJson(await raw('GET', path, query: query));

  Future<Json> send(String method, String path, {Object? json, String? key}) async =>
      asJson(await raw(method, path, json: json, idempotencyKey: key));

  Future<void> call(String method, String path, {Object? json, String? key}) => raw(method, path, json: json, idempotencyKey: key);

  // ---- bộ nhớ đệm offline -------------------------------------------------------------------

  String _cacheName(String key) {
    final safe = '${tokens.userId}_$key'.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    return 'api-cache/$safe.json';
  }

  /// GET có bản sao trên máy: dữ liệu mới khi có mạng, bản lưu gần nhất (đánh dấu offline) khi không.
  Future<Fetched<T>> getCached<T>(String cacheKey, String path, T Function(Json) parse, [Map<String, dynamic>? query]) async {
    final name = _cacheName(cacheKey);
    try {
      final json = await get(path, query);
      unawaited(Future(() => writeLocal(name, jsonEncode(json))).catchError((_) {}));
      return Fetched(parse(json));
    } on OfflineException {
      final saved = await readLocal(name).catchError((_) => null);
      if (saved == null) rethrow;
      return Fetched(parse(asJson(jsonDecode(saved))), offline: true);
    }
  }

  Future<void> clearCache() async {
    try {
      await clearLocal('api-cache/');
    } catch (_) {}
  }

  // ---- upload ảnh ---------------------------------------------------------------------------

  /// Tải ảnh (đã nén ≤ 500 KB) qua upload có chữ ký (spec 5.3.7): xin vé từ API, rồi gửi form
  /// multipart thẳng tới địa chỉ lưu trữ.
  Future<String> upload(String purpose, Uint8List bytes, {String contentType = 'image/jpeg'}) async {
    final ticket = UploadTicket.fromJson(await send('POST', 'uploads/sign', json: {'purpose': purpose, 'content_type': contentType}));
    try {
      final form = FormData.fromMap({
        ...ticket.fields,
        'file': MultipartFile.fromBytes(bytes, filename: 'upload.jpg', contentType: DioMediaType.parse(contentType)),
      });
      final res = await Dio().post<String>(ticket.uploadUrl, data: form, options: Options(validateStatus: (_) => true));
      final code = res.statusCode ?? 0;
      if (code < 200 || code >= 300) throw ApiException(code, 'UPLOAD_FAILED', 'Upload failed ($code)');
    } on DioException catch (e) {
      throw OfflineException(e);
    }
    return ticket.publicUrl;
  }
}
