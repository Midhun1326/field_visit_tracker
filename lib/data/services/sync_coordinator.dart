import '../models/visit.dart';
import '../repositories/visit_repository.dart';
import 'sync_service.dart';

typedef SyncStatusChangeCallback =
    void Function(String visitId, SyncStatus status);

class SyncCoordinator {
  SyncCoordinator(this.repository, this.syncService, {this.onStatusChange});

  final VisitRepository repository;
  final SyncService syncService;
  SyncStatusChangeCallback? onStatusChange;

  void setStatusChangeCallback(SyncStatusChangeCallback? callback) {
    onStatusChange = callback;
  }

  final Set<String> _activeVisitIds = <String>{};
  bool _startupRetryStarted = false;

  bool isSynchronizing(String visitId) => _activeVisitIds.contains(visitId);

  void _notifyStatusChange(String visitId, SyncStatus status) {
    try {
      onStatusChange?.call(visitId, status);
    } catch (_) {
      // UI callbacks must not affect synchronization or persistence.
    }
  }

  Future<void> recoverStaleSyncingVisits() async {
    await repository.resetSyncingVisitsToPending();
  }

  Future<void> retryPendingAndFailed() async {
    if (_startupRetryStarted) {
      return;
    }

    _startupRetryStarted = true;

    try {
      await recoverStaleSyncingVisits();
      await retryUnsyncedVisits();
    } catch (_) {
      _startupRetryStarted = false;
      rethrow;
    }
  }

  Future<void> retryUnsyncedVisits() async {
    final pending = await repository.getVisitsBySyncStatus(SyncStatus.pending);
    final failed = await repository.getVisitsBySyncStatus(SyncStatus.failed);

    final visitIds = <String>{
      ...pending.map((visit) => visit.id),
      ...failed.map((visit) => visit.id),
    };

    for (final visitId in visitIds) {
      await syncVisit(visitId);
    }
  }

  Future<void> retryVisit(String visitId) {
    return syncVisit(visitId);
  }

  Future<void> syncVisit(String visitId) async {
    if (_activeVisitIds.contains(visitId)) {
      return;
    }

    final visit = await repository.getVisit(visitId);
    if (visit == null || visit.syncStatus == SyncStatus.synced) {
      return;
    }

    if (_activeVisitIds.contains(visitId)) {
      return;
    }

    _activeVisitIds.add(visitId);

    try {
      final attemptCount = visit.attemptCount + 1;

      await repository.updateVisitStatus(
        visitId,
        SyncStatus.syncing,
        attemptCount: attemptCount,
      );
      _notifyStatusChange(visitId, SyncStatus.syncing);

      try {
        final syncingVisit = visit.copyWith(
          syncStatus: SyncStatus.syncing,
          attemptCount: attemptCount,
        );
        await syncService.syncVisit(syncingVisit);

        await repository.updateVisitStatus(
          visitId,
          SyncStatus.synced,
          attemptCount: attemptCount,
          syncedAt: DateTime.now(),
        );
        _notifyStatusChange(visitId, SyncStatus.synced);
      } catch (_) {
        await repository.updateVisitStatus(
          visitId,
          SyncStatus.failed,
          attemptCount: attemptCount,
        );
        _notifyStatusChange(visitId, SyncStatus.failed);
      }
    } catch (_) {
      // A repository update failure is already persisted externally or
      // should be retried manually; never leave an in-process local set entry.
    } finally {
      _activeVisitIds.remove(visitId);
    }
  }
}
