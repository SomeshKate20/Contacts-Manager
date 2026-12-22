import 'package:flutter/material.dart';

import '../../domain/entities/contact.dart';

class ContactTile extends StatelessWidget {
  const ContactTile({required this.contact, this.onTap, super.key});

  final Contact contact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = contact.fullName.isEmpty ? 'No name' : contact.fullName;
    final email = contact.email.isEmpty ? 'No email' : contact.email;
    final phone = contact.phone.isEmpty ? 'No phone' : contact.phone;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        radius: 24,
        backgroundImage: contact.avatar == null
            ? null
            : NetworkImage(contact.avatar!),
        child: contact.avatar == null ? Text(initial) : null,
      ),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '$email\n$phone',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
    );
  }
}
