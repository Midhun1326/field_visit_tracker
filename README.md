# Field Visit Tracker

An offline-first Flutter application for recording and tracking field visits.
Visits are saved in SQLite before synchronization is attempted, so a failed or
simulated offline synchronization does not lose locally recorded data.

## Implemented Features

- Today's visits dashboard with date and pull-to-refresh
- Simulated online/offline connectivity control
- Total, synced, pending, syncing, and failed visit counts
- Separate visit logging form with validation
- Optional visit notes and existing visit outcome values
- SQLite persistence as the source of truth
- Automatic synchronization after local save
- Manual retry for failed visits
- Startup retry and stale `syncing` record recovery
- Duplicate-submission and concurrent-sync prevention
- Loading, empty, populated, and error states

## Technology Stack

- Flutter and Dart
- Material 3
- Flutter BLoC/Cubit
- SQLite through `sqflite`
- `connectivity_plus` for device network availability events
- Flutter test and widget test

## Architecture

The application uses presentation, state, repository, database, and
synchronization layers:

- `lib/screens/` contains dashboard, form, and reusable UI widgets.
- `lib/features/visits/cubit/` owns dashboard and submission state.
- `lib/data/models/` defines visit and synchronization models.
- `lib/data/database/` owns the SQLite database connection.
- `lib/data/repositories/` provides the SQLite repository API.
- `lib/data/services/` provides synchronization abstractions and coordination.
- `lib/app.dart` owns Material 3 configuration and dependency injection.
- `lib/main.dart` creates the production dependency graph once.

The Cubit does not access SQLite or the sync service directly. It uses the
repository and coordinator so presentation widgets remain independent of
persistence and synchronization implementation details.

## Offline-first Workflow

1. The user validates and submits a visit.
2. The Cubit saves the visit locally through `VisitRepository`.
3. SQLite is updated immediately and the form closes after successful local save.
4. The `SyncCoordinator` starts synchronization asynchronously.
5. The coordinator marks the visit `syncing`, calls the sync service, then marks
   it `synced` or `failed`.
6. Sync state changes trigger the Cubit to refresh today's visits.
7. In Auto mode, connectivity events and application resume rechecks update the
   effective status. An offline-to-online transition retries pending and failed
   visits through the existing coordinator.

Synchronization transitions are:

```text
pending -> syncing -> synced
pending -> syncing -> failed
failed -> syncing -> synced
failed -> syncing -> failed
syncing (left stale after termination) -> pending -> syncing -> result
```

## Fake Synchronization Service

This project uses `FakeSyncService` as a deterministic demonstration service.
It is not a production backend. The Cubit sets `isOffline` on the same fake
service instance from effective connectivity status, while manual Online and
Offline choices act as clearly labelled testing overrides.

When online, synchronization succeeds after the configured delay. When offline,
it raises `NetworkException`, leaving the visit locally persisted with `failed`
status and an incremented attempt count.

## Retry and Concurrency Handling

- `SyncCoordinator` tracks active visit IDs and ignores duplicate sync calls.
- Each synchronization attempt increments `attempt_count` exactly once.
- Manual retry is available only for failed visits.
- Startup recovery resets stale `syncing` records to `pending`.
- Startup then retries pending and failed records only when effective
  connectivity is online.
- Reconnection retries pending and failed records once per effective offline-to-online transition.
- Duplicate connectivity events are ignored unless effective status changes.
- Cubit submission uses an in-process guard to prevent duplicate form submissions.
- SQLite remains the source of truth for persisted status and counts.

## Setup

Requirements:

- Flutter SDK compatible with Dart `^3.7.2`
- Android SDK, or another configured Flutter target

Install dependencies:

```powershell
flutter pub get
```

Run the application:

```powershell
flutter run
```

## Testing

Format source files:

```powershell
dart format lib test
```

Run analysis:

```powershell
flutter analyze
```

Run tests:

```powershell
flutter test
```

Build the Android debug APK:

```powershell
flutter build apk --debug
```

## Demonstration Steps

1. Launch with no saved visits to verify the empty dashboard.
2. Log a valid visit while online. It should save locally and become synced.
3. Submit empty or incomplete data to verify validation.
4. Leave the connectivity control on `Auto`, or use the clearly labelled
   `Offline` testing override.
5. Log multiple visits offline. Each should remain locally saved and become failed.
6. Retry a failed visit while still offline to verify it remains failed.
7. Switch to `Online` and retry a failed visit to verify it becomes synced.
8. Restart the application while records are pending or failed to verify startup retry behavior.

## Assumptions and Limitations

- Device connectivity reflects network availability, not guaranteed internet reachability.
- Manual Online and Offline choices are simulation overrides for testing.
- Synchronization has no production API, authentication, or server-side queue.
- There is no background sync process outside application startup and manual retry.
- The app persists all visits locally in one SQLite database.
- The dashboard filters visits by local calendar day.
- Restart validation requires sufficient platform SQLite support on the selected target.
