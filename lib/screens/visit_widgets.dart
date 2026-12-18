import 'package:flutter/material.dart';

import '../data/models/visit.dart';

String visitOutcomeLabel(VisitOutcome outcome) {
  switch (outcome) {
    case VisitOutcome.successful:
      return 'Successful';
    case VisitOutcome.interested:
      return 'Interested';
    case VisitOutcome.notInterested:
      return 'Not interested';
    case VisitOutcome.closed:
      return 'Shop closed';
  }
}

String formatVisitTime(DateTime dateTime) {
  final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final minute = dateTime.minute.toString().padLeft(2, '0');
  final period = dateTime.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

String formatDate(DateTime dateTime) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${weekdays[dateTime.weekday - 1]}, ${months[dateTime.month - 1]} ${dateTime.day}';
}

class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key, required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      SyncStatus.synced => ('Synced', const Color(0xFF238A57)),
      SyncStatus.pending => ('Pending', const Color(0xFFC27A08)),
      SyncStatus.syncing => ('Syncing', const Color(0xFF2878C7)),
      SyncStatus.failed => ('Failed', const Color(0xFFC83C42)),
    };

    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == SyncStatus.syncing)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                status == SyncStatus.synced
                    ? Icons.check_circle
                    : status == SyncStatus.failed
                    ? Icons.error
                    : Icons.schedule,
                size: 14,
                color: color,
              ),
            ),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit, required this.onRetry});

  final Visit visit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final canRetry = visit.syncStatus == SyncStatus.failed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    visit.shopName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SyncStatusChip(status: visit.syncStatus),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              visitOutcomeLabel(visit.outcome),
              style: const TextStyle(
                color: Color(0xFF183C66),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatVisitTime(visit.visitedAt),
              style: const TextStyle(color: Color(0xFF68758A), fontSize: 13),
            ),
            if (visit.note != null && visit.note!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F8FC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  visit.note!,
                  style: const TextStyle(color: Color(0xFF42526A)),
                ),
              ),
            ],
            if (canRetry) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry sync'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
