# Contacts Manager

Offline-first Flutter contacts manager built with Riverpod, Drift, Dio, and
go_router.

## Phase 4

The current phase implements the single-worker outbox sync engine, connectivity
triggers, backoff, and manual retry. Writes remain local-first and are queued
by the repository.

### Run

```powershell
flutter pub get
dart run build_runner build
flutter run
```

Use Flutter stable 3.47 or newer and Dart 3.13 or newer.

### Behavior

- One sync worker processes queued operations in order.
- Launch and reconnect trigger synchronization.
- Create/edit is coalesced into one create operation.
- Create/delete removes the local contact and both queued operations.
- Edit/delete is coalesced into one delete operation.
- Edits made while a create request is in flight are sent as a follow-up update.
- Deletes made while a create request is in flight remove the newly created
  server resource when the create response arrives.
- Network, timeout, and canceled failures pause without consuming retries.
- Other failures use 2, 4, 8, 16, and 32 second backoff; the fifth failure
  marks the contact failed and exposes manual retry.
- A 404 delete is treated as already removed. Other 404s are explicit failures.

### Validation

```powershell
flutter analyze
flutter test
```

The Phase 4 tests cover create/edit and create/delete races, offline pause,
backoff, and the existing repository behavior.
