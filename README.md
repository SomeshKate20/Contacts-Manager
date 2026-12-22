# Contacts Manager

Offline-first Flutter contacts manager built with Riverpod, Drift, Dio, and
go_router.

## Phase 3

The current phase implements contact detail, create/edit forms, inline
validation, confirmation delete, and navigation. Writes remain local-first and
are queued by the repository for later sync.

### Run

```powershell
flutter pub get
dart run build_runner build
flutter run
```

Use Flutter stable 3.47 or newer and Dart 3.13 or newer.

### Behavior

- Detail reads the contact from the Drift stream.
- Create/edit validates first name, email, and phone inline.
- Save is guarded against double-taps.
- Delete requires confirmation and is hidden immediately by the Drift stream.
- go_router provides list, detail, create, and edit routes.

### Validation

```powershell
flutter analyze
flutter test
```

The Phase 3 controller tests cover inline validation, edit delegation, and
double-tap Save protection.
