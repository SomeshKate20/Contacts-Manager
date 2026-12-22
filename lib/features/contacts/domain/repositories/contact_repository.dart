import '../entities/contact.dart';

abstract class ContactRepository {
  Stream<List<Contact>> watchContacts();

  Stream<Contact?> watchContact(String localId);

  Future<bool> refreshPage({required int limit, required int skip});

  Future<void> searchContacts(String query);

  Future<void> fetchContact(int serverId);

  Future<String> createContact(ContactDraft draft);

  Future<void> updateContact(String localId, ContactDraft draft);

  Future<void> deleteContact(String localId);
}

class ContactNotFoundException implements Exception {
  const ContactNotFoundException(this.localId);

  final String localId;

  @override
  String toString() => 'Contact not found: $localId';
}
