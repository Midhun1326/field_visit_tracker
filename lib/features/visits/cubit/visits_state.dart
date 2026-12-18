import '../../../data/models/visit.dart';

enum VisitsLoadStatus { initial, loading, success, failure }

enum VisitSubmissionStatus { idle, submitting, success, failure }

enum ConnectivityMode { auto, online, offline }

class VisitsState {
  const VisitsState({
    this.visits = const [],
    this.loadStatus = VisitsLoadStatus.initial,
    this.submissionStatus = VisitSubmissionStatus.idle,
    this.errorMessage,
    this.validationMessage,
    this.connectivityMode = ConnectivityMode.auto,
    this.isOnline = true,
  });

  final List<Visit> visits;
  final VisitsLoadStatus loadStatus;
  final VisitSubmissionStatus submissionStatus;
  final String? errorMessage;
  final String? validationMessage;
  final ConnectivityMode connectivityMode;
  final bool isOnline;

  int get pendingCount =>
      visits.where((visit) => visit.syncStatus == SyncStatus.pending).length;
  int get syncingCount =>
      visits.where((visit) => visit.syncStatus == SyncStatus.syncing).length;
  int get syncedCount =>
      visits.where((visit) => visit.syncStatus == SyncStatus.synced).length;
  int get failedCount =>
      visits.where((visit) => visit.syncStatus == SyncStatus.failed).length;

  VisitsState copyWith({
    List<Visit>? visits,
    VisitsLoadStatus? loadStatus,
    VisitSubmissionStatus? submissionStatus,
    String? errorMessage,
    String? validationMessage,
    ConnectivityMode? connectivityMode,
    bool? isOnline,
    bool clearErrorMessage = false,
    bool clearValidationMessage = false,
  }) {
    return VisitsState(
      visits: visits ?? this.visits,
      loadStatus: loadStatus ?? this.loadStatus,
      submissionStatus: submissionStatus ?? this.submissionStatus,
      errorMessage:
          clearErrorMessage ? null : errorMessage ?? this.errorMessage,
      validationMessage:
          clearValidationMessage
              ? null
              : validationMessage ?? this.validationMessage,
      connectivityMode: connectivityMode ?? this.connectivityMode,
      isOnline: isOnline ?? this.isOnline,
    );
  }
}
