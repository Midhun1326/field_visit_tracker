import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/visit.dart';
import '../../../data/repositories/visit_repository.dart';
import '../../../data/services/connectivity_service.dart';
import '../../../data/services/fake_sync_service.dart';
import '../../../data/services/sync_coordinator.dart';
import 'visits_state.dart';

class VisitsCubit extends Cubit<VisitsState> {
  VisitsCubit(
    this.repository,
    this.syncCoordinator, {
    DateTime Function()? now,
    ConnectivityService? connectivityService,
    FakeSyncService? fakeSyncService,
  }) : _now = now ?? DateTime.now,
       _connectivityService = connectivityService,
       _fakeSyncService = fakeSyncService,
       super(const VisitsState()) {
    syncCoordinator.setStatusChangeCallback(_onSyncStatusChange);
  }

  final VisitRepository repository;
  final SyncCoordinator syncCoordinator;
  final DateTime Function() _now;
  final ConnectivityService? _connectivityService;
  final FakeSyncService? _fakeSyncService;

  bool _initializationStarted = false;
  bool _isSubmitting = false;
  int _refreshGeneration = 0;
  bool _actualIsOnline = true;
  bool _autoRetryInProgress = false;
  StreamSubscription<bool>? _connectivitySubscription;

  void resetSubmissionStatus() {
    if (isClosed || state.submissionStatus == VisitSubmissionStatus.idle) {
      return;
    }

    emit(
      state.copyWith(
        submissionStatus: VisitSubmissionStatus.idle,
        clearValidationMessage: true,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> initialize() async {
    if (_initializationStarted) {
      return;
    }

    _initializationStarted = true;
    await _initializeConnectivity();
    await refreshTodaysVisits(showLoading: true);

    if (isClosed) {
      return;
    }

    unawaited(_runStartupRetry());
  }

  Future<void> _runStartupRetry() async {
    try {
      if (state.isOnline) {
        await syncCoordinator.retryPendingAndFailed();
      } else {
        await syncCoordinator.recoverStaleSyncingVisits();
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            loadStatus: VisitsLoadStatus.failure,
            errorMessage: 'Synchronization could not start: $error',
          ),
        );
      }
    }
  }

  Future<void> refreshTodaysVisits({bool showLoading = false}) async {
    if (isClosed) {
      return;
    }

    final generation = ++_refreshGeneration;

    if (showLoading) {
      emit(
        state.copyWith(
          loadStatus: VisitsLoadStatus.loading,
          clearErrorMessage: true,
        ),
      );
    }

    try {
      final visits = await repository.getTodaysVisits(_now());

      if (isClosed || generation != _refreshGeneration) {
        return;
      }

      emit(
        state.copyWith(
          visits: visits,
          loadStatus: VisitsLoadStatus.success,
          clearErrorMessage: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _refreshGeneration) {
        return;
      }

      emit(
        state.copyWith(
          loadStatus: VisitsLoadStatus.failure,
          errorMessage: 'Could not load visits: $error',
        ),
      );
    }
  }

  Future<void> submitVisit({
    required String shopName,
    required VisitOutcome? outcome,
    String? note,
  }) async {
    if (isClosed || _isSubmitting) {
      return;
    }

    final trimmedShopName = shopName.trim();

    if (trimmedShopName.isEmpty) {
      emit(
        state.copyWith(
          submissionStatus: VisitSubmissionStatus.failure,
          validationMessage: 'Shop name is required.',
          clearErrorMessage: true,
        ),
      );
      return;
    }

    if (outcome == null) {
      emit(
        state.copyWith(
          submissionStatus: VisitSubmissionStatus.failure,
          validationMessage: 'Choose a visit outcome.',
          clearErrorMessage: true,
        ),
      );
      return;
    }

    _isSubmitting = true;
    emit(
      state.copyWith(
        submissionStatus: VisitSubmissionStatus.submitting,
        clearValidationMessage: true,
        clearErrorMessage: true,
      ),
    );

    final visit = Visit.create(
      shopName: trimmedShopName,
      outcome: outcome,
      visitedAt: _now(),
      note: note,
    );

    try {
      await repository.saveVisit(visit);

      if (isClosed) {
        return;
      }

      emit(
        state.copyWith(
          submissionStatus: VisitSubmissionStatus.success,
          clearValidationMessage: true,
          clearErrorMessage: true,
        ),
      );

      await refreshTodaysVisits();

      if (!isClosed) {
        unawaited(_syncVisit(visit.id));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            submissionStatus: VisitSubmissionStatus.failure,
            errorMessage: 'Could not save visit: $error',
            clearValidationMessage: true,
          ),
        );
      }
    } finally {
      _isSubmitting = false;
    }
  }

