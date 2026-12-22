import '../../../../core/network/dio_client.dart';
import '../models/contact_dto.dart';

abstract class ContactRemoteDataSource {
  Future<UsersResponseDto> getUsers({required int limit, required int skip});

  Future<List<ContactDto>> searchUsers(String query);

  Future<ContactDto> getUser(int id);

  Future<ContactDto> createUser(Map<String, dynamic> payload);

  Future<ContactDto> updateUser(int id, Map<String, dynamic> payload);

  Future<void> deleteUser(int id);
}

class DioContactRemoteDataSource implements ContactRemoteDataSource {
  DioContactRemoteDataSource(this._client);

  final DioClient _client;

  @override
  Future<UsersResponseDto> getUsers({
    required int limit,
    required int skip,
  }) async {
    final response = await _client.getJson(
      '/users',
      queryParameters: {'limit': limit, 'skip': skip},
    );
    final decoded = _asMap(response);
    return UsersResponseDto.fromJson(decoded);
  }

  @override
  Future<List<ContactDto>> searchUsers(String query) async {
    final response = await _client.getJson(
      '/users/search',
      queryParameters: {'q': query},
    );
    final decoded = _asMap(response);
    return UsersResponseDto.fromJson(decoded).users;
  }

  @override
  Future<ContactDto> getUser(int id) async {
    final response = await _client.getJson('/users/$id');
    return ContactDto.fromJson(_asMap(response));
  }

  @override
  Future<ContactDto> createUser(Map<String, dynamic> payload) async {
    final response = await _client.postJson('/users/add', data: payload);
    return ContactDto.fromJson(_asMap(response));
  }

  @override
  Future<ContactDto> updateUser(int id, Map<String, dynamic> payload) async {
    final response = await _client.putJson('/users/$id', data: payload);
    return ContactDto.fromJson(_asMap(response));
  }

  @override
  Future<void> deleteUser(int id) async {
    await _client.deleteJson('/users/$id');
  }

  Map<String, dynamic> _asMap(dynamic response) {
    if (response is! Map<String, dynamic>) {
      throw const FormatException('API response was not a JSON object');
    }
    return response;
  }
}
