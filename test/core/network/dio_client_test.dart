import 'package:contacts_manager/core/network/dio_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

void main() {
  test('maps 404 responses to a notFound ApiException', () async {
    final dio = MockDio();
    final requestOptions = RequestOptions(path: '/users/999');
    when(
      () => dio.get<dynamic>(
        '/users/999',
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenThrow(
      DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 404,
        ),
        type: DioExceptionType.badResponse,
      ),
    );

    final client = DioClient(dio: dio);

    await expectLater(
      client.getJson('/users/999'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.kind, 'kind', ApiErrorKind.notFound)
            .having((error) => error.statusCode, 'statusCode', 404),
      ),
    );
  });
}
