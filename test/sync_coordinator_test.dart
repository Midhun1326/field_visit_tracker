import 'package:flutter_test/flutter_test.dart';

import 'package:field_visit_tracker/data/database/app_database.dart';
import 'package:field_visit_tracker/data/models/visit.dart';
import 'package:field_visit_tracker/data/repositories/visit_repository.dart';
import 'package:field_visit_tracker/data/services/fake_sync_service.dart';
import 'package:field_visit_tracker/data/services/sync_coordinator.dart';

class FakeVisitRepository extends VisitRepository {
  FakeVisitRepository() : super(AppDatabase());

  final Map<String, Visit> visits = {};

  @override
  Future<void> saveVisit(Visit visit) async {
    visits[visit.id] = visit;
  }

  @override
  Future<Visit?> getVisit(String id) async => visits[id];

  @override
  Future<List<Visit>> getVisitsBySyncStatus(SyncStatus status) async {
    return visits.values.where((visit) => visit.syncStatus == status).toList();
  }

  @override
  Future<void> updateVisitStatus(
    String id,
    SyncStatus status, {
    int? attemptCount,
    DateTime? syncedAt,
  }) async {
    final visit = visits[id];
    if (visit == null) {
      return;
    }

    visits[id] = visit.copyWith(
      syncStatus: status,
      attemptCount: attemptCount ?? visit.attemptCount,
      syncedAt: status == SyncStatus.synced ? syncedAt ?? DateTime.now() : null,
    );
  }

  @override
  Future<void> resetSyncingVisitsToPending() async {
    for (final entry in visits.entries) {
      if (entry.value.syncStatus == SyncStatus.syncing) {
        visits[entry.key] = entry.value.copyWith(
          syncStatus: SyncStatus.pending,
          syncedAt: null,
        );
      }
    }
  }
}

Visit createVisit() {
  return Visit.create(
    shopName: 'Corner Shop',
    outcome: VisitOutcome.interested,
    visitedAt: DateTime(2026, 12, 17, 10),
  );
}

void main() {
  test(
    'offline failure retains visit and successful retry increments attempts',
    () async {
      final repository = FakeVisitRepository();
      final visit = createVisit();
      await repository.saveVisit(visit);

      final syncService = FakeSyncService(isOffline: true);
      final coordinator = SyncCoordinator(repository, syncService);

      await coordinator.syncVisit(visit.id);

      final failedVisit = repository.visits[visit.id]!;
      expect(failedVisit.syncStatus, SyncStatus.failed);
      expect(failedVisit.attemptCount, 1);
      expect(repository.visits.containsKey(visit.id), isTrue);

      syncService.isOffline = false;
      await coordinator.retryVisit(visit.id);

      final syncedVisit = repository.visits[visit.id]!;
      expect(syncedVisit.syncStatus, SyncStatus.synced);
      expect(syncedVisit.attemptCount, 2);
      expect(repository.visits.length, 1);
    },
  );

  test('concurrent calls for the same visit create only one attempt', () async {
    final repository = FakeVisitRepository();
    final visit = createVisit();
    await repository.saveVisit(visit);

    final syncService = FakeSyncService(
      delay: const Duration(milliseconds: 20),
    );
    final coordinator = SyncCoordinator(repository, syncService);

    final first = coordinator.syncVisit(visit.id);
    final duplicate = coordinator.syncVisit(visit.id);

    await Future.wait([first, duplicate]);

    expect(syncService.requestCount, 1);
    expect(repository.visits[visit.id]!.attemptCount, 1);
    expect(repository.visits[visit.id]!.syncStatus, SyncStatus.synced);
  });

  test(
    'startup retry recovers stale syncing and retries pending or failed visits',
    () async {
      final repository = FakeVisitRepository();
      final staleVisit = createVisit().copyWith(syncStatus: SyncStatus.syncing);
      final pendingVisit = createVisit().copyWith(
        syncStatus: SyncStatus.pending,
      );

      await repository.saveVisit(staleVisit);
      await repository.saveVisit(pendingVisit);

      final syncService = FakeSyncService(isOffline: true);
      final coordinator = SyncCoordinator(repository, syncService);

      await coordinator.retryPendingAndFailed();

      expect(repository.visits[staleVisit.id]!.syncStatus, SyncStatus.failed);
      expect(repository.visits[pendingVisit.id]!.syncStatus, SyncStatus.failed);
      expect(repository.visits[staleVisit.id]!.attemptCount, 1);
      expect(repository.visits[pendingVisit.id]!.attemptCount, 1);
    },
  );
}
