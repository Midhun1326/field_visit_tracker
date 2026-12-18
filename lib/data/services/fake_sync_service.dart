import '../models/visit.dart';
import 'sync_service.dart';

class FakeSyncService implements SyncService {
  FakeSyncService({this.isOffline = false, this.delay = Duration.zero});

  bool isOffline;
  Duration delay;
  int requestCount = 0;

  @override
  Future<void> syncVisit(Visit visit) async {
    requestCount++;

    if (delay != Duration.zero) {
      await Future<void>.delayed(delay);
    }

    if (isOffline) {
      throw const NetworkException('The device is offline');
    }
  }
}
