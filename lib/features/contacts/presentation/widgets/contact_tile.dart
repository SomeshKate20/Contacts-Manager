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
    final initial = name.characters.first.toUpperCase();

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: ContactAvatar(
        avatar: contact.avatar,
        initial: initial,
        radius: 24,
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

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    required this.avatar,
    required this.initial,
    required this.radius,
    super.key,
  });

  final String? avatar;
  final String initial;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      child: avatar == null
          ? Text(initial)
          : Image.network(
              avatar!,
              fit: BoxFit.cover,
              width: radius * 2,
              height: radius * 2,
              errorBuilder: (_, _, _) => Text(initial),
            ),
    );
  }
}
