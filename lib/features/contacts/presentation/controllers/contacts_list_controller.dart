import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/connectivity/connectivity_service.dart';
import '../../domain/entities/contact.dart';
import '../../domain/usecases/refresh_contacts_use_case.dart';
import '../../domain/usecases/search_contacts_use_case.dart';
import '../../domain/usecases/watch_contacts_use_case.dart';
import '../providers/contact_providers.dart';

enum ContactsListStatus { initial, loading, loaded, empty, offline, error }

class ContactsListState {
  const ContactsListState({
    required this.contacts,
    required this.status,
    required this.query,
    required this.isOffline,
    required this.isSearching,
    required this.isLoadingMore,
    required this.hasMore,
    required this.errorMessage,
  });

  const ContactsListState.initial()
    : contacts = const [],
      status = ContactsListStatus.initial,
      query = '',
      isOffline = false,
      isSearching = false,
      isLoadingMore = false,
      hasMore = false,
      errorMessage = null;

  final List<Contact> contacts;
  final ContactsListStatus status;
  final String query;
  final bool isOffline;
  final bool isSearching;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;

  ContactsListState copyWith({
    List<Contact>? contacts,
    ContactsListStatus? status,
    String? query,
    bool? isOffline,
    bool? isSearching,
    bool? isLoadingMore,
    bool? hasMore,
    Object? errorMessage = _unset,
  }) {
    return ContactsListState(
      contacts: contacts ?? this.contacts,
      status: status ?? this.status,
      query: query ?? this.query,
      isOffline: isOffline ?? this.isOffline,
      isSearching: isSearching ?? this.isSearching,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: errorMessage == _unset
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

final contactsListProvider =
    NotifierProvider<ContactsListNotifier, ContactsListState>(
      ContactsListNotifier.new,
    );

class ContactsListNotifier extends Notifier<ContactsListState> {
  static const _pageSize = 20;
  static const _searchDebounce = Duration(milliseconds: 350);

  late final WatchContactsUseCase _watchContacts;
  late final RefreshContactsUseCase _refreshContacts;
  late final SearchContactsUseCase _searchContacts;
  late final ConnectivityService _connectivity;
  StreamSubscription<List<Contact>>? _contactsSubscription;
  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _searchTimer;
  List<Contact> _allContacts = const [];
  bool _isOnline = false;
  bool _isInitialLoad = true;
  bool _isRefreshing = false;
  int _skip = 0;
  int _searchRequestId = 0;
  String? _errorMessage;

  @override
  ContactsListState build() {
    _watchContacts = ref.read(watchContactsUseCaseProvider);
    _refreshContacts = ref.read(refreshContactsUseCaseProvider);
    _searchContacts = ref.read(searchContactsUseCaseProvider);
    _connectivity = ref.read(connectivityProvider);
    state = const ContactsListState.initial();
    ref.onDispose(_dispose);
    _initialize();
    return state;
  }

  Future<void> _initialize() async {
    state = state.copyWith(status: ContactsListStatus.loading);
    _contactsSubscription = _watchContacts().listen(
      _onContacts,
      onError: _onContactsError,
    );
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _onConnectivityChanged,
      onError: _onConnectivityError,
    );

    try {
      _isOnline = await _connectivity.isOnline();
      state = state.copyWith(isOffline: !_isOnline);
      if (_isOnline) {
        await refresh();
      } else {
        _isInitialLoad = false;
        _publish();
      }
    } on Object catch (error) {
      _isOnline = false;
      _isInitialLoad = false;
      _errorMessage = error.toString();
      _publish();
    }
  }

  Future<void> refresh() async {
    if (!_isOnline) {
      _isInitialLoad = false;
      _isRefreshing = false;
      state = state.copyWith(isOffline: true);
      _publish();
      return;
    }

    _isRefreshing = true;
    _errorMessage = null;
    _publish();
    try {
      final hasMore = await _refreshContacts(limit: _pageSize, skip: 0);
      _skip = hasMore ? _pageSize : 0;
      state = state.copyWith(hasMore: hasMore);
    } on Object catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isInitialLoad = false;
      _isRefreshing = false;
      _publish();
    }
  }

  Future<void> loadMore() async {
    if (!_isOnline || !state.hasMore || state.isLoadingMore || _isRefreshing) {
      return;
    }

    state = state.copyWith(isLoadingMore: true);
    try {
      final hasMore = await _refreshContacts(limit: _pageSize, skip: _skip);
      _skip += _pageSize;
      state = state.copyWith(hasMore: hasMore);
    } on Object catch (error) {
      _errorMessage = error.toString();
    } finally {
      state = state.copyWith(isLoadingMore: false);
      _publish();
    }
  }

  void setQuery(String query) {
    final normalized = query.trim();
    _searchTimer?.cancel();
    _searchRequestId++;
    final requestId = _searchRequestId;
    state = state.copyWith(
      query: normalized,
      isSearching: false,
      errorMessage: null,
    );
    _errorMessage = null;
    _publish();

    if (normalized.isEmpty || !_isOnline) {
      return;
    }

    _searchTimer = Timer(_searchDebounce, () {
      _runSearch(normalized, requestId);
    });
  }

  Future<void> retry() async {
    if (state.query.isNotEmpty && _isOnline) {
      final requestId = ++_searchRequestId;
      await _runSearch(state.query, requestId);
    } else {
      await refresh();
    }
  }

  Future<void> _runSearch(String query, int requestId) async {
    if (requestId != _searchRequestId || !_isOnline) {
      return;
    }

    state = state.copyWith(isSearching: true);
    _errorMessage = null;
    _publish();
    try {
      await _searchContacts(query);
      if (requestId != _searchRequestId) {
        return;
      }
      state = state.copyWith(isSearching: false);
    } on Object catch (error) {
      if (requestId != _searchRequestId) {
        return;
      }
      _errorMessage = error.toString();
      state = state.copyWith(isSearching: false);
    } finally {
      if (requestId == _searchRequestId) {
        _publish();
      }
    }
  }

  void _onContacts(List<Contact> contacts) {
    _allContacts = contacts;
    _publish();
  }

  void _onContactsError(Object error, StackTrace stackTrace) {
    _isInitialLoad = false;
    _isRefreshing = false;
    _errorMessage = error.toString();
    _publish();
  }

  Future<void> _onConnectivityChanged(bool isOnline) async {
    _isOnline = isOnline;
    state = state.copyWith(isOffline: !isOnline);
    _errorMessage = null;
    if (isOnline && state.query.isEmpty) {
      await refresh();
    } else if (isOnline && state.query.isNotEmpty) {
      final requestId = ++_searchRequestId;
      await _runSearch(state.query, requestId);
    } else {
      _publish();
    }
  }

  void _onConnectivityError(Object error, StackTrace stackTrace) {
    _isOnline = false;
    _errorMessage = error.toString();
    _publish();
  }

  void _publish() {
    final filtered = _filterContacts(_allContacts, state.query);
    ContactsListStatus status;
    if (_isInitialLoad || _isRefreshing) {
      status = ContactsListStatus.loading;
    } else if (_errorMessage != null && filtered.isEmpty) {
      status = ContactsListStatus.error;
    } else if (filtered.isEmpty && _allContacts.isEmpty && !_isOnline) {
      status = ContactsListStatus.offline;
    } else if (filtered.isEmpty) {
      status = ContactsListStatus.empty;
    } else {
      status = ContactsListStatus.loaded;
    }

    state = state.copyWith(
      contacts: filtered,
      status: status,
      isOffline: !_isOnline,
      errorMessage: _errorMessage,
    );
  }

  List<Contact> _filterContacts(List<Contact> contacts, String query) {
    if (query.isEmpty) {
      return contacts;
    }
    final normalized = query.toLowerCase();
    return contacts
        .where((contact) {
          return contact.fullName.toLowerCase().contains(normalized) ||
              contact.email.toLowerCase().contains(normalized);
        })
        .toList(growable: false);
  }

  void _dispose() {
    _searchTimer?.cancel();
    _contactsSubscription?.cancel();
    _connectivitySubscription?.cancel();
  }
}

const _unset = Object();
