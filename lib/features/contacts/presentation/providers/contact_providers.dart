import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/connectivity/connectivity_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/database/app_database.dart';
import '../../data/datasources/contact_local_data_source.dart';
import '../../data/datasources/contact_remote_data_source.dart';
import '../../data/repositories/contact_repository_impl.dart';
import '../../domain/repositories/contact_repository.dart';
import '../../domain/usecases/refresh_contacts_use_case.dart';
import '../../domain/usecases/search_contacts_use_case.dart';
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

final refreshContactsUseCaseProvider = Provider<RefreshContactsUseCase>(
  (ref) => RefreshContactsUseCase(ref.watch(contactRepositoryProvider)),
);

final searchContactsUseCaseProvider = Provider<SearchContactsUseCase>(
  (ref) => SearchContactsUseCase(ref.watch(contactRepositoryProvider)),
);
