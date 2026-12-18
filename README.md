# Field Visit Tracker

An offline-first Flutter application for recording and tracking field visits. Visits are saved locally in SQLite before synchronization is attempted, ensuring that recorded data remains available even when network connectivity is unavailable.

## Demo Video

[▶ Watch Application Demo](https://drive.google.com/file/d/1zuaoEHLEjLTBuyMOLQLFoTleHZinzDf8/view?usp=sharing)

The demonstration showcases offline visit creation, local SQLite
persistence, automatic connectivity detection, and synchronization
when network connectivity is restored.

## Implemented Features

- Today's visits dashboard with date and pull-to-refresh
- Automatic device connectivity monitoring
- Real-time online and offline status indicator
- Total, synced, pending, syncing, and failed visit counts
- Separate visit logging form with validation
- Visit outcomes and optional notes
- SQLite persistence as the single source of truth
- Automatic synchronization after local save
- Automatic retry when network connectivity is restored
- Manual retry for failed visits
- Startup retry and stale synchronization recovery
- Duplicate-submission and concurrent-sync prevention
- Loading, empty, populated, and error states

## Technology Stack

- Flutter and Dart
- Material 3
- Flutter BLoC / Cubit
- SQLite (`sqflite`)
- `connectivity_plus`
- Flutter unit and widget testing

## Getting Started

### Prerequisites

- Flutter SDK compatible with Dart `^3.7.2`
- Android emulator, iOS simulator, or a configured mobile device

### Run the Application

Clone the repository:

```bash
git clone https://github.com/Midhun1326/field_visit_tracker.git
cd field_visit_tracker
```

Run the application:

```bash
flutter run
```

Flutter resolves the required dependencies automatically. If needed, dependencies can also be installed separately using `flutter pub get`.

## Architecture

The application separates presentation, state management, persistence, connectivity monitoring, and synchronization responsibilities.

```text
lib/
├── screens/
├── features/
│   └── visits/
│       └── cubit/
├── data/
│   ├── models/
│   ├── database/
│   ├── repositories/
│   └── services/
├── app.dart
└── main.dart
```

- **Presentation:** Displays visit information, connectivity status, and form validation.
- **Cubit:** Manages application state, visit submission, connectivity changes, and synchronization coordination.
- **Repository:** Provides access to locally persisted visit records.
- **Database:** Manages SQLite storage.
- **Services:** Handle connectivity monitoring and simulated synchronization.
- **SyncCoordinator:** Manages synchronization transitions, retries, and concurrent operation protection.

SQLite remains the single source of truth. Dependencies are injected to keep components maintainable and testable.

## Offline-first Workflow

1. The user enters visit details and submits the form.
2. The Cubit validates the input and saves the visit through the repository.
3. The visit is persisted in SQLite before synchronization begins.
4. The form closes after successful local persistence.
5. The synchronization coordinator attempts synchronization asynchronously.
6. Synchronization status changes are reflected in the dashboard.
7. When network connectivity is restored, pending and failed visits are automatically retried.

Connectivity is monitored through device network events and rechecked when the application resumes.

### Synchronization States

```text
pending → syncing → synced
pending → syncing → failed
failed  → syncing → synced
failed  → syncing → failed
```

Stale syncing records left after application termination are recovered during startup.

## Simulated Synchronization

The application uses `FakeSyncService` to demonstrate synchronization without requiring a production backend.

- When online, synchronization succeeds after a configured delay.
- When offline, synchronization raises a deterministic `NetworkException`.
- Failed visits remain safely persisted in SQLite.
- Restored connectivity triggers automatic retry.
- Failed visits can also be retried manually.

Device connectivity controls the simulated service. No visit data is transmitted to a real server.

## Retry and Concurrency Handling

- Active visit IDs prevent concurrent synchronization of the same record.
- Synchronization attempts update the persisted attempt count.
- Failed visits support manual retry.
- Startup recovery handles stale syncing records.
- Pending and failed visits are retried when connectivity is restored.
- Duplicate connectivity events are ignored unless the effective status changes.
- Duplicate form submissions are prevented.
- Synchronization does not block successful local visit creation.

## Testing

The project includes tests covering visit submission, validation, offline persistence, synchronization, retry behavior, and concurrency handling.

Run static analysis:

```bash
flutter analyze
```

Run the test suite:

```bash
flutter test
```

Build an Android debug APK:

```bash
flutter build apk --debug
```

## Demonstration

1. Launch the application and view today's visits dashboard.
2. Create a visit while connected to a network and observe its synchronization status.
3. Submit incomplete visit details to verify form validation.
4. Disable Wi-Fi and mobile data to simulate offline usage.
5. Create one or more visits and verify that they remain locally available.
6. Close and reopen the application to verify data persistence.
7. Restore network connectivity and observe automatic synchronization.
8. Verify that synchronization completes without creating duplicate records.

## Assumptions and Limitations

- Network availability does not guarantee actual internet reachability.
- Synchronization is simulated rather than connected to a production API.
- No authentication or server-side persistence is implemented.
- Automatic synchronization operates while the application is running, during startup, and when connectivity is restored.
- Synchronization while the application is terminated is not supported.
- The dashboard displays visits based on the device's local calendar day.

## What I Would Do Next

Given more time, I would replace the simulated synchronization service with a real backend supporting idempotent requests and server-side deduplication. This would improve synchronization reliability across interrupted connections and repeated requests while preserving the existing offline-first architecture.

## Development Approach

The application was developed using OpenAI Codex through an incremental implementation approach:

1. Local database and repository
2. Synchronization and retry mechanism
3. Cubit state management
4. UI and application integration
5. Automatic connectivity monitoring

The implementation was reviewed and refined through automated testing and manual application verification.