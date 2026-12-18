import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/services/fake_sync_service.dart';
import '../features/visits/cubit/visits_cubit.dart';
import '../features/visits/cubit/visits_state.dart';
import 'log_visit_screen.dart';
import 'visit_widgets.dart';

class TodaysVisitsScreen extends StatefulWidget {
  const TodaysVisitsScreen({super.key, required this.fakeSyncService});

  final FakeSyncService fakeSyncService;

  @override
  State<TodaysVisitsScreen> createState() => _TodaysVisitsScreenState();
}

class _TodaysVisitsScreenState extends State<TodaysVisitsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Field Visit Tracker',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh visits',
            onPressed: () => context.read<VisitsCubit>().refreshTodaysVisits(),
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder:
                  (_) =>
                      LogVisitScreen(fakeSyncService: widget.fakeSyncService),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Log Visit'),
      ),
      body: SafeArea(
        child: BlocBuilder<VisitsCubit, VisitsState>(
          builder: (context, state) {
            return RefreshIndicator(
              onRefresh: context.read<VisitsCubit>().refreshTodaysVisits,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverList.list(
                      children: [
                        Text(
                          formatDate(DateTime.now()),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: const Color(0xFF68758A)),
                        ),
                        const SizedBox(height: 12),
                        const _ConnectivityControl(),
                        const SizedBox(height: 12),
                        _SummaryCard(state: state),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                  if (state.loadStatus == VisitsLoadStatus.loading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (state.loadStatus == VisitsLoadStatus.failure)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _ErrorState(message: state.errorMessage),
                    )
                  else if (state.visits.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyState(
                        onLogVisit: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => LogVisitScreen(
                                    fakeSyncService: widget.fakeSyncService,
                                  ),
                            ),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      sliver: SliverList.separated(
                        itemCount: state.visits.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final visit = state.visits[index];
                          return VisitCard(
                            visit: visit,
                            onRetry:
                                visit.syncStatus.name == 'failed'
                                    ? () => context
                                        .read<VisitsCubit>()
                                        .retryVisit(visit.id)
                                    : () {},
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConnectivityControl extends StatelessWidget {
  const _ConnectivityControl();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VisitsCubit, VisitsState>(
      builder: (context, state) {
        final color =
            state.isOnline ? const Color(0xFF238A57) : const Color(0xFFC83C42);
        final modeLabel = switch (state.connectivityMode) {
          ConnectivityMode.auto => 'Auto',
          ConnectivityMode.online => 'Online override',
          ConnectivityMode.offline => 'Offline override',
        };

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE3E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Device availability: ${state.isOnline ? 'Online' : 'Offline'}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    modeLabel,
                    style: const TextStyle(
                      color: Color(0xFF68758A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<ConnectivityMode>(
                segments: const [
                  ButtonSegment(
                    value: ConnectivityMode.auto,
                    label: Text('Auto'),
                  ),
                  ButtonSegment(
                    value: ConnectivityMode.online,
                    label: Text('Online'),
                  ),
                  ButtonSegment(
                    value: ConnectivityMode.offline,
                    label: Text('Offline'),
                  ),
                ],
                selected: {state.connectivityMode},
                onSelectionChanged: (selection) {
                  context.read<VisitsCubit>().setConnectivityMode(
                    selection.first,
                  );
                },
              ),
              const SizedBox(height: 4),
              const Text(
                'Online and Offline are testing overrides.',
                style: TextStyle(color: Color(0xFF68758A), fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.state});

  final VisitsState state;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${state.visits.length}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: const Color(0xFF183C66),
                fontWeight: FontWeight.w800,
              ),
            ),
            const Text('Total visits today'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _CountLabel(
                  label: 'Synced',
                  count: state.syncedCount,
                  color: const Color(0xFF238A57),
                ),
                _CountLabel(
                  label: 'Pending',
                  count: state.pendingCount,
                  color: const Color(0xFFC27A08),
                ),
                _CountLabel(
                  label: 'Syncing',
                  count: state.syncingCount,
                  color: const Color(0xFF2878C7),
                ),
                _CountLabel(
                  label: 'Failed',
                  count: state.failedCount,
                  color: const Color(0xFFC83C42),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountLabel extends StatelessWidget {
  const _CountLabel({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$count $label',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onLogVisit});

  final VoidCallback onLogVisit;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 48,
              color: Color(0xFF68758A),
            ),
            const SizedBox(height: 12),
            const Text(
              'No visits today',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Log your first field visit to get started.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onLogVisit,
              icon: const Icon(Icons.add),
              label: const Text('Log Visit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44, color: Color(0xFFC83C42)),
            const SizedBox(height: 12),
            Text(
              message ?? 'Could not load visits.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
