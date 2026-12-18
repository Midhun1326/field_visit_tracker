import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/database/app_database.dart';
import 'data/repositories/visit_repository.dart';
import 'data/services/connectivity_service.dart';
import 'data/services/fake_sync_service.dart';
import 'data/services/sync_coordinator.dart';
import 'features/visits/cubit/visits_cubit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final database = AppDatabase();
  final repository = VisitRepository(database);
  final fakeSyncService = FakeSyncService(
    delay: const Duration(milliseconds: 350),
  );
  final connectivityService = DeviceConnectivityService();
  final syncCoordinator = SyncCoordinator(repository, fakeSyncService);
  final visitsCubit = VisitsCubit(
    repository,
    syncCoordinator,
    connectivityService: connectivityService,
    fakeSyncService: fakeSyncService,
  );

  runApp(
    FieldVisitApp(
      cubit: visitsCubit,
      database: database,
      fakeSyncService: fakeSyncService,
    ),
  );
}
