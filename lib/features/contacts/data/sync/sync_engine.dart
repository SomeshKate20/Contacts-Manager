import 'dart:async';
import 'dart:convert';

import '../../../../core/connectivity/connectivity_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/contact.dart';
import '../datasources/contact_local_data_source.dart';
import '../datasources/contact_remote_data_source.dart';
import '../mappers/contact_mapper.dart';

enum SyncStatus { idle, running, paused, failed }

class SyncEngine {
  factory SyncEngine({
    required ContactLocalDataSource local,
    required ContactRemoteDataSource remote,
    required ConnectivityService connectivity,
    DateTime Function()? now,
  }) {
    return SyncEngine._(local, remote, connectivity, now ?? _utcNow);
  }

  SyncEngine._(this._local, this._remote, this._connectivity, this._now);

  final ContactLocalDataSource _local;
  final ContactRemoteDataSource _remote;
  final ConnectivityService _connectivity;
  final DateTime Function() _now;
  final ContactMapper _mapper = const ContactMapper();
  final StreamController<SyncStatus> _statusController =
      StreamController<SyncStatus>.broadcast();
  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _retryTimer;
  Future<void>? _syncFuture;
  bool _started = false;

  Stream<SyncStatus> get statusStream => _statusController.stream;

  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      isOnline,
    ) {
      if (isOnline) {
        unawaited(sync());
      } else {
        _retryTimer?.cancel();
        _setStatus(SyncStatus.paused);
      }
    }, onError: (_, _) => _setStatus(SyncStatus.paused));
    unawaited(sync());
  }

  Future<void> sync() {
    final current = _syncFuture;
    if (current != null) {
      return current;
    }
    final future = _runSync();
    _syncFuture = future;
    return future.whenComplete(() {
      if (identical(_syncFuture, future)) {
        _syncFuture = null;
      }
    });
  }

  Future<void> retryFailed() async {
    _retryTimer?.cancel();
    await _local.resetFailedOutboxEntries();
    await sync();
  }

  Future<void> dispose() async {
    _retryTimer?.cancel();
    await _connectivitySubscription?.cancel();
    await _statusController.close();
  }

  Future<void> _runSync() async {
    _setStatus(SyncStatus.running);
    var terminalFailure = false;

    while (true) {
      if (!await _connectivity.isOnline()) {
        _setStatus(SyncStatus.paused);
        return;
      }

      final entries = await _local.getOutboxEntries();
      final now = _now();
      final due = entries.where(
        (entry) => entry.attempts < 5 && !entry.nextAttemptAt.isAfter(now),
      );
      final entry = due.isEmpty ? null : due.first;
      if (entry == null) {
        _scheduleNextAttempt(entries, now);
        _setStatus(terminalFailure ? SyncStatus.failed : SyncStatus.idle);
        return;
      }

      try {
        await _processEntry(entry);
      } on ApiException catch (error) {
        if (_isConnectionFailure(error)) {
          _setStatus(SyncStatus.paused);
          return;
        }
        terminalFailure = await _consumeFailure(entry, error);
      } on Object catch (error) {
        terminalFailure = await _consumeFailure(entry, error);
      }
    }
  }

  Future<void> _processEntry(OutboxEntry entry) async {
    final contact = Contact.fromJson(
      jsonDecode(entry.payload) as Map<String, dynamic>,
    );
    final payload = _mapper.toApiPayload(contact);

    switch (entry.operation) {
      case OutboxOperation.create:
        final created = await _remote.createUser(payload);
        final completion = await _local.completeCreate(
          entryId: entry.id,
          contactLocalId: entry.contactLocalId,
          requestPayload: entry.payload,
          serverId: created.id,
        );
        if (completion == CreateCompletion.removed) {
          try {
            await _remote.deleteUser(created.id);
          } on ApiException catch (error) {
            if (error.kind != ApiErrorKind.notFound) {
              rethrow;
            }
          }
        }
      case OutboxOperation.update:
        if (contact.serverId == null) {
          throw const FormatException(
            'Cannot update a contact without serverId',
          );
        }
        await _remote.updateUser(contact.serverId!, payload);
        await _local.completeUpdate(
          entryId: entry.id,
          contactLocalId: entry.contactLocalId,
          requestPayload: entry.payload,
          serverId: contact.serverId!,
        );
      case OutboxOperation.delete:
        if (contact.serverId == null) {
          await _local.completeDelete(
            entryId: entry.id,
            contactLocalId: entry.contactLocalId,
            requestPayload: entry.payload,
          );
          return;
        }
        try {
          await _remote.deleteUser(contact.serverId!);
        } on ApiException catch (error) {
          if (error.kind != ApiErrorKind.notFound) {
            rethrow;
          }
        }
        await _local.completeDelete(
          entryId: entry.id,
          contactLocalId: entry.contactLocalId,
          requestPayload: entry.payload,
        );
    }
  }

  Future<bool> _consumeFailure(OutboxEntry entry, Object error) async {
    final attempts = entry.attempts + 1;
    final terminal = attempts >= 5;
    final delaySeconds = terminal ? 0 : 1 << attempts;
    final nextAttemptAt = terminal
        ? _now()
        : _now().add(Duration(seconds: delaySeconds));
    await _local.markOutboxFailed(
      entryId: entry.id,
      attempts: attempts,
      nextAttemptAt: nextAttemptAt,
      lastError: error.toString(),
    );
    if (!terminal) {
      _scheduleRetry(nextAttemptAt);
    }
    return terminal;
  }

  void _scheduleNextAttempt(List<OutboxEntry> entries, DateTime now) {
    final retryable = entries.where((entry) => entry.attempts < 5).toList();
    if (retryable.isEmpty) {
      return;
    }
    final next = retryable
        .map((entry) => entry.nextAttemptAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    _scheduleRetry(next);
  }

  void _scheduleRetry(DateTime nextAttemptAt) {
    _retryTimer?.cancel();
    final delay = nextAttemptAt.difference(_now());
    _retryTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () => unawaited(sync()),
    );
  }

  bool _isConnectionFailure(ApiException error) {
    return error.kind == ApiErrorKind.network ||
        error.kind == ApiErrorKind.timeout ||
        error.kind == ApiErrorKind.canceled;
  }

  void _setStatus(SyncStatus status) {
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }

  static DateTime _utcNow() => DateTime.now().toUtc();
}
