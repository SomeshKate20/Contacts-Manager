import 'package:contacts_manager/features/contacts/domain/entities/contact.dart';
import 'package:contacts_manager/features/contacts/presentation/widgets/contact_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tile renders missing values and unusual names safely', (
    tester,
  ) async {
    final contact = Contact(
      localId: 'local-id',
      serverId: null,
      firstName: '李',
      lastName: 'O’Connor-Smith',
      email: '',
      phone: '',
      avatar: null,
      syncStatus: ContactSyncStatus.pending,
      isDeleted: false,
      updatedAt: DateTime.utc(2026),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ContactTile(contact: contact)),
      ),
    );

    expect(find.text('李 O’Connor-Smith'), findsOneWidget);
    expect(find.textContaining('No email'), findsOneWidget);
    expect(find.textContaining('No phone'), findsOneWidget);
    expect(find.text('李'), findsOneWidget);
  });
}
