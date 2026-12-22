import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:contacts_manager/features/contacts/domain/usecases/create_contact_use_case.dart';
import 'package:contacts_manager/features/contacts/presentation/pages/contact_form_page.dart';
import 'package:contacts_manager/features/contacts/presentation/providers/contact_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCreateContactUseCase implements CreateContactUseCase {
  @override
  Future<String> call(ContactDraft draft) async => 'created-local-id';
}

void main() {
  testWidgets('form shows inline validation errors', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          createContactUseCaseProvider.overrideWithValue(
            FakeCreateContactUseCase(),
          ),
        ],
        child: const MaterialApp(home: ContactFormPage()),
      ),
    );

    await tester.tap(find.byKey(const Key('save-button')));
    await tester.pump();

    expect(find.text('Name is required'), findsOneWidget);
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Phone is required'), findsOneWidget);
  });
}
