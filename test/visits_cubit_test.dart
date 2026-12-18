import 'package:flutter_test/flutter_test.dart';

import 'package:field_visit_tracker/data/database/app_database.dart';
import 'package:field_visit_tracker/data/models/visit.dart';
import 'package:field_visit_tracker/data/repositories/visit_repository.dart';
import 'package:field_visit_tracker/data/services/fake_sync_service.dart';
import 'package:field_visit_tracker/data/services/sync_coordinator.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_cubit.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_state.dart';

class CubitTestRepository extends VisitRepository {
  CubitTestRepository() : super(AppDatabase());

  final Map<String, Visit> visits = {};
  bool failSave = false;
  bool failLoad = false;

  @override
  Future<void> saveVisit(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (failSave) {
      throw Exception('database unavailable');
    }
    visits[visit.id] = visit;
  }

  @override
  Future<Visit?> getVisit(String id) async => visits[id];

  @override
  Future<List<Visit>> getTodaysVisits([DateTime? now]) async {
    await Future<void>.delayed(Duration.zero);
    if (failLoad) {
      throw Exception('database unavailable');
    }

    final localNow = now ?? DateTime.now();
    final start = DateTime(localNow.year, localNow.month, localNow.day);
    final end = start.add(const Duration(days: 1));

    return visits.values.where((visit) {
        return !visit.visitedAt.isBefore(start) &&
            visit.visitedAt.isBefore(end);
      }).toList()
      ..sort((a, b) => b.visitedAt.compareTo(a.visitedAt));
  }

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

void main() {
  final fixedNow = DateTime(2026, 12, 17, 12);

  test('initial loading succeeds and visits load', () async {
    final repository = CubitTestRepository();
    final syncService = FakeSyncService();
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

    final states = <VisitsState>[];
    final subscription = cubit.stream.listen(states.add);

    await cubit.initialize();

    expect(cubit.state.loadStatus, VisitsLoadStatus.success);
    expect(cubit.state.visits, isEmpty);
    expect(
      states.any((state) => state.loadStatus == VisitsLoadStatus.loading),
      isTrue,
    );

    await subscription.cancel();
    await cubit.close();
  });

  test(
    'successful local visit creation is retained and synchronizes',
    () async {
      final repository = CubitTestRepository();
      final syncService = FakeSyncService(
        delay: const Duration(milliseconds: 20),
      );
      final coordinator = SyncCoordinator(repository, syncService);
      final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

      await cubit.submitVisit(
        shopName: 'Corner Shop',
        outcome: VisitOutcome.interested,
        note: 'Ask for the owner',
      );

      expect(cubit.state.submissionStatus, VisitSubmissionStatus.success);
      expect(cubit.state.visits, hasLength(1));
      expect(repository.visits.values.single.shopName, 'Corner Shop');

      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(repository.visits.values.single.syncStatus, SyncStatus.synced);
      expect(cubit.state.syncedCount, 1);

      await cubit.close();
    },
  );

  test('invalid form submission shows validation message', () async {
    final repository = CubitTestRepository();
    final syncService = FakeSyncService();
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

    await cubit.submitVisit(shopName: '  ', outcome: null);

    expect(cubit.state.submissionStatus, VisitSubmissionStatus.failure);
    expect(cubit.state.validationMessage, 'Shop name is required.');
    expect(repository.visits, isEmpty);

    await cubit.close();
  });

  test(
    'offline creation remains failed locally and supports manual retry',
    () async {
      final repository = CubitTestRepository();
      final syncService = FakeSyncService(
        isOffline: true,
        delay: Duration.zero,
      );
      final coordinator = SyncCoordinator(repository, syncService);
      final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

      await cubit.submitVisit(
        shopName: 'Offline Shop',
        outcome: VisitOutcome.successful,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final visitId = repository.visits.keys.single;
      expect(repository.visits[visitId]!.syncStatus, SyncStatus.failed);
      expect(repository.visits[visitId]!.attemptCount, 1);
      expect(cubit.state.failedCount, 1);

      syncService.isOffline = false;
      await cubit.retryVisit(visitId);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(repository.visits[visitId]!.syncStatus, SyncStatus.synced);
      expect(repository.visits[visitId]!.attemptCount, 2);
      expect(cubit.state.syncedCount, 1);

      await cubit.close();
    },
  );

  test('repository load and save failures are exposed safely', () async {
    final repository = CubitTestRepository();
    final coordinator = SyncCoordinator(repository, FakeSyncService());
    final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

    repository.failLoad = true;
    await cubit.initialize();
    expect(cubit.state.loadStatus, VisitsLoadStatus.failure);
    expect(cubit.state.errorMessage, contains('Could not load visits'));

    repository.failLoad = false;
    repository.failSave = true;
    await cubit.submitVisit(
      shopName: 'Broken Database Shop',
      outcome: VisitOutcome.closed,
    );

    expect(cubit.state.submissionStatus, VisitSubmissionStatus.failure);
    expect(cubit.state.errorMessage, contains('Could not save visit'));

    await cubit.close();
  });

  test('submission status resets for a fresh form session', () async {
    final repository = CubitTestRepository();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, FakeSyncService()),
      now: () => fixedNow,
    );

    cubit.emit(
      cubit.state.copyWith(
        submissionStatus: VisitSubmissionStatus.success,
        validationMessage: 'old validation',
        errorMessage: 'old error',
      ),
    );

    cubit.resetSubmissionStatus();

    expect(cubit.state.submissionStatus, VisitSubmissionStatus.idle);
    expect(cubit.state.validationMessage, isNull);
    expect(cubit.state.errorMessage, isNull);

    await cubit.close();
  });

  test('safe disposal during an async save emits no later state', () async {
    final repository = CubitTestRepository();
    final coordinator = SyncCoordinator(repository, FakeSyncService());
    final cubit = VisitsCubit(repository, coordinator, now: () => fixedNow);

    final submission = cubit.submitVisit(
      shopName: 'Closing Shop',
      outcome: VisitOutcome.successful,
    );

    await cubit.close();
    await submission;

    expect(cubit.isClosed, isTrue);
  });
}
