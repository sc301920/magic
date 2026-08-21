import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.noPassword = false,
    this.retryAfterSeconds,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final bool noPassword;
  final int? retryAfterSeconds;

  /// 未完善注册资料的 403 不是登录失效。
  bool get isAuthFailure =>
      (statusCode == 401 || statusCode == 403) &&
      code != 'registration_incomplete';

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _http = http.Client();

  Future<Map<String, dynamic>> get(
    String path, {
    String? accessToken,
  }) async {
    return _request('GET', path, accessToken: accessToken);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    return _request('POST', path, body: body, accessToken: accessToken);
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    return _request('PATCH', path, body: body, accessToken: accessToken);
  }

  Future<List<int>> getBytes(
    String path, {
    String? accessToken,
  }) async {
    final Uri uri = ApiConfig.uri(path);
    final Map<String, String> headers = <String, String>{
      'Accept': '*/*',
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };
    final http.Response response = await _http.get(uri, headers: headers);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    Map<String, dynamic>? json;
    if (response.body.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          json = decoded;
        }
      } catch (_) {
        // ignore non-json error body
      }
    }
    throw _parseError(response.statusCode, json);
  }

  Future<List<Map<String, dynamic>>> getList(
    String path, {
    String? accessToken,
  }) async {
    return _requestList('GET', path, accessToken: accessToken);
  }

  Future<void> delete(
    String path, {
    String? accessToken,
  }) async {
    await _request(
      'DELETE',
      path,
      accessToken: accessToken,
      allowEmpty: true,
    );
  }

  Future<void> postEmpty(
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    await _request(
      'POST',
      path,
      body: body,
      accessToken: accessToken,
      allowEmpty: true,
    );
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required String fieldName,
    required String filename,
    required List<int> bytes,
    String? mimeType,
    String? accessToken,
    void Function(double progress)? onSendProgress,
  }) async {
    final Uri uri = ApiConfig.uri(path);
    final http.MultipartRequest request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json';
    if (accessToken != null && accessToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }

    final int total = bytes.length;
    int sent = 0;
    final Stream<List<int>> byteStream = Stream<List<int>>.fromIterable(
      <List<int>>[
        for (int i = 0; i < bytes.length; i += 64 * 1024)
          bytes.sublist(i, math.min(i + 64 * 1024, bytes.length)),
      ],
    ).map((List<int> chunk) {
      sent += chunk.length;
      if (onSendProgress != null && total > 0) {
        onSendProgress((sent / total).clamp(0.0, 1.0));
      }
      return chunk;
    });

    request.files.add(
      http.MultipartFile(
        fieldName,
        http.ByteStream(byteStream),
        total,
        filename: filename,
        contentType: mimeType == null ? null : MediaType.parse(mimeType),
      ),
    );

    final http.StreamedResponse streamed = await _http
        .send(request)
        .timeout(const Duration(minutes: 2));
    final http.Response response = await http.Response.fromStream(streamed)
        .timeout(const Duration(seconds: 30));

    Map<String, dynamic>? json;
    if (response.body.isNotEmpty) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        json = decoded;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      onSendProgress?.call(1);
      return json ?? <String, dynamic>{};
    }
    throw _parseError(response.statusCode, json);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
    bool allowEmpty = false,
  }) async {
    final Uri uri = ApiConfig.uri(path);
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    final http.Response response;
    switch (method) {
      case 'GET':
        response = await _http.get(uri, headers: headers);
        break;
      case 'POST':
        response = await _http.post(
          uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        );
        break;
      case 'PATCH':
        response = await _http.patch(
          uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        );
        break;
      case 'DELETE':
        response = await _http.delete(uri, headers: headers);
        break;
      default:
        throw ApiException('不支持的 HTTP 方法: $method');
    }

    if (response.statusCode == 204 ||
        (allowEmpty && response.body.isEmpty)) {
      return <String, dynamic>{};
    }

    Map<String, dynamic>? json;
    if (response.body.isNotEmpty) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        json = decoded;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json ?? <String, dynamic>{};
    }

    throw _parseError(response.statusCode, json);
  }

  Future<List<Map<String, dynamic>>> _requestList(
    String method,
    String path, {
    String? accessToken,
  }) async {
    final Uri uri = ApiConfig.uri(path);
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
    };
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    final http.Response response;
    switch (method) {
      case 'GET':
        response = await _http.get(uri, headers: headers);
        break;
      default:
        throw ApiException('不支持的 HTTP 方法: $method');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) {
        return <Map<String, dynamic>>[];
      }
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((Map<dynamic, dynamic> e) => Map<String, dynamic>.from(e))
            .toList();
      }
      throw ApiException('服务器返回了非列表数据');
    }

    Map<String, dynamic>? json;
    if (response.body.isNotEmpty) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        json = decoded;
      }
    }
    throw _parseError(response.statusCode, json);
  }

  ApiException _parseError(int status, Map<String, dynamic>? json) {
    final String code = json?['code'] as String? ?? 'http_$status';
    String message =
        json?['message'] as String? ?? json?['error'] as String? ?? '';
    if (message.isEmpty) {
      if (status == 401 || status == 403) {
        message = '登录已过期，请重新登录';
      } else {
        message = '请求失败（$status）';
      }
    } else if (status == 403 && message == 'Forbidden') {
      message = '登录已过期，请重新登录';
    }
    final int? retryAfter = json?['retryAfter'] as int?;

    return ApiException(
      message,
      statusCode: status,
      code: code,
      noPassword: code == 'no_password',
      retryAfterSeconds: retryAfter,
    );
  }

  void close() => _http.close();
}
