import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/connectivity/connectivity_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/database/app_database.dart' hide Contact, OutboxEntry;
import '../../data/datasources/contact_local_data_source.dart';
import '../../data/datasources/contact_remote_data_source.dart';
import '../../data/repositories/contact_repository_impl.dart';
import '../../data/sync/sync_engine.dart';
import '../../domain/repositories/contact_repository.dart';
import '../../domain/entities/contact.dart';
import '../../domain/usecases/create_contact_use_case.dart';
import '../../domain/usecases/delete_contact_use_case.dart';
import '../../domain/usecases/refresh_contacts_use_case.dart';
import '../../domain/usecases/search_contacts_use_case.dart';
import '../../domain/usecases/update_contact_use_case.dart';
import '../../domain/usecases/watch_contact_use_case.dart';
import '../../domain/usecases/watch_contacts_use_case.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.open();
  ref.onDispose(database.close);
  return database;
});

final dioClientProvider = Provider<DioClient>((ref) => DioClient());

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final connectivityProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityPlusService(),
);

final contactRemoteDataSourceProvider = Provider<ContactRemoteDataSource>(
  (ref) => DioContactRemoteDataSource(ref.watch(dioClientProvider)),
);

final contactLocalDataSourceProvider = Provider<ContactLocalDataSource>(
  (ref) => DriftContactLocalDataSource(ref.watch(appDatabaseProvider)),
);

final contactRepositoryProvider = Provider<ContactRepository>(
  (ref) => ContactRepositoryImpl(
    remote: ref.watch(contactRemoteDataSourceProvider),
    local: ref.watch(contactLocalDataSourceProvider),
    uuid: ref.watch(uuidProvider),
  ),
);

final watchContactsUseCaseProvider = Provider<WatchContactsUseCase>(
  (ref) => WatchContactsUseCase(ref.watch(contactRepositoryProvider)),
);

final watchContactUseCaseProvider = Provider<WatchContactUseCase>(
  (ref) => WatchContactUseCase(ref.watch(contactRepositoryProvider)),
);

final contactDetailProvider = StreamProvider.family<Contact?, String>(
  (ref, localId) => ref.watch(watchContactUseCaseProvider)(localId),
);

final refreshContactsUseCaseProvider = Provider<RefreshContactsUseCase>(
  (ref) => RefreshContactsUseCase(ref.watch(contactRepositoryProvider)),
);

final searchContactsUseCaseProvider = Provider<SearchContactsUseCase>(
  (ref) => SearchContactsUseCase(ref.watch(contactRepositoryProvider)),
);

final createContactUseCaseProvider = Provider<CreateContactUseCase>(
  (ref) => CreateContactUseCase(ref.watch(contactRepositoryProvider)),
);

final updateContactUseCaseProvider = Provider<UpdateContactUseCase>(
  (ref) => UpdateContactUseCase(ref.watch(contactRepositoryProvider)),
);

final deleteContactUseCaseProvider = Provider<DeleteContactUseCase>(
  (ref) => DeleteContactUseCase(ref.watch(contactRepositoryProvider)),
);

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    local: ref.watch(contactLocalDataSourceProvider),
    remote: ref.watch(contactRemoteDataSourceProvider),
    connectivity: ref.watch(connectivityProvider),
  );
  engine.start();
  ref.onDispose(engine.dispose);
  return engine;
});

final syncStatusProvider = StreamProvider<SyncStatus>(
  (ref) => ref.watch(syncEngineProvider).statusStream,
);
