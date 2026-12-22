import 'package:contacts_manager/core/network/dio_client.dart';
import 'package:contacts_manager/features/contacts/data/database/app_database.dart'
    hide Contact, OutboxEntry;
import 'package:contacts_manager/features/contacts/data/datasources/contact_local_data_source.dart';
import 'package:contacts_manager/features/contacts/data/datasources/contact_remote_data_source.dart';
import 'package:contacts_manager/features/contacts/data/models/contact_dto.dart';
import 'package:contacts_manager/features/contacts/data/repositories/contact_repository_impl.dart';
import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:uuid/uuid.dart';

class MockContactRemoteDataSource extends Mock
    implements ContactRemoteDataSource {}

void main() {
  late AppDatabase database;
  late DriftContactLocalDataSource local;
  late MockContactRemoteDataSource remote;
  late ContactRepositoryImpl repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    local = DriftContactLocalDataSource(database);
    remote = MockContactRemoteDataSource();
    repository = ContactRepositoryImpl(
      remote: remote,
      local: local,
      uuid: const Uuid(),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('refresh writes API results to drift', () async {
    when(() => remote.getUsers(limit: 20, skip: 0)).thenAnswer(
      (_) async => const UsersResponseDto(
        users: [
          ContactDto(
            id: 7,
            firstName: 'Ada',
            lastName: 'Lovelace',
            email: 'ada@example.com',
            phone: '+1',
            avatar: null,
          ),
        ],
        total: 1,
        skip: 0,
        limit: 20,
      ),
    );

    await repository.refreshPage(limit: 20, skip: 0);

    final contact = await local.getContactByServerId(7);
    expect(contact, isNotNull);
    expect(contact!.fullName, 'Ada Lovelace');
    expect(contact.syncStatus, ContactSyncStatus.synced);
  });

  test('refresh preserves a pending local edit', () async {
    final now = DateTime.utc(2026);
    final pending = Contact(
      localId: 'local-pending',
      serverId: 7,
      firstName: 'Local',
      lastName: 'Edit',
      email: 'local@example.com',
      phone: '+2',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    final outbox = OutboxEntry(
      id: 'outbox-pending',
      contactLocalId: pending.localId,
      operation: OutboxOperation.update,
      payload: '{}',
      attempts: 0,
      nextAttemptAt: now,
      lastError: null,
    );
    await local.writeContactChange(pending, outbox);
    when(() => remote.getUsers(limit: 20, skip: 0)).thenAnswer(
      (_) async => const UsersResponseDto(
        users: [
          ContactDto(
            id: 7,
            firstName: 'Server',
            lastName: 'Value',
            email: 'server@example.com',
            phone: '+3',
            avatar: null,
          ),
        ],
        total: 1,
        skip: 0,
        limit: 20,
      ),
    );

    await repository.refreshPage(limit: 20, skip: 0);

    final contact = await local.getContactByServerId(7);
    expect(contact!.fullName, 'Local Edit');
    expect(contact.email, 'local@example.com');
  });

  test('create writes contact and outbox entry in one transaction', () async {
    final localId = await repository.createContact(
      const ContactDraft(
        firstName: 'Grace',
        lastName: 'Hopper',
        email: 'grace@example.com',
        phone: '+4',
        avatar: null,
      ),
    );

    final contact = await local.getContact(localId);
    final entries = await local.getOutboxEntries();
    expect(contact, isNotNull);
    expect(contact!.syncStatus, ContactSyncStatus.pending);
    expect(entries, hasLength(1));
    expect(entries.single.contactLocalId, localId);
    expect(entries.single.operation, OutboxOperation.create);
  });

  test('edit while create is queued keeps a single create payload', () async {
    final localId = await repository.createContact(
      const ContactDraft(
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+1',
        avatar: null,
      ),
    );

    await repository.updateContact(
      localId,
      const ContactDraft(
        firstName: 'Grace',
        lastName: 'Hopper',
        email: 'grace@example.com',
        phone: '+2',
        avatar: null,
      ),
    );

    final entries = await local.getOutboxEntries();
    final contact = await local.getContact(localId);
    expect(entries, hasLength(1));
    expect(entries.single.operation, OutboxOperation.create);
    expect(entries.single.payload, contains('"firstName":"Grace"'));
    expect(contact!.fullName, 'Grace Hopper');
  });

  test('delete while create is queued removes contact and outbox', () async {
    final localId = await repository.createContact(
      const ContactDraft(
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+1',
        avatar: null,
      ),
    );

    await repository.deleteContact(localId);

    expect(await local.getContact(localId), isNull);
    expect(await local.getOutboxEntries(), isEmpty);
  });

  test('failed refresh leaves existing local contacts unchanged', () async {
    final now = DateTime.utc(2026);
    final existing = Contact(
      localId: 'local-existing',
      serverId: 7,
      firstName: 'Local',
      lastName: 'Value',
      email: 'local@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.synced,
      isDeleted: false,
      updatedAt: now,
    );
    await local.writeContactChange(
      existing,
      OutboxEntry(
        id: 'outbox-existing',
        contactLocalId: existing.localId,
        operation: OutboxOperation.update,
        payload: '{}',
        attempts: 0,
        nextAttemptAt: now,
        lastError: null,
      ),
    );
    when(() => remote.getUsers(limit: 20, skip: 0)).thenThrow(
      const ApiException(kind: ApiErrorKind.network, message: 'Offline'),
    );

    await expectLater(
      repository.refreshPage(limit: 20, skip: 0),
      throwsA(isA<ApiException>()),
    );

    final preserved = await local.getContact(existing.localId);
    expect(preserved!.localId, existing.localId);
    expect(preserved.fullName, existing.fullName);
    expect(preserved.email, existing.email);
  });

  test('failed search propagates without altering local contacts', () async {
    final now = DateTime.utc(2026);
    final existing = Contact(
      localId: 'local-existing',
      serverId: 7,
      firstName: 'Local',
      lastName: 'Value',
      email: 'local@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.synced,
      isDeleted: false,
      updatedAt: now,
    );
    await local.writeContactChange(
      existing,
      OutboxEntry(
        id: 'outbox-existing',
        contactLocalId: existing.localId,
        operation: OutboxOperation.update,
        payload: '{}',
        attempts: 0,
        nextAttemptAt: now,
        lastError: null,
      ),
    );
    when(() => remote.searchUsers('Ada')).thenThrow(
      const ApiException(
        kind: ApiErrorKind.server,
        message: 'Server error',
        statusCode: 500,
      ),
    );

    await expectLater(
      repository.searchContacts('Ada'),
      throwsA(isA<ApiException>()),
    );

    final preserved = await local.getContact(existing.localId);
    expect(preserved!.localId, existing.localId);
    expect(preserved.fullName, existing.fullName);
    expect(preserved.email, existing.email);
  });
}
