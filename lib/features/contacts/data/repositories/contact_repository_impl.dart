import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../domain/entities/contact.dart';
import '../../domain/repositories/contact_repository.dart';
import '../datasources/contact_local_data_source.dart';
import '../datasources/contact_remote_data_source.dart';
import '../mappers/contact_mapper.dart';

class ContactRepositoryImpl implements ContactRepository {
  ContactRepositoryImpl({
    required ContactRemoteDataSource remote,
    required ContactLocalDataSource local,
    required Uuid uuid,
  }) : this._(remote, local, uuid);

  ContactRepositoryImpl._(this._remote, this._local, this._uuid);

  final ContactRemoteDataSource _remote;
  final ContactLocalDataSource _local;
  final Uuid _uuid;
  final ContactMapper _mapper = const ContactMapper();

  @override
  Stream<List<Contact>> watchContacts() => _local.watchContacts();

  @override
  Stream<Contact?> watchContact(String localId) => _local.watchContact(localId);

  @override
  Future<bool> refreshPage({required int limit, required int skip}) async {
    final response = await _remote.getUsers(limit: limit, skip: skip);
    final now = DateTime.now().toUtc();
    final contacts = response.users
        .map(
          (dto) =>
              _mapper.fromDto(dto: dto, localId: _uuid.v4(), updatedAt: now),
        )
        .toList(growable: false);
    await _local.mergeServerContacts(contacts);
    return skip + response.users.length < response.total;
  }

  @override
  Future<void> searchContacts(String query) async {
    final dtos = await _remote.searchUsers(query);
    final now = DateTime.now().toUtc();
    final contacts = dtos
        .map(
          (dto) =>
              _mapper.fromDto(dto: dto, localId: _uuid.v4(), updatedAt: now),
        )
        .toList(growable: false);
    await _local.mergeServerContacts(contacts);
  }

  @override
  Future<void> fetchContact(int serverId) async {
    final dto = await _remote.getUser(serverId);
    final contact = _mapper.fromDto(
      dto: dto,
      localId: _uuid.v4(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _local.mergeServerContacts([contact]);
  }

  @override
  Future<String> createContact(ContactDraft draft) async {
    final now = DateTime.now().toUtc();
    final contact = Contact(
      localId: _uuid.v4(),
      serverId: null,
      firstName: draft.firstName,
      lastName: draft.lastName,
      email: draft.email,
      phone: draft.phone,
      avatar: draft.avatar,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    final entry = OutboxEntry(
      id: _uuid.v4(),
      contactLocalId: contact.localId,
      operation: OutboxOperation.create,
      payload: jsonEncode(contact.toJson()),
      attempts: 0,
      nextAttemptAt: now,
      lastError: null,
    );
    await _local.writeContactChange(contact, entry);
    return contact.localId;
  }

  @override
  Future<void> updateContact(String localId, ContactDraft draft) async {
    final existing = await _local.getContact(localId);
    if (existing == null) {
      throw ContactNotFoundException(localId);
    }
    final now = DateTime.now().toUtc();
    final contact = existing.copyWith(
      firstName: draft.firstName,
      lastName: draft.lastName,
      email: draft.email,
      phone: draft.phone,
      avatar: draft.avatar,
      syncStatus: ContactSyncStatus.pending,
      updatedAt: now,
    );
    final entry = OutboxEntry(
      id: _uuid.v4(),
      contactLocalId: localId,
      operation: OutboxOperation.update,
      payload: jsonEncode(contact.toJson()),
      attempts: 0,
      nextAttemptAt: now,
      lastError: null,
    );
    await _local.writeContactChange(contact, entry);
  }

  @override
  Future<void> deleteContact(String localId) async {
    final existing = await _local.getContact(localId);
    if (existing == null) {
      throw ContactNotFoundException(localId);
    }
    if (existing.isDeleted) {
      return;
    }
    final now = DateTime.now().toUtc();
    final contact = existing.copyWith(
      syncStatus: ContactSyncStatus.pending,
      isDeleted: true,
      updatedAt: now,
    );
    final entry = OutboxEntry(
      id: _uuid.v4(),
      contactLocalId: localId,
      operation: OutboxOperation.delete,
      payload: jsonEncode(contact.toJson()),
      attempts: 0,
      nextAttemptAt: now,
      lastError: null,
    );
    await _local.writeContactChange(contact, entry);
  }
}
