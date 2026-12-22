import 'package:freezed_annotation/freezed_annotation.dart';

part 'contact_dto.freezed.dart';
part 'contact_dto.g.dart';

@freezed
abstract class ContactDto with _$ContactDto {
  const factory ContactDto({
    required int id,
    @JsonKey(name: 'firstName') String? firstName,
    @JsonKey(name: 'lastName') String? lastName,
    String? email,
    String? phone,
    @JsonKey(name: 'image') String? avatar,
  }) = _ContactDto;

  factory ContactDto.fromJson(Map<String, dynamic> json) =>
      _$ContactDtoFromJson(json);
}

@freezed
abstract class UsersResponseDto with _$UsersResponseDto {
  const factory UsersResponseDto({
    required List<ContactDto> users,
    required int total,
    required int skip,
    required int limit,
  }) = _UsersResponseDto;

  factory UsersResponseDto.fromJson(Map<String, dynamic> json) =>
      _$UsersResponseDtoFromJson(json);
}
