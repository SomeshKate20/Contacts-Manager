import 'package:drift/drift.dart';

import '../../domain/entities/contact.dart';
import '../database/app_database.dart' as db;

abstract class ContactLocalDataSource {
  Stream<List<Contact>> watchContacts();

  Stream<Contact?> watchContact(String localId);

  Future<Contact?> getContact(String localId);

  Future<Contact?> getContactByServerId(int serverId);

  Future<List<OutboxEntry>> getOutboxEntries();

  Future<void> mergeServerContacts(List<Contact> contacts);

  Future<void> writeContactChange(Contact contact, OutboxEntry outboxEntry);
}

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
      await _database
          .into(_database.contacts)
          .insertOnConflictUpdate(_toContactCompanion(contact));
      await _database
          .into(_database.outboxEntries)
          .insertOnConflictUpdate(_toOutboxCompanion(outboxEntry));
    });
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