  Future<void> _syncVisit(String visitId) async {
    try {
      await syncCoordinator.syncVisit(visitId);
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: 'Synchronization could not start: $error',
          ),
        );
        await refreshTodaysVisits();
      }
    }
  }

  Future<void> retryVisit(String visitId) async {
    if (isClosed) {
      return;
    }

    final eligible = state.visits.any(
      (visit) =>
          visit.id == visitId &&
          (visit.syncStatus == SyncStatus.pending ||
              visit.syncStatus == SyncStatus.failed),
    );

    if (!eligible) {
      return;
    }

    await _syncVisit(visitId);
  }

  void _onSyncStatusChange(String visitId, SyncStatus status) {
    if (isClosed) {
      return;
    }

    unawaited(refreshTodaysVisits());
  }

  Future<void> _initializeConnectivity() async {
    final service = _connectivityService;
    if (service == null) {
      _applyEffectiveConnectivity(true);
      return;
    }

    await _connectivitySubscription?.cancel();
    _connectivitySubscription = service.onConnectivityChanged.listen(
      _onActualConnectivityChanged,
      onError: (_) {},
    );

    try {
      _actualIsOnline = await service.isConnected();
      _applyEffectiveConnectivity(_effectiveConnectivity(_actualIsOnline));
    } catch (_) {
      _applyEffectiveConnectivity(false);
    }
  }

  bool _effectiveConnectivity(bool actualIsOnline) {
    switch (state.connectivityMode) {
      case ConnectivityMode.auto:
        return actualIsOnline;
      case ConnectivityMode.online:
        return true;
      case ConnectivityMode.offline:
        return false;
    }
  }

  void _onActualConnectivityChanged(bool isConnected) {
    if (isClosed) {
      return;
    }

    _actualIsOnline = isConnected;
    if (state.connectivityMode == ConnectivityMode.auto) {
      _applyEffectiveConnectivity(isConnected);
    }
  }

  void setConnectivityMode(ConnectivityMode mode) {
    if (isClosed || state.connectivityMode == mode) {
      return;
    }

    emit(state.copyWith(connectivityMode: mode));
    _applyEffectiveConnectivity(
      mode == ConnectivityMode.auto
          ? _actualIsOnline
          : mode == ConnectivityMode.online,
    );
  }

  Future<void> recheckConnectivity() async {
    final service = _connectivityService;
    if (isClosed || service == null) {
      return;
    }

    try {
      _actualIsOnline = await service.isConnected();
      if (state.connectivityMode == ConnectivityMode.auto) {
        _applyEffectiveConnectivity(_actualIsOnline);
      }
    } catch (_) {
      if (state.connectivityMode == ConnectivityMode.auto) {
        _applyEffectiveConnectivity(false);
      }
    }
  }

  void _applyEffectiveConnectivity(bool isOnline) {
    if (isClosed) {
      return;
    }

    final changed = state.isOnline != isOnline;
    if (!changed) {
      _fakeSyncService?.isOffline = !isOnline;
      return;
    }

    emit(state.copyWith(isOnline: isOnline));
    _fakeSyncService?.isOffline = !isOnline;

    if (isOnline) {
      unawaited(_retryAfterReconnection());
    }
  }

  Future<void> _retryAfterReconnection() async {
    if (_autoRetryInProgress || isClosed) {
      return;
    }

    _autoRetryInProgress = true;
    try {
      await syncCoordinator.recoverStaleSyncingVisits();
      await syncCoordinator.retryUnsyncedVisits();
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: 'Automatic synchronization could not start',
          ),
        );
      }
    } finally {
      _autoRetryInProgress = false;
    }
  }

  @override
  Future<void> close() async {
    syncCoordinator.setStatusChangeCallback(null);
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _refreshGeneration++;
    await super.close();
  }
}
