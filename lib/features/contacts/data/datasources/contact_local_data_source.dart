import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/entities/contact.dart';
import '../database/app_database.dart' as db;

abstract class ContactLocalDataSource {
  Stream<List<Contact>> watchContacts();

  Stream<Contact?> watchContact(String localId);

  Future<Contact?> getContact(String localId);

  Future<Contact?> getContactByServerId(int serverId);

  Future<List<OutboxEntry>> getOutboxEntries();

  Future<CreateCompletion> completeCreate({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
    required int serverId,
  });

  Future<SyncCompletion> completeUpdate({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
    required int serverId,
  });

  Future<SyncCompletion> completeDelete({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
  });

  Future<void> markOutboxFailed({
    required String entryId,
    required int attempts,
    required DateTime nextAttemptAt,
    required String lastError,
  });

  Future<void> resetFailedOutboxEntries();

  Future<void> mergeServerContacts(List<Contact> contacts);

  Future<void> writeContactChange(Contact contact, OutboxEntry outboxEntry);
}

enum CreateCompletion { completed, changed, removed }

enum SyncCompletion { completed, changed, removed }

class DriftContactLocalDataSource implements ContactLocalDataSource {
  DriftContactLocalDataSource(this._database);

  final db.AppDatabase _database;

  @override
  Stream<List<Contact>> watchContacts() {
    final query = _database.select(_database.contacts)
      ..where((row) => row.isDeleted.equals(false))
      ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)]);
    return query.watch().map(
      (rows) => rows.map(_toDomainContact).toList(growable: false),
    );
  }

  @override
  Stream<Contact?> watchContact(String localId) {
    final query = _database.select(_database.contacts)
      ..where((row) => row.localId.equals(localId));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _toDomainContact(row),
    );
  }

  @override
  Future<Contact?> getContact(String localId) async {
    final query = _database.select(_database.contacts)
      ..where((row) => row.localId.equals(localId));
    final row = await query.getSingleOrNull();
    return row == null ? null : _toDomainContact(row);
  }

  @override
  Future<Contact?> getContactByServerId(int serverId) async {
    final query = _database.select(_database.contacts)
      ..where((row) => row.serverId.equals(serverId));
    final row = await query.getSingleOrNull();
    return row == null ? null : _toDomainContact(row);
  }

  @override
  Future<List<OutboxEntry>> getOutboxEntries() async {
    final query = _database.select(_database.outboxEntries)
      ..orderBy([(row) => OrderingTerm.asc(row.nextAttemptAt)]);
    final rows = await query.get();
    return rows.map(_toDomainOutboxEntry).toList(growable: false);
  }

  @override
  Future<CreateCompletion> completeCreate({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
    required int serverId,
  }) async {
    return _database.transaction(() async {
      final entry = await _getOutboxEntry(entryId);
      if (entry == null) {
        return CreateCompletion.removed;
      }
      if (entry.operation != OutboxOperation.create ||
          entry.payload != requestPayload) {
        await _updateContactServerId(contactLocalId, serverId);
        final payloadContact = Contact.fromJson(
          jsonDecode(entry.payload) as Map<String, dynamic>,
        );
        await _updateOutboxOperation(
          entryId,
          operation: OutboxOperation.update,
          payload: jsonEncode(
            payloadContact.copyWith(serverId: serverId).toJson(),
          ),
        );
        return CreateCompletion.changed;
      }

      await _updateContactSynced(contactLocalId, serverId);
      await _deleteOutboxEntry(entryId);
      return CreateCompletion.completed;
    });
  }

  @override
  Future<SyncCompletion> completeUpdate({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
    required int serverId,
  }) async {
    return _database.transaction(() async {
      final entry = await _getOutboxEntry(entryId);
      if (entry == null) {
        return SyncCompletion.removed;
      }
      if (entry.operation != OutboxOperation.update ||
          entry.payload != requestPayload) {
        return SyncCompletion.changed;
      }

      await _updateContactSynced(contactLocalId, serverId);
      await _deleteOutboxEntry(entryId);
      return SyncCompletion.completed;
    });
  }

  @override
  Future<SyncCompletion> completeDelete({
    required String entryId,
    required String contactLocalId,
    required String requestPayload,
  }) async {
    return _database.transaction(() async {
      final entry = await _getOutboxEntry(entryId);
      if (entry == null) {
        return SyncCompletion.removed;
      }
      if (entry.operation != OutboxOperation.delete ||
          entry.payload != requestPayload) {
        return SyncCompletion.changed;
      }

      await (_database.delete(
        _database.contacts,
      )..where((row) => row.localId.equals(contactLocalId))).go();
      await _deleteOutboxEntry(entryId);
      return SyncCompletion.completed;
    });
  }

  @override
  Future<void> markOutboxFailed({
    required String entryId,
    required int attempts,
    required DateTime nextAttemptAt,
    required String lastError,
  }) async {
    await _database.transaction(() async {
      final entry = await _getOutboxEntry(entryId);
      if (entry == null) {
        return;
      }
      await (_database.update(
        _database.outboxEntries,
      )..where((row) => row.id.equals(entryId))).write(
        db.OutboxEntriesCompanion(
          attempts: Value(attempts),
          nextAttemptAt: Value(nextAttemptAt),
          lastError: Value(lastError),
        ),
      );
      await (_database.update(_database.contacts)
            ..where((row) => row.localId.equals(entry.contactLocalId)))
          .write(const db.ContactsCompanion(syncStatus: Value('failed')));
    });
  }

  @override
  Future<void> resetFailedOutboxEntries() async {
    await _database.transaction(() async {
      final failedContacts = await (_database.select(
        _database.contacts,
      )..where((row) => row.syncStatus.equals('failed'))).get();
      final now = DateTime.now().toUtc();
      for (final contact in failedContacts) {
        final entries = await _getOutboxEntries(contact.localId);
        for (final entry in entries) {
          await (_database.update(
            _database.outboxEntries,
          )..where((row) => row.id.equals(entry.id))).write(
            db.OutboxEntriesCompanion(
              attempts: const Value(0),
              nextAttemptAt: Value(now),
              lastError: const Value(null),
            ),
          );
        }
        await (_database.update(_database.contacts)
              ..where((row) => row.localId.equals(contact.localId)))
            .write(const db.ContactsCompanion(syncStatus: Value('pending')));
      }
    });
  }

  @override
  Future<void> mergeServerContacts(List<Contact> contacts) async {
    await _database.transaction(() async {
      for (final contact in contacts) {
        final serverId = contact.serverId;
        if (serverId == null) {
          continue;
        }
        final query = _database.select(_database.contacts)
          ..where((row) => row.serverId.equals(serverId));
        final existing = await query.getSingleOrNull();
        if (existing == null) {
          await _database
              .into(_database.contacts)
              .insert(_toContactCompanion(contact));
          continue;
        }

        final existingSyncStatus = _parseSyncStatus(existing.syncStatus);
        if (existingSyncStatus != ContactSyncStatus.synced ||
            existing.isDeleted) {
          continue;
        }

        await (_database.update(
          _database.contacts,
        )..where((row) => row.localId.equals(existing.localId))).write(
          db.ContactsCompanion(
            firstName: Value(contact.firstName),
            lastName: Value(contact.lastName),
            email: Value(contact.email),
            phone: Value(contact.phone),
            avatar: Value(contact.avatar),
            syncStatus: const Value('synced'),
            isDeleted: const Value(false),
            updatedAt: Value(contact.updatedAt),
          ),
        );
      }
    });
  }

  @override
  Future<void> writeContactChange(
    Contact contact,
    OutboxEntry outboxEntry,
  ) async {
    await _database.transaction(() async {
      final entries = await _getOutboxEntries(contact.localId);
      final existing = entries.isEmpty ? null : entries.first;

      if (outboxEntry.operation == OutboxOperation.delete &&
          existing?.operation == OutboxOperation.create) {
        await _deleteContactAndOutbox(contact.localId);
        return;
      }

      if (existing != null &&
          existing.operation == OutboxOperation.create &&
          outboxEntry.operation == OutboxOperation.update) {
        await _database
            .into(_database.contacts)
            .insertOnConflictUpdate(_toContactCompanion(contact));
        await _database
            .into(_database.outboxEntries)
            .insertOnConflictUpdate(
              _toOutboxCompanion(
                outboxEntry.copyWith(
                  id: existing.id,
                  operation: OutboxOperation.create,
                  attempts: existing.attempts,
                  nextAttemptAt: existing.nextAttemptAt,
                ),
              ),
            );
        return;
      }

      if (existing != null &&
          outboxEntry.operation == OutboxOperation.delete &&
          existing.operation == OutboxOperation.update) {
        await _database
            .into(_database.contacts)
            .insertOnConflictUpdate(_toContactCompanion(contact));
        await _database
            .into(_database.outboxEntries)
            .insertOnConflictUpdate(
              _toOutboxCompanion(
                outboxEntry.copyWith(
                  id: existing.id,
                  attempts: existing.attempts,
                  nextAttemptAt: existing.nextAttemptAt,
                ),
              ),
            );
        return;
      }

      await _database
          .into(_database.contacts)
          .insertOnConflictUpdate(_toContactCompanion(contact));
      await _database
          .into(_database.outboxEntries)
          .insertOnConflictUpdate(_toOutboxCompanion(outboxEntry));
    });
  }

  Future<OutboxEntry?> _getOutboxEntry(String id) async {
    final query = _database.select(_database.outboxEntries)
      ..where((row) => row.id.equals(id));
    final row = await query.getSingleOrNull();
    return row == null ? null : _toDomainOutboxEntry(row);
  }

  Future<List<OutboxEntry>> _getOutboxEntries(String contactLocalId) async {
    final query = _database.select(_database.outboxEntries)
      ..where((row) => row.contactLocalId.equals(contactLocalId))
      ..orderBy([(row) => OrderingTerm.asc(row.nextAttemptAt)]);
    final rows = await query.get();
    return rows.map(_toDomainOutboxEntry).toList(growable: false);
  }

  Future<void> _deleteContactAndOutbox(String contactLocalId) async {
    await (_database.delete(
      _database.contacts,
    )..where((row) => row.localId.equals(contactLocalId))).go();
    await (_database.delete(
      _database.outboxEntries,
    )..where((row) => row.contactLocalId.equals(contactLocalId))).go();
  }

  Future<void> _deleteOutboxEntry(String entryId) async {
    await (_database.delete(
      _database.outboxEntries,
    )..where((row) => row.id.equals(entryId))).go();
  }

  Future<void> _updateContactServerId(
    String contactLocalId,
    int serverId,
  ) async {
    await (_database.update(
      _database.contacts,
    )..where((row) => row.localId.equals(contactLocalId))).write(
      db.ContactsCompanion(
        serverId: Value(serverId),
        syncStatus: const Value('pending'),
      ),
    );
  }

  Future<void> _updateContactSynced(String contactLocalId, int serverId) async {
    await (_database.update(
      _database.contacts,
    )..where((row) => row.localId.equals(contactLocalId))).write(
      db.ContactsCompanion(
        serverId: Value(serverId),
        syncStatus: const Value('synced'),
      ),
    );
  }

  Future<void> _updateOutboxOperation(
    String entryId, {
    required OutboxOperation operation,
    required String payload,
  }) async {
    await (_database.update(
      _database.outboxEntries,
    )..where((row) => row.id.equals(entryId))).write(
      db.OutboxEntriesCompanion(
        operation: Value(operation.name),
        payload: Value(payload),
      ),
    );
  }

  Contact _toDomainContact(db.Contact row) {
    return Contact(
      localId: row.localId,
      serverId: row.serverId,
      firstName: row.firstName,
      lastName: row.lastName,
      email: row.email,
      phone: row.phone,
      avatar: row.avatar,
      syncStatus: _parseSyncStatus(row.syncStatus),
      isDeleted: row.isDeleted,
      updatedAt: row.updatedAt,
    );
  }

  OutboxEntry _toDomainOutboxEntry(db.OutboxEntry row) {
    return OutboxEntry(
      id: row.id,
      contactLocalId: row.contactLocalId,
      operation: OutboxOperation.values.byName(row.operation),
      payload: row.payload,
      attempts: row.attempts,
      nextAttemptAt: row.nextAttemptAt,
      lastError: row.lastError,
    );
  }

  db.ContactsCompanion _toContactCompanion(Contact contact) {
    return db.ContactsCompanion.insert(
      localId: contact.localId,
      serverId: Value(contact.serverId),
      firstName: contact.firstName,
      lastName: contact.lastName,
      email: contact.email,
      phone: contact.phone,
      avatar: Value(contact.avatar),
      syncStatus: contact.syncStatus.name,
      isDeleted: Value(contact.isDeleted),
      updatedAt: contact.updatedAt,
    );
  }

  db.OutboxEntriesCompanion _toOutboxCompanion(OutboxEntry entry) {
    return db.OutboxEntriesCompanion.insert(
      id: entry.id,
      contactLocalId: entry.contactLocalId,
      operation: entry.operation.name,
      payload: entry.payload,
      attempts: Value(entry.attempts),
      nextAttemptAt: entry.nextAttemptAt,
      lastError: Value(entry.lastError),
    );
  }

  ContactSyncStatus _parseSyncStatus(String value) {
    return ContactSyncStatus.values.byName(value);
  }
}
