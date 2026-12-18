import '../models/visit.dart';

class NetworkException implements Exception {
  const NetworkException(this.message);

  final String message;

  @override
  String toString() => 'NetworkException: $message';
}

abstract interface class SyncService {
  Future<void> syncVisit(Visit visit);
}
