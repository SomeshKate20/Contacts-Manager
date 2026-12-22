import 'package:dio/dio.dart';

enum ApiErrorKind { canceled, network, timeout, notFound, server, api }

class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.cause,
  });

  final ApiErrorKind kind;
  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => 'ApiException($kind, $statusCode, $message)';
}

class DioClient {
  DioClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://dummyjson.com',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 20),
              headers: {'Accept': 'application/json'},
            ),
          );

  final Dio _dio;

  Future<dynamic> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      _request(() => _dio.get<dynamic>(path, queryParameters: queryParameters));

  Future<dynamic> postJson(String path, {Object? data}) =>
      _request(() => _dio.post<dynamic>(path, data: data));

  Future<dynamic> putJson(String path, {Object? data}) =>
      _request(() => _dio.put<dynamic>(path, data: data));

  Future<dynamic> deleteJson(String path) =>
      _request(() => _dio.delete<dynamic>(path));

  Future<dynamic> _request(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      return response.data;
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  ApiException _mapError(DioException error) {
    final statusCode = error.response?.statusCode;
    if (error.type == DioExceptionType.cancel) {
      return ApiException(
        kind: ApiErrorKind.canceled,
        message: 'Request canceled',
        statusCode: statusCode,
        cause: error,
      );
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return ApiException(
        kind: ApiErrorKind.timeout,
        message: 'Request timed out',
        statusCode: statusCode,
        cause: error,
      );
    }
    if (error.type == DioExceptionType.connectionError) {
      return ApiException(
        kind: ApiErrorKind.network,
        message: 'No network connection',
        statusCode: statusCode,
        cause: error,
      );
    }
    if (statusCode == 404) {
      return ApiException(
        kind: ApiErrorKind.notFound,
        message: 'Resource not found',
        statusCode: statusCode,
        cause: error,
      );
    }
    if (statusCode != null && statusCode >= 500) {
      return ApiException(
        kind: ApiErrorKind.server,
        message: 'Server error',
        statusCode: statusCode,
        cause: error,
      );
    }
    if (statusCode != null) {
      return ApiException(
        kind: ApiErrorKind.api,
        message: 'Request failed',
        statusCode: statusCode,
        cause: error,
      );
    }
    return ApiException(
      kind: ApiErrorKind.network,
      message: 'Network request failed',
      cause: error,
    );
  }
}
