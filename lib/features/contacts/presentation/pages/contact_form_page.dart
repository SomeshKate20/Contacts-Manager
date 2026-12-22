import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/contact.dart';
import '../controllers/contact_form_controller.dart';
import '../providers/contact_providers.dart';

class ContactFormPage extends ConsumerWidget {
  const ContactFormPage({this.localId, super.key});

  final String? localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (localId == null) {
      return const _ContactForm(initialContact: null);
    }

    final contact = ref.watch(contactDetailProvider(localId!));
    return contact.when(
      data: (value) => value == null
          ? const Scaffold(body: Center(child: Text('Contact not found')))
          : _ContactForm(initialContact: value),
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) =>
          Scaffold(body: Center(child: Text(error.toString()))),
    );
  }
}

class _ContactForm extends ConsumerWidget {
  const _ContactForm({required this.initialContact});

  final Contact? initialContact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = contactFormProvider(initialContact);
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final isEdit = initialContact != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit contact' : 'Create contact')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            TextFormField(
              key: const Key('first-name-field'),
              initialValue: state.firstName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'First name',
                errorText: state.firstNameError,
              ),
              onChanged: notifier.updateFirstName,
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: state.lastName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Last name'),
              onChanged: notifier.updateLastName,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('email-field'),
              initialValue: state.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Email',
                errorText: state.emailError,
              ),
              onChanged: notifier.updateEmail,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('phone-field'),
              initialValue: state.phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Phone',
                errorText: state.phoneError,
              ),
              onChanged: notifier.updatePhone,
            ),
            const SizedBox(height: 24),
            if (state.errorMessage != null)
              Text(
                state.errorMessage!,
                style: TextTheme.of(context).bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('save-button'),
              onPressed: state.isSaving
                  ? null
                  : () async {
                      final saved = await notifier.save();
                      if (saved && context.mounted) {
                        context.go('/');
                      }
                    },
              child: state.isSaving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
