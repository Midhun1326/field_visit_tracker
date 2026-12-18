import 'dart:math';

enum VisitOutcome { successful, interested, notInterested, closed }

enum SyncStatus { pending, syncing, synced, failed }

String generateVisitId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));

  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int value) => value.toRadixString(16).padLeft(2, '0');

  final value = bytes.map(hex).join();
  return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
}

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.visitedAt,
    this.note,
    this.syncStatus = SyncStatus.pending,
    this.attemptCount = 0,
    this.syncedAt,
  });

  factory Visit.create({
    required String shopName,
    required VisitOutcome outcome,
    required DateTime visitedAt,
    String? note,
  }) {
    return Visit(
      id: generateVisitId(),
      shopName: shopName.trim(),
      outcome: outcome,
      visitedAt: visitedAt,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
    );
  }

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final DateTime visitedAt;
  final String? note;
  final SyncStatus syncStatus;
  final int attemptCount;
  final DateTime? syncedAt;

  Visit copyWith({
    String? shopName,
    VisitOutcome? outcome,
    DateTime? visitedAt,
    String? note,
    SyncStatus? syncStatus,
    int? attemptCount,
    DateTime? syncedAt,
  }) {
    return Visit(
      id: id,
      shopName: shopName ?? this.shopName,
      outcome: outcome ?? this.outcome,
      visitedAt: visitedAt ?? this.visitedAt,
      note: note ?? this.note,
      syncStatus: syncStatus ?? this.syncStatus,
      attemptCount: attemptCount ?? this.attemptCount,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'shop_name': shopName,
      'outcome': outcome.name,
      'visited_at': visitedAt.toIso8601String(),
      'note': note,
      'sync_status': syncStatus.name,
      'attempt_count': attemptCount,
      'synced_at': syncedAt?.toIso8601String(),
    };
  }

  factory Visit.fromMap(Map<String, Object?> map) {
    return Visit(
      id: map['id'] as String,
      shopName: map['shop_name'] as String,
      outcome: VisitOutcome.values.byName(map['outcome'] as String),
      visitedAt: DateTime.parse(map['visited_at'] as String),
      note: map['note'] as String?,
      syncStatus: SyncStatus.values.byName(map['sync_status'] as String),
      attemptCount: map['attempt_count'] as int,
      syncedAt:
          map['synced_at'] == null
              ? null
              : DateTime.parse(map['synced_at'] as String),
    );
  }
}
