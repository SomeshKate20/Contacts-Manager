# Contacts Manager

Offline-first contacts manager for Flutter, built with Riverpod, Drift, Dio,
go_router, Freezed, and json_serializable.

## Phase 6

Phase 6 completes the edge-case review and project documentation. The app
supports local-first CRUD, pagination, search, sync, and explicit failure
handling.

## Requirements

- Flutter stable 3.47 or newer
- Dart 3.13 or newer
- Android, iOS, web, Windows, Linux, or macOS toolchain for the selected
  target

## Setup

```powershell
flutter pub get
dart run build_runner build
flutter run
```

For a clean generated-code rebuild:

```powershell
dart run build_runner build --delete-conflicting-outputs
```

The project uses `https://dummyjson.com` for remote data. The API's write
operations are simulated, and a later request for a newly created ID can 404.

## Architecture

```text
presentation -> use cases -> repository interface <- repository implementation
                                     |
                          remote and local data sources
```

- `core/` contains network, connectivity, and router infrastructure.
- `features/contacts/domain/` contains pure entities, repository contracts,
  and use cases. It has no Flutter, Drift, or Dio imports.
- `features/contacts/data/` contains Drift, API DTOs, mappers, repository
  implementation, and the sync engine.
- `features/contacts/presentation/` contains Riverpod providers/controllers,
  pages, widgets, and UI state.
- Widgets read only from Drift-backed streams. API results are merged into
  Drift before UI updates.
- No database or network code exists in widgets.
- Providers are scoped by `ProviderScope`; no global service singletons exist.

## Data model

The `contacts` table stores a UUID `localId`, nullable server ID, name, email,
phone, avatar, sync status, deleted flag, and update timestamp.

The `outbox` table stores operation, serialized payload, attempts, next retry
time, and last error. A contact change and its outbox entry are written in one
Drift transaction.

## List, search, and navigation

- Infinite scrolling requests 20 contacts at a time.
- Pull-to-refresh resets pagination and preserves pending local changes.
- Initial loading, loaded, empty, offline, and error states are explicit.
- Search waits 350 ms, filters the local stream while offline, and uses
  `/users/search` while online.
- Stale search requests are ignored.
- go_router provides list, detail, create, and edit routes.
- Missing values use visible fallbacks. Invalid or failed avatar URLs fall back
  to initials.

## Write and sync behavior

- Create, edit, and delete are local-first.
- Delete is hidden immediately and queued for removal.
- One sync worker processes operations in order.
- Launch and reconnect trigger sync.
- Create+edit coalesces to a create payload containing the latest edit.
- Create+delete removes both local state and the queued create.
- Edit+delete coalesces to delete.
- An edit made while create is in flight becomes a follow-up update.
- A delete made while create is in flight removes the newly created server
  resource when create returns.
- Network, timeout, and canceled failures pause without consuming retries.
- Other failures use 2, 4, 8, 16, and 32 second backoff.
- The fifth failure marks the contact failed and exposes manual retry.
- A delete 404 is treated as already removed. Other 404s remain explicit
  failures.

## Conflict handling

The app uses local intent and outbox coalescing rather than server timestamps:

- Pending and failed contacts are never overwritten by refresh.
- Deleted contacts are never restored by refresh.
- A newer local edit/delete replaces the queued operation for the same contact.
- A create response is checked against the current outbox entry before
  completion, preventing an edit/delete made during the request from being lost.
- Process termination during an ambiguous API call is an inherent limitation;
  the next sync cannot know whether the server applied the operation.

## Validation

```powershell
flutter analyze
flutter test
flutter test --coverage
```

The suite covers:

- API 404 mapping
- Drift-first repository writes
- Pending edit preservation during refresh
- Failed refresh/search preservation
- Create/edit/delete coalescing
- Create/edit and create/delete races
- Offline pause and connection-loss pause
- Backoff and terminal failure
- Manual retry
- 404 delete handling
- Search debounce/stale request handling
- Offline local filtering
- Form inline validation and Save protection
- Missing values and unusual names in the contact row

The current generated coverage snapshot is 52.99% (896/1691 executable lines).
Coverage is a diagnostic signal, not a substitute for the failure-path tests.

## Edge-case review

- First launch offline: local empty state remains usable and reconnect triggers
  sync.
- Connection loss during pagination: local rows remain visible and retry is
  available.
- Long/unusual names: rows use bounded wrapping and detail text wraps.
- Rotation: Riverpod/provider state survives widget recreation.
- Small screens and large text: list/form/detail use scrolling and flexible
  text layouts.
- Missing values: name, email, phone, and avatar have fallbacks.
- Invalid avatar URLs: the avatar widget displays initials on image failure.

## Limitations and assumptions

- `connectivity_plus` reports radio/network status, not guaranteed internet
  reachability.
- DummyJSON writes are simulated and not persisted. IDs and 404 behavior can
  vary.
- Search API results are merged into local storage, but old local matches can
  remain when the server response excludes them.
- Timers are in-memory and are not persisted across process termination.
- Server-side conflict resolution is intentionally not implemented because the
  API exposes no version or server update timestamp.
- The app does not perform background synchronization when the process is
  terminated.
- No real-device, accessibility audit, or browser integration test is included.
