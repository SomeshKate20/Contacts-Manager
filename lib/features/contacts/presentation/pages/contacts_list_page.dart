import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sync/sync_engine.dart';
import '../controllers/contacts_list_controller.dart';
import '../providers/contact_providers.dart';
import '../widgets/contact_tile.dart';

class ContactsListPage extends ConsumerWidget {
  const ContactsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(contactsListProvider);
    final notifier = ref.read(contactsListProvider.notifier);
    final syncStatus = ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            tooltip: 'Create contact',
            onPressed: () => context.push('/contacts/new'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: notifier.setQuery,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search name or email',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
            ),
          ),
          if (state.isOffline) const _OfflineBanner(),
          if (state.errorMessage != null &&
              state.status == ContactsListStatus.loaded)
            _ErrorBanner(message: state.errorMessage!, onRetry: notifier.retry),
          syncStatus.when(
            data: (status) => status == SyncStatus.failed
                ? _SyncFailureBanner(
                    onRetry: () => ref.read(syncEngineProvider).retryFailed(),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          Expanded(child: _buildBody(context, ref, state, notifier)),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    ContactsListState state,
    ContactsListNotifier notifier,
  ) {
    switch (state.status) {
      case ContactsListStatus.initial:
      case ContactsListStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case ContactsListStatus.offline:
        return _StateMessage(
          icon: Icons.cloud_off,
          title: 'You are offline',
          message: 'Connect to the internet to load contacts.',
          actionLabel: 'Retry',
          onAction: notifier.retry,
        );
      case ContactsListStatus.error:
        return _StateMessage(
          icon: Icons.error_outline,
          title: 'Could not load contacts',
          message: state.errorMessage ?? 'An unexpected error occurred.',
          actionLabel: 'Retry',
          onAction: notifier.retry,
        );
      case ContactsListStatus.empty:
        return _StateMessage(
          icon: Icons.person_search,
          title: state.query.isEmpty ? 'No contacts' : 'No matches',
          message: state.query.isEmpty
              ? 'Pull to refresh to load contacts.'
              : 'Try a different name or email.',
          actionLabel: 'Refresh',
          onAction: notifier.refresh,
        );
      case ContactsListStatus.loaded:
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 300) {
              notifier.loadMore();
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: notifier.refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: state.contacts.length + (state.isLoadingMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == state.contacts.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final contact = state.contacts[index];
                return ContactTile(
                  contact: contact,
                  onTap: () => context.push('/contacts/${contact.localId}'),
                );
              },
            ),
          ),
        );
    }
  }
}

class _SyncFailureBanner extends StatelessWidget {
  const _SyncFailureBanner({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      content: const Text('Some changes could not sync'),
      actions: [
        TextButton(onPressed: onRetry, child: const Text('Retry sync')),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      content: Text(message),
      actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return const MaterialBanner(
      padding: EdgeInsets.symmetric(horizontal: 16),
      content: Text('Offline - showing local contacts'),
      actions: [SizedBox.shrink()],
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onAction,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          Icon(icon, size: 48),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
