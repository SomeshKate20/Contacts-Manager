# Contacts Manager

Offline-first Flutter contacts manager built with Riverpod, Drift, Dio, and
go_router.

## Phase 2

The current phase implements the contacts list, pagination, pull-to-refresh,
search, and list states. API responses are merged into Drift before the UI
updates.

### Run

```powershell
flutter pub get
dart run build_runner build
flutter run
```

Use Flutter stable 3.47 or newer and Dart 3.13 or newer.

### Behavior

- The list subscribes to Drift and never reads API data directly.
- Initial loading, loaded, empty, offline, and error states are supported.
- Pagination loads 20 contacts at a time and stops when the API reports no more.
- Pull-to-refresh resets pagination and preserves pending local changes.
- Search waits 350 ms, filters the local Drift stream while offline, and
  searches the API while online.
- Stale search requests are ignored.
- Missing names, emails, phones, and avatars use visible fallbacks.

### Validation

```powershell
flutter analyze
flutter test
```

The Phase 2 controller tests cover debounce/stale-request handling and offline
local filtering.
