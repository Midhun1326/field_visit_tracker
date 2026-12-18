import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:field_visit_tracker/data/database/app_database.dart';
import 'package:field_visit_tracker/data/models/visit.dart';
import 'package:field_visit_tracker/data/repositories/visit_repository.dart';
import 'package:field_visit_tracker/data/services/connectivity_service.dart';
import 'package:field_visit_tracker/data/services/fake_sync_service.dart';
import 'package:field_visit_tracker/data/services/sync_coordinator.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_cubit.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_state.dart';

class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({required this.initiallyConnected}) {
    _controller = StreamController<bool>.broadcast(
      onListen: () => listenerCount++,
      onCancel: () => listenerCount--,
    );
  }

  bool initiallyConnected;
  late final StreamController<bool> _controller;
  int listenerCount = 0;

  void add(bool isConnected) => _controller.add(isConnected);

  @override
  Future<bool> isConnected() async => initiallyConnected;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  Future<void> dispose() => _controller.close();
}

class ConnectivityTestRepository extends VisitRepository {
  ConnectivityTestRepository() : super(AppDatabase());

  final Map<String, Visit> visits = {};

  @override
  Future<void> saveVisit(Visit visit) async {
    visits[visit.id] = visit;
  }

  @override
  Future<Visit?> getVisit(String id) async => visits[id];

  @override
  Future<List<Visit>> getTodaysVisits([DateTime? now]) async {
    final nowValue = now ?? DateTime.now();
    final start = DateTime(nowValue.year, nowValue.month, nowValue.day);
    final end = start.add(const Duration(days: 1));
    return visits.values
        .where(
          (visit) =>
              !visit.visitedAt.isBefore(start) && visit.visitedAt.isBefore(end),
        )
        .toList();
  }

  @override
  Future<List<Visit>> getVisitsBySyncStatus(SyncStatus status) async =>
      visits.values.where((visit) => visit.syncStatus == status).toList();

  @override
  Future<void> updateVisitStatus(
    String id,
    SyncStatus status, {
    int? attemptCount,
    DateTime? syncedAt,
  }) async {
    final visit = visits[id];
    if (visit == null) return;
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

Visit createVisit(String name, {SyncStatus status = SyncStatus.pending}) {
  return Visit.create(
    shopName: name,
    outcome: VisitOutcome.interested,
    visitedAt: DateTime.now(),
  ).copyWith(syncStatus: status);
}

void main() {
  test('initial online state is exposed', () async {
    final repository = ConnectivityTestRepository();
    final connectivity = FakeConnectivityService(initiallyConnected: true);
    final syncService = FakeSyncService();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
      connectivityService: connectivity,
      fakeSyncService: syncService,
    );

    await cubit.initialize();

    expect(cubit.state.connectivityMode, ConnectivityMode.auto);
    expect(cubit.state.isOnline, isTrue);
    expect(syncService.isOffline, isFalse);

    await cubit.close();
    await connectivity.dispose();
  });

  test('initial offline state is exposed', () async {
    final repository = ConnectivityTestRepository();
    final connectivity = FakeConnectivityService(initiallyConnected: false);
    final syncService = FakeSyncService();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
      connectivityService: connectivity,
      fakeSyncService: syncService,
    );

    await cubit.initialize();

    expect(cubit.state.isOnline, isFalse);
    expect(syncService.isOffline, isTrue);

    await cubit.close();
    await connectivity.dispose();
  });

  test('offline-to-online transition retries unsynced visits once', () async {
    final repository = ConnectivityTestRepository();
    final failed = createVisit('Offline Shop', status: SyncStatus.failed);
    await repository.saveVisit(failed);

    final connectivity = FakeConnectivityService(initiallyConnected: false);
    final syncService = FakeSyncService();
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(
      repository,
      coordinator,
      connectivityService: connectivity,
      fakeSyncService: syncService,
    );

    await cubit.initialize();
    connectivity.add(true);
    await Future<void>.delayed(Duration.zero);

    expect(syncService.isOffline, isFalse);

    connectivity.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(syncService.requestCount, 1);
    expect(repository.visits[failed.id]!.syncStatus, SyncStatus.synced);

    await cubit.close();
    await connectivity.dispose();
  });

  test(
    'manual overrides and switch back to auto update effective status',
    () async {
      final repository = ConnectivityTestRepository();
      final connectivity = FakeConnectivityService(initiallyConnected: false);
      final syncService = FakeSyncService();
      final cubit = VisitsCubit(
        repository,
        SyncCoordinator(repository, syncService),
        connectivityService: connectivity,
        fakeSyncService: syncService,
      );

      await cubit.initialize();
      cubit.setConnectivityMode(ConnectivityMode.online);
      expect(cubit.state.isOnline, isTrue);
      expect(syncService.isOffline, isFalse);

      cubit.setConnectivityMode(ConnectivityMode.offline);
      expect(cubit.state.isOnline, isFalse);
      expect(syncService.isOffline, isTrue);

      cubit.setConnectivityMode(ConnectivityMode.auto);
      expect(cubit.state.isOnline, isFalse);

      await cubit.close();
      await connectivity.dispose();
    },
  );

  test('concurrent manual and automatic retry creates one request', () async {
    final repository = ConnectivityTestRepository();
    final failed = createVisit('Retry Shop', status: SyncStatus.failed);
    await repository.saveVisit(failed);

    final connectivity = FakeConnectivityService(initiallyConnected: false);
    final syncService = FakeSyncService(
      delay: const Duration(milliseconds: 20),
    );
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(
      repository,
      coordinator,
      connectivityService: connectivity,
      fakeSyncService: syncService,
    );

    await cubit.initialize();
    connectivity.add(true);
    final manual = cubit.retryVisit(failed.id);

    await Future.wait([
      manual,
      Future<void>.delayed(const Duration(milliseconds: 30)),
    ]);

    expect(syncService.requestCount, 1);
    expect(repository.visits[failed.id]!.syncStatus, SyncStatus.synced);

    await cubit.close();
    await connectivity.dispose();
  });

  test('connectivity subscription is cancelled on Cubit close', () async {
    final repository = ConnectivityTestRepository();
    final connectivity = FakeConnectivityService(initiallyConnected: true);
    final syncService = FakeSyncService();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
      connectivityService: connectivity,
      fakeSyncService: syncService,
    );

    await cubit.initialize();
    expect(connectivity.listenerCount, 1);

    await cubit.close();
    await Future<void>.delayed(Duration.zero);
    expect(connectivity.listenerCount, 0);

    await connectivity.dispose();
  });
}
