import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_visit_tracker/data/database/app_database.dart';
import 'package:field_visit_tracker/data/models/visit.dart';
import 'package:field_visit_tracker/data/repositories/visit_repository.dart';
import 'package:field_visit_tracker/data/services/fake_sync_service.dart';
import 'package:field_visit_tracker/data/services/sync_coordinator.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_cubit.dart';
import 'package:field_visit_tracker/features/visits/cubit/visits_state.dart';
import 'package:field_visit_tracker/screens/log_visit_screen.dart';
import 'package:field_visit_tracker/screens/todays_visits_screen.dart';
import 'package:field_visit_tracker/screens/visit_widgets.dart';

class WidgetTestRepository extends VisitRepository {
  WidgetTestRepository() : super(AppDatabase());

  final Map<String, Visit> visits = {};
  Duration saveDelay = Duration.zero;

  @override
  Future<void> saveVisit(Visit visit) async {
    await Future<void>.delayed(saveDelay);
    visits[visit.id] = visit;
  }

  @override
  Future<Visit?> getVisit(String id) async => visits[id];

  @override
  Future<List<Visit>> getTodaysVisits([DateTime? now]) async {
    final localNow = now ?? DateTime.now();
    final start = DateTime(localNow.year, localNow.month, localNow.day);
    final end = start.add(const Duration(days: 1));
    return visits.values
        .where(
          (visit) =>
              !visit.visitedAt.isBefore(start) && visit.visitedAt.isBefore(end),
        )
        .toList();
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

Future<VisitsCubit> pumpDashboard(
  WidgetTester tester, {
  required WidgetTestRepository repository,
  required FakeSyncService syncService,
}) async {
  final coordinator = SyncCoordinator(repository, syncService);
  final cubit = VisitsCubit(repository, coordinator);
  await cubit.initialize();

  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<VisitsCubit>.value(
        value: cubit,
        child: TodaysVisitsScreen(fakeSyncService: syncService),
      ),
    ),
  );
  await tester.pump();
  return cubit;
}

Visit testVisit({
  required String shopName,
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  return Visit.create(
    shopName: shopName,
    outcome: VisitOutcome.successful,
    visitedAt: DateTime.now(),
  ).copyWith(syncStatus: syncStatus);
}

void main() {
  testWidgets('empty dashboard is rendered', (tester) async {
    final repository = WidgetTestRepository();
    final syncService = FakeSyncService();
    final cubit = await pumpDashboard(
      tester,
      repository: repository,
      syncService: syncService,
    );

    expect(find.text('No visits today'), findsOneWidget);
    expect(find.text('Log Visit'), findsWidgets);

    await cubit.close();
  });

  testWidgets('visit list renders shop, outcome, and status', (tester) async {
    final repository = WidgetTestRepository();
    await repository.saveVisit(testVisit(shopName: 'Central Pharmacy'));
    final syncService = FakeSyncService();
    final cubit = await pumpDashboard(
      tester,
      repository: repository,
      syncService: syncService,
    );

    expect(find.text('Central Pharmacy'), findsOneWidget);
    expect(find.text('Successful'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('form validation requires shop name and outcome', (tester) async {
    final repository = WidgetTestRepository();
    final syncService = FakeSyncService();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<VisitsCubit>.value(
          value: cubit,
          child: LogVisitScreen(fakeSyncService: syncService),
        ),
      ),
    );

    await tester.tap(find.text('Save Visit'));
    await tester.pump();

    expect(find.text('Shop name is required.'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('successful form submission saves locally and navigates back', (
    tester,
  ) async {
    final repository = WidgetTestRepository();
    final syncService = FakeSyncService();
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(repository, coordinator);

    await tester.pumpWidget(
      BlocProvider<VisitsCubit>.value(
        value: cubit,
        child: MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed:
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder:
                                (_) => LogVisitScreen(
                                  fakeSyncService: syncService,
                                ),
                          ),
                        ),
                    child: const Text('Open form'),
                  ),
                ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'North Market');

    await tester.tap(find.byType(DropdownButtonFormField<VisitOutcome>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Interested').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Visit'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(repository.visits.values.single.shopName, 'North Market');
    expect(find.text('Open form'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('offline submission retains a failed visit', (tester) async {
    final repository = WidgetTestRepository();
    final syncService = FakeSyncService(isOffline: true);
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
    );

    await tester.pumpWidget(
      BlocProvider<VisitsCubit>.value(
        value: cubit,
        child: MaterialApp(home: LogVisitScreen(fakeSyncService: syncService)),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'Offline Market');
    await tester.tap(find.byType(DropdownButtonFormField<VisitOutcome>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Successful').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Visit'));
    await tester.pumpAndSettle();

    expect(repository.visits, hasLength(1));
    expect(repository.visits.values.single.syncStatus, SyncStatus.failed);

    await cubit.close();
  });

  testWidgets('failed visit exposes retry and can become synced', (
    tester,
  ) async {
    final repository = WidgetTestRepository();
    final syncService = FakeSyncService(isOffline: true);
    final visit = testVisit(
      shopName: 'Retry Shop',
      syncStatus: SyncStatus.failed,
    );
    await repository.saveVisit(visit);
    final coordinator = SyncCoordinator(repository, syncService);
    final cubit = VisitsCubit(repository, coordinator);
    cubit.emit(
      VisitsState(visits: [visit], loadStatus: VisitsLoadStatus.success),
    );

    var retryTapped = false;
    await tester.pumpWidget(
      BlocProvider<VisitsCubit>.value(
        value: cubit,
        child: MaterialApp(
          home: Scaffold(
            body: VisitCard(
              visit: visit,
              onRetry: () {
                retryTapped = true;
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Retry sync'), findsOneWidget);

    syncService.isOffline = false;
    await tester.tap(find.text('Retry sync'));
    await tester.pump();
    expect(retryTapped, isTrue);

    await cubit.retryVisit(visit.id);
    expect(repository.visits[visit.id]!.syncStatus, SyncStatus.synced);

    await cubit.close();
  });

  testWidgets('submission button shows progress and disables duplicate taps', (
    tester,
  ) async {
    final repository = WidgetTestRepository();
    repository.saveDelay = const Duration(milliseconds: 200);
    final syncService = FakeSyncService();
    final cubit = VisitsCubit(
      repository,
      SyncCoordinator(repository, syncService),
    );

    await tester.pumpWidget(
      BlocProvider<VisitsCubit>.value(
        value: cubit,
        child: MaterialApp(home: LogVisitScreen(fakeSyncService: syncService)),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'Loading Shop');
    await tester.tap(find.byType(DropdownButtonFormField<VisitOutcome>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Successful').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Visit'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsWidgets);
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(milliseconds: 250));

    expect(repository.visits, hasLength(1));

    await cubit.close();
  });
}
