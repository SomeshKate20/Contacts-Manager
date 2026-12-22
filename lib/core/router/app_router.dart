import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/contacts/presentation/pages/contact_detail_page.dart';
import '../../features/contacts/presentation/pages/contact_form_page.dart';
import '../../features/contacts/presentation/pages/contacts_list_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const ContactsListPage()),
      GoRoute(
        path: '/contacts/new',
        builder: (context, state) => const ContactFormPage(),
      ),
      GoRoute(
        path: '/contacts/:localId',
        builder: (context, state) =>
            ContactDetailPage(localId: state.pathParameters['localId']!),
      ),
      GoRoute(
        path: '/contacts/:localId/edit',
        builder: (context, state) =>
            ContactFormPage(localId: state.pathParameters['localId']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
