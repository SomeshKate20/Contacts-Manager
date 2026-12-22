import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@TableIndex(name: 'contacts_server_id', unique: true, columns: {#serverId})
class Contacts extends Table {
  TextColumn get localId => text()();

  IntColumn get serverId => integer().nullable()();

  TextColumn get firstName => text()();

  TextColumn get lastName => text()();

  TextColumn get email => text()();

  TextColumn get phone => text()();

  TextColumn get avatar => text().nullable()();

  TextColumn get syncStatus => text()();

  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {localId};
}

class OutboxEntries extends Table {
  TextColumn get id => text()();

  TextColumn get contactLocalId => text()();

  TextColumn get operation => text()();

  TextColumn get payload => text()();

  IntColumn get attempts => integer().withDefault(const Constant(0))();

  DateTimeColumn get nextAttemptAt => dateTime()();

  TextColumn get lastError => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [Contacts, OutboxEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open() =>
      AppDatabase(driftDatabase(name: 'contacts_manager'));

  @override
  int get schemaVersion => 1;
}
