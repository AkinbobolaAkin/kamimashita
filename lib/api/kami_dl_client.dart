import 'dart:convert';

import 'package:dio/dio.dart';

/// Service wrapper for the local kami-dl API.
class KamiDlClient {
  KamiDlClient({String baseUrl = defaultBaseUrl})
    : baseUrl = _normalizeBaseUrl(baseUrl),
      _dio = Dio(
        BaseOptions(
          baseUrl: _normalizeBaseUrl(baseUrl),
          connectTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 2),
          sendTimeout: const Duration(seconds: 2),
          headers: const {'Content-Type': 'application/json'},
        ),
      );

  static const String defaultBaseUrl = 'http://localhost:8765';

  final Dio _dio;
  final String baseUrl;

  String get statusUrl => '$baseUrl/status';

  Future<Map<String, dynamic>?> getStatus() async {
    final response = await _dio.get<Object>(
      '/status',
      options: Options(validateStatus: (status) => status != null),
    );
    final statusCode = response.statusCode ?? 0;
    if (statusCode < 200 || statusCode >= 300) {
      return null;
    }
    return _decodeJsonMap(response.data);
  }

  Future<void> addJobs(List<String> ids) async {
    await _dio.post<Object>('/queue', data: <String, Object>{'ids': ids});
  }

  Future<List<String>> getOwnedGalleryIds() async {
    final response = await _dio.get<Object>('/owned');
    return _decodeStringList(response.data);
  }

  Future<Map<String, dynamic>> searchGalleries({
    required String query,
    required int page,
    required String sort,
  }) async {
    final response = await _dio.get<Object>(
      '/search',
      queryParameters: <String, Object>{
        'query': query,
        'page': page,
        'sort': sort,
      },
      options: Options(
        receiveTimeout: const Duration(seconds: 12),
        sendTimeout: const Duration(seconds: 8),
      ),
    );
    return _decodeJsonMap(response.data);
  }

  Future<void> queueGalleryIds(List<String> ids) async {
    await addJobs(ids);
  }

  String thumbnailUrl(String path) {
    return Uri.parse(
      '$baseUrl/thumbnail',
    ).replace(queryParameters: <String, String>{'path': path}).toString();
  }

  Future<void> startQueue() async {
    await _dio.post<Object>('/start');
  }

  Future<void> pauseQueue() async {
    await _dio.post<Object>('/pause');
  }

  Future<void> clearFailed() async {
    await _dio.delete<Object>('/jobs');
  }

  Future<void> cancelJob(String id) async {
    await _dio.delete<Object>('/jobs/$id');
  }

  Future<void> retryJob(String id) async {
    await _dio.post<Object>('/jobs/$id/retry');
  }

  Future<List<String>> getLogs() async {
    final response = await _dio.get<Object>('/logs');
    return _decodeLogLines(response.data);
  }

  static String _normalizeBaseUrl(String value) {
    var normalized = value.trim();
    if (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  static Map<String, dynamic> _decodeJsonMap(Object? data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    }
    return const <String, dynamic>{};
  }

  static List<String> _decodeLogLines(Object? data) {
    if (data is List) {
      return data.map((entry) => entry.toString()).toList(growable: false);
    }
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is List) {
        return decoded.map((entry) => entry.toString()).toList(growable: false);
      }
    }
    return const [];
  }

  static List<String> _decodeStringList(Object? data) {
    if (data is List) {
      return data.map((entry) => entry.toString()).toList(growable: false);
    }
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is List) {
        return decoded.map((entry) => entry.toString()).toList(growable: false);
      }
    }
    return const [];
  }
}
