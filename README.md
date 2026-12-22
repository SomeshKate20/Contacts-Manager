# Contacts Manager

Offline-first Flutter contacts manager built with Riverpod, Drift, Dio, and
go_router.

## Phase 5

The current phase adds repository and sync failure-path tests plus one widget
test. Production behavior remains unchanged from Phase 4.

### Run

```powershell
flutter pub get
dart run build_runner build
flutter run
```

Use Flutter stable 3.47 or newer and Dart 3.13 or newer.

### Behavior

- Repository tests verify failed refresh/search never alter local contacts.
- Sync tests verify connection loss pauses without consuming retries.
- Sync tests verify 404 delete is accepted and manual retry resets failed entries.
- A widget test verifies inline form errors from the real form page.

### Validation

```powershell
flutter analyze
flutter test
```

The Phase 5 suite covers repository failure preservation, sync failure paths,
and the form widget.
