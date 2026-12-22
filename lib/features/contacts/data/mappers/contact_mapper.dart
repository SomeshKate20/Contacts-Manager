import '../../domain/entities/contact.dart';
import '../models/contact_dto.dart';

class ContactMapper {
  const ContactMapper();

  Contact fromDto({
    required ContactDto dto,
    required String localId,
    required DateTime updatedAt,
  }) {
    return Contact(
      localId: localId,
      serverId: dto.id,
      firstName: dto.firstName ?? '',
      lastName: dto.lastName ?? '',
      email: dto.email ?? '',
      phone: dto.phone ?? '',
      avatar: dto.avatar,
      syncStatus: ContactSyncStatus.synced,
      isDeleted: false,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toApiPayload(Contact contact) => {
    'firstName': contact.firstName,
    'lastName': contact.lastName,
    'email': contact.email,
    'phone': contact.phone,
    'image': contact.avatar,
  };
}
