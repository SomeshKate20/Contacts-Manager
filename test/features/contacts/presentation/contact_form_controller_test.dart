import 'dart:async';

import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/create_contact_use_case.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/update_contact_use_case.dart';
import 'package:contacts_manager/features/contacts/presentation/controllers/contact_form_controller.dart';
import 'package:contacts_manager/features/contacts/presentation/providers/contact_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCreateContactUseCase extends Mock implements CreateContactUseCase {}

class MockUpdateContactUseCase extends Mock implements UpdateContactUseCase {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const ContactDraft(
        firstName: '',
        lastName: '',
        email: '',
        phone: '',
        avatar: null,
      ),
    );
  });

  late ProviderContainer container;
  late MockCreateContactUseCase createUseCase;
  late MockUpdateContactUseCase updateUseCase;

  setUp(() {
    createUseCase = MockCreateContactUseCase();
    updateUseCase = MockUpdateContactUseCase();
    container = ProviderContainer(
      overrides: [
        createContactUseCaseProvider.overrideWithValue(createUseCase),
        updateContactUseCaseProvider.overrideWithValue(updateUseCase),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('save validates required name, email and phone inline', () async {
    final notifier = container.read(contactFormProvider(null).notifier);
    notifier.updateFirstName('');
    notifier.updateEmail('not-an-email');
    notifier.updatePhone('');

    final saved = await notifier.save();

    expect(saved, isFalse);
    expect(container.read(contactFormProvider(null)).firstNameError, isNotNull);
    expect(container.read(contactFormProvider(null)).emailError, isNotNull);
    expect(container.read(contactFormProvider(null)).phoneError, isNotNull);
    verifyNever(() => createUseCase(any()));
  });

  test('save blocks a second tap while create is pending', () async {
    final completer = Completer<String>();
    when(() => createUseCase(any())).thenAnswer((_) => completer.future);
    final notifier = container.read(contactFormProvider(null).notifier);
    notifier.updateFirstName('Ada');
    notifier.updateEmail('ada@example.com');
    notifier.updatePhone('+1');

    final firstSave = notifier.save();
    final secondSave = notifier.save();

    expect(await secondSave, isFalse);
    verify(() => createUseCase(any())).called(1);
    completer.complete('created-local-id');
    expect(await firstSave, isTrue);
  });

  test('edit saves through update use case', () async {
    when(() => updateUseCase(any(), any())).thenAnswer((_) async {});
    final contact = Contact(
      localId: 'local-id',
      serverId: 7,
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: 'ada@example.com',
      phone: '+1',
      avatar: null,
      syncStatus: ContactSyncStatus.synced,
      isDeleted: false,
      updatedAt: DateTime.utc(2026),
    );
    final notifier = container.read(contactFormProvider(contact).notifier);
    notifier.updateFirstName('Grace');

    expect(await notifier.save(), isTrue);
    verify(
      () => updateUseCase(
        'local-id',
        any(
          that: isA<ContactDraft>().having(
            (draft) => draft.firstName,
            'firstName',
            'Grace',
          ),
        ),
      ),
    ).called(1);
  });
}
