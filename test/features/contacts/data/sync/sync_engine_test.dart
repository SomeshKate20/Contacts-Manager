import 'dart:async';
import 'dart:convert';

import 'package:contacts_manager/core/connectivity/connectivity_service.dart';
import 'package:contacts_manager/core/network/dio_client.dart';
import 'package:contacts_manager/features/contacts/data/database/app_database.dart'
    hide Contact, OutboxEntry;
import 'package:contacts_manager/features/contacts/data/datasources/contact_local_data_source.dart';
import 'package:contacts_manager/features/contacts/data/datasources/contact_remote_data_source.dart';
import 'package:contacts_manager/features/contacts/data/models/contact_dto.dart';
import 'package:contacts_manager/features/contacts/data/repositories/contact_repository_impl.dart';
import 'package:contacts_manager/features/contacts/data/sync/sync_engine.dart';
import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:uuid/uuid.dart';

class MockContactRemoteDataSource extends Mock
    implements ContactRemoteDataSource {}

class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService(this.online);

  bool online;

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onConnectivityChanged => const Stream.empty();
}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  late AppDatabase database;
  late DriftContactLocalDataSource local;
  late MockContactRemoteDataSource remote;
  late ContactRepositoryImpl repository;
  late FakeConnectivityService connectivity;
  late SyncEngine engine;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    local = DriftContactLocalDataSource(database);
    remote = MockContactRemoteDataSource();
    repository = ContactRepositoryImpl(
      remote: remote,
      local: local,
      uuid: const Uuid(),
    );
    connectivity = FakeConnectivityService(true);
    engine = SyncEngine(
      local: local,
      remote: remote,
      connectivity: connectivity,
    );
  });

  tearDown(() async {
    await engine.dispose();
    await database.close();
  });

  test('edit made while create is sent becomes a follow-up update', () async {
    final createCompleter = Completer<ContactDto>();
    when(() => remote.createUser(any()))
        .thenAnswer((_) => createCompleter.future);
    when(() => remote.updateUser(any(), any()))
        .thenAnswer((_) async => const ContactDto(id: 101));
    final localId = await repository.createContact(
      const ContactDraft(
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+1',
        avatar: null,
      ),
    );

    final syncFuture = engine.sync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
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
    createCompleter.complete(const ContactDto(id: 101));
    await syncFuture;

    verify(
      () => remote.updateUser(
        101,
        any(
          that: isA<Map<String, dynamic>>().having(
            (payload) => payload['firstName'],
            'firstName',
            'Grace',
          ),
        ),
      ),
    ).called(1);
    final contact = await local.getContact(localId);
    expect(contact!.serverId, 101);
    expect(contact.syncStatus, ContactSyncStatus.synced);
    expect(await local.getOutboxEntries(), isEmpty);
  });

  test('delete made while create is sent removes local and remote', () async {
    final createCompleter = Completer<ContactDto>();
    when(() => remote.createUser(any()))
        .thenAnswer((_) => createCompleter.future);
    when(() => remote.deleteUser(any())).thenAnswer((_) async {});
    final localId = await repository.createContact(
      const ContactDraft(
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+1',
        avatar: null,
      ),
    );

    final syncFuture = engine.sync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await repository.deleteContact(localId);
    createCompleter.complete(const ContactDto(id: 101));
    await syncFuture;

    verify(() => remote.deleteUser(101)).called(1);
    expect(await local.getContact(localId), isNull);
    expect(await local.getOutboxEntries(), isEmpty);
  });

  test('offline sync pauses without consuming retries', () async {
    connectivity.online = false;
    await repository.createContact(
      const ContactDraft(
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+1',
        avatar: null,
      ),
    );

    await engine.sync();

    verifyNever(() => remote.createUser(any()));
    final entry = (await local.getOutboxEntries()).single;
    expect(entry.attempts, 0);
  });

  test('connection failure pauses without consuming retries', () async {
    final now = DateTime.utc(2026);
    engine = SyncEngine(
      local: local,
      remote: remote,
      connectivity: connectivity,
      now: () => now,
    );
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    await local.writeContactChange(
      contact,
      OutboxEntry(
        id: 'entry-id',
        contactLocalId: contact.localId,
        operation: OutboxOperation.update,
        payload: jsonEncode(contact.toJson()),
        attempts: 0,
        nextAttemptAt: now,
        lastError: null,
      ),
    );
    when(() => remote.updateUser(any(), any())).thenThrow(
      const ApiException(
        kind: ApiErrorKind.network,
        message: 'Connection lost',
      ),
    );

    final statusExpectation = expectLater(
      engine.statusStream,
      emitsInOrder([SyncStatus.running, SyncStatus.paused]),
    );
    await engine.sync();
    await statusExpectation;

    final entry = (await local.getOutboxEntries()).single;
    expect(entry.attempts, 0);
    expect(
      (await local.getContact(contact.localId))!.syncStatus,
      ContactSyncStatus.pending,
    );
  });

  test('delete 404 is treated as already removed', () async {
    final now = DateTime.utc(2026);
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: true,
      updatedAt: now,
    );
    await local.writeContactChange(
      contact,
      OutboxEntry(
        id: 'entry-id',
        contactLocalId: contact.localId,
        operation: OutboxOperation.delete,
        payload: jsonEncode(contact.toJson()),
        attempts: 0,
        nextAttemptAt: now,
        lastError: null,
      ),
    );
    when(() => remote.deleteUser(7)).thenThrow(
      const ApiException(
        kind: ApiErrorKind.notFound,
        message: 'Already removed',
        statusCode: 404,
      ),
    );

    await engine.sync();

    verify(() => remote.deleteUser(7)).called(1);
    expect(await local.getContact(contact.localId), isNull);
    expect(await local.getOutboxEntries(), isEmpty);
  });

  test('first failure applies a two second backoff', () async {
    final now = DateTime.utc(2026);
    engine = SyncEngine(
      local: local,
      remote: remote,
      connectivity: connectivity,
      now: () => now,
    );
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    final entry = OutboxEntry(
      id: 'entry-id',
      contactLocalId: contact.localId,
      operation: OutboxOperation.update,
      payload: jsonEncode(contact.toJson()),
      attempts: 0,
      nextAttemptAt: now,
      lastError: null,
    );
    await local.writeContactChange(contact, entry);
    when(() => remote.updateUser(any(), any())).thenThrow(
      const ApiException(
        kind: ApiErrorKind.server,
        message: 'Server error',
        statusCode: 500,
      ),
    );

    await engine.sync();

    final updated = (await local.getOutboxEntries()).single;
    expect(updated.attempts, 1);
    expect(updated.nextAttemptAt.toUtc(), now.add(const Duration(seconds: 2)));
  });

  test('fifth failure marks the contact failed without retrying', () async {
    final now = DateTime.utc(2026);
    engine = SyncEngine(
      local: local,
      remote: remote,
      connectivity: connectivity,
      now: () => now,
    );
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    final entry = OutboxEntry(
      id: 'entry-id',
      contactLocalId: contact.localId,
      operation: OutboxOperation.update,
      payload: jsonEncode(contact.toJson()),
      attempts: 4,
      nextAttemptAt: now,
      lastError: null,
    );
    await local.writeContactChange(contact, entry);
    when(() => remote.updateUser(any(), any())).thenThrow(
      const ApiException(
        kind: ApiErrorKind.server,
        message: 'Server error',
        statusCode: 500,
      ),
    );

    await engine.sync();
    await engine.sync();

    verify(() => remote.updateUser(any(), any())).called(1);
    final updated = (await local.getOutboxEntries()).single;
    expect(updated.attempts, 5);
    expect(
      (await local.getContact(contact.localId))!.syncStatus,
      ContactSyncStatus.failed,
    );
  });

  test('manual retry resets failed entry and retries', () async {
    final now = DateTime.now().toUtc();
    engine = SyncEngine(
      local: local,
      remote: remote,
      connectivity: connectivity,
      now: () => DateTime.now().toUtc(),
    );
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: now,
    );
    await local.writeContactChange(
      contact,
      OutboxEntry(
        id: 'entry-id',
        contactLocalId: contact.localId,
        operation: OutboxOperation.update,
        payload: jsonEncode(contact.toJson()),
        attempts: 5,
        nextAttemptAt: now,
        lastError: 'Server error',
      ),
    );
    await (database.update(database.contacts)
          ..where((row) => row.localId.equals(contact.localId)))
        .write(const ContactsCompanion(syncStatus: Value('failed')));
    when(() => remote.updateUser(any(), any()))
        .thenAnswer((_) async => const ContactDto(id: 7));

    await engine.retryFailed();

    verify(() => remote.updateUser(any(), any())).called(1);
    expect(await local.getOutboxEntries(), isEmpty);
    expect(
      (await local.getContact(contact.localId))!.syncStatus,
      ContactSyncStatus.synced,
    );
  });
}
