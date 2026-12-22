import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/contact.dart';
import '../providers/contact_providers.dart';

class ContactDetailPage extends ConsumerWidget {
  const ContactDetailPage({required this.localId, super.key});

  final String localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(contactDetailProvider(localId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact'),
        actions: [
          contact.when(
            data: (value) => value == null
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Edit',
                    onPressed: () => context.push('/contacts/$localId/edit'),
                    icon: const Icon(Icons.edit),
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: contact.when(
        data: (value) => value == null
            ? const _MissingContact()
            : _ContactDetails(contact: value, localId: localId),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _DetailError(message: error.toString()),
      ),
    );
  }
}

class _ContactDetails extends ConsumerWidget {
  const _ContactDetails({required this.contact, required this.localId});

  final Contact contact;
  final String localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = contact.fullName.isEmpty ? 'No name' : contact.fullName;
    final initial = name.characters.first.toUpperCase();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        CircleAvatar(
          radius: 52,
          backgroundImage: contact.avatar == null
              ? null
              : NetworkImage(contact.avatar!),
          child: contact.avatar == null ? Text(initial) : null,
        ),
        const SizedBox(height: 20),
        Text(
          name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 24),
        _DetailRow(icon: Icons.email, label: 'Email', value: contact.email),
        const SizedBox(height: 12),
        _DetailRow(icon: Icons.phone, label: 'Phone', value: contact.phone),
        const SizedBox(height: 32),
        OutlinedButton.icon(
          onPressed: () => _confirmDelete(context, ref),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete contact'),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete contact?'),
        content: const Text(
          'This contact will be hidden immediately and removed when sync runs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(deleteContactUseCaseProvider)(localId);
      if (context.mounted) {
        context.go('/');
      }
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete failed: $error')));
      }
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(value.isEmpty ? 'Not provided' : value),
            ],
          ),
        ),
      ],
    );
  }
}

class _MissingContact extends StatelessWidget {
  const _MissingContact();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Contact not found'));
  }
}

class _DetailError extends StatelessWidget {
  const _DetailError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(child: Text(message));
  }
}
