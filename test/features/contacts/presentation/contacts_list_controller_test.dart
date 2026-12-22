import 'dart:async';

import 'package:contacts_manager/core/connectivity/connectivity_service.dart';
import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:contacts_manager/features/contacts/domain/repositories/contact_repository.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/refresh_contacts_use_case.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/search_contacts_use_case.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/watch_contacts_use_case.dart';
import 'package:contacts_manager/features/contacts/presentation/controllers/contacts_list_controller.dart';
import 'package:contacts_manager/features/contacts/presentation/providers/contact_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockContactRepository extends Mock implements ContactRepository {}

class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService(this.online);

  final bool online;
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onConnectivityChanged => _changes.stream;

  Future<void> close() => _changes.close();
}

void main() {
  late StreamController<List<Contact>> contacts;
  late MockContactRepository repository;
  late FakeConnectivityService connectivity;
  late ProviderContainer container;

  setUp(() {
    contacts = StreamController<List<Contact>>.broadcast();
    repository = MockContactRepository();
    connectivity = FakeConnectivityService(true);
    when(() => repository.watchContacts()).thenAnswer((_) => contacts.stream);
    when(
      () => repository.refreshPage(
        limit: any(named: 'limit'),
        skip: any(named: 'skip'),
      ),
    ).thenAnswer((_) async => false);
    when(() => repository.searchContacts(any())).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        connectivityProvider.overrideWithValue(connectivity),
        watchContactsUseCaseProvider.overrideWithValue(
          WatchContactsUseCase(repository),
        ),
        refreshContactsUseCaseProvider.overrideWithValue(
          RefreshContactsUseCase(repository),
        ),
        searchContactsUseCaseProvider.overrideWithValue(
          SearchContactsUseCase(repository),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await connectivity.close();
    await contacts.close();
  });

  test('debounces online search and ignores stale requests', () async {
    container.read(contactsListProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    contacts.add([_contact('Ada', 'ada@example.com')]);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final notifier = container.read(contactsListProvider.notifier);
    notifier.setQuery('Ada');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    notifier.setQuery('Grace');
    await Future<void>.delayed(const Duration(milliseconds: 400));

    verifyNever(() => repository.searchContacts('Ada'));
    verify(() => repository.searchContacts('Grace')).called(1);
  });

  test(
    'offline search filters local drift stream without API request',
    () async {
      await connectivity.close();
      connectivity = FakeConnectivityService(false);
      container.dispose();
      container = ProviderContainer(
        overrides: [
          connectivityProvider.overrideWithValue(connectivity),
          watchContactsUseCaseProvider.overrideWithValue(
            WatchContactsUseCase(repository),
          ),
          refreshContactsUseCaseProvider.overrideWithValue(
            RefreshContactsUseCase(repository),
          ),
          searchContactsUseCaseProvider.overrideWithValue(
            SearchContactsUseCase(repository),
          ),
        ],
      );

      container.read(contactsListProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      contacts.add([
        _contact('Ada', 'ada@example.com'),
        _contact('Grace', 'grace@example.com'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      container.read(contactsListProvider.notifier).setQuery('Ada');
      await Future<void>.delayed(const Duration(milliseconds: 400));

      final state = container.read(contactsListProvider);
      expect(state.contacts, hasLength(1));
      expect(state.contacts.single.fullName, 'Ada');
      verifyNever(() => repository.searchContacts(any()));
    },
  );
}

Contact _contact(String name, String email) {
  return Contact(
    localId: name,
    serverId: null,
    firstName: name,
    lastName: '',
    email: email,
    phone: '+1',
    avatar: null,
    syncStatus: ContactSyncStatus.synced,
    isDeleted: false,
    updatedAt: DateTime.utc(2026),
  );
}
