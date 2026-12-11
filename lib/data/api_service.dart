import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Port of the API layer from movie.py (search / get_works / get_episode).
class ApiService {
  ApiService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.baseUrl,
              connectTimeout: AppConfig.timeout,
              receiveTimeout: AppConfig.timeout,
              headers: const {
                'Accept': 'application/json',
                'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
                    '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36',
              },
            ));

  final Dio _dio;

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    if (AppConfig.apiKey.isEmpty) {
      throw ApiException(
          'مفتاح API غير مضبوط. شغّل التطبيق مع --dart-define=ARABY_KEY=...');
    }
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: query);
      dynamic body = res.data;
      if (body is String) {
        try {
          body = jsonDecode(body);
        } catch (_) {}
      }
      if (body is Map && body['ok'] == true) {
        return Map<String, dynamic>.from(body);
      }
      throw ApiException('استجابة غير صالحة من الخادم');
    } on DioException catch (e) {
      throw ApiException(_describe(e));
    }
  }

  String _describe(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'انتهت مهلة الاتصال، حاول مرة أخرى';
      case DioExceptionType.connectionError:
        return 'تعذّر الاتصال، تحقق من الإنترنت';
      case DioExceptionType.badResponse:
        return 'خطأ من الخادم (${e.response?.statusCode})';
      default:
        return 'حدث خطأ في الشبكة';
    }
  }

  Future<SearchPage> search(String q, {String? type, int page = 1}) async {
    final js = await _get('/search', query: {
      'q': q,
      if (type != null) 'type': type,
      'page': page,
    });
    final data = js['data'];
    final items = data is List
        ? data
            .whereType<Map>()
            .map((e) => Work.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <Work>[];
    final meta = js['meta'];
    final total = meta is Map ? int.tryParse('${meta['total']}') : null;
    return SearchPage(items: items, total: total);
  }

  /// Returns every match: a movie and a series may share the same ID.
  Future<List<Work>> getWorks(int id, {String? kind}) async {
    final found = <Work>[];
    final errors = <String>[];
    for (final k in kind != null ? [kind] : ['movie', 'series']) {
      try {
        final js = await _get('/${k == 'movie' ? 'movies' : 'series'}/$id');
        found.add(Work.fromJson(Map<String, dynamic>.from(js['data'] as Map)));
      } on ApiException catch (e) {
        errors.add(e.message);
      } on TypeError {
        errors.add('بيانات غير متوقعة من الخادم');
      }
    }
    if (found.isEmpty) throw ApiException(errors.join(' | '));
    return found;
  }

  Future<Episode> getEpisode(int id) async {
    final js = await _get('/episodes/$id');
    return Episode.fromJson(Map<String, dynamic>.from(js['data'] as Map));
  }
}
