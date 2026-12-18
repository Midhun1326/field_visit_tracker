import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/visit.dart';
import '../data/services/fake_sync_service.dart';
import '../features/visits/cubit/visits_cubit.dart';
import '../features/visits/cubit/visits_state.dart';
import 'visit_widgets.dart';

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.fakeSyncService});

  final FakeSyncService fakeSyncService;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _shopNameController = TextEditingController();
  final _noteController = TextEditingController();
  VisitOutcome? _outcome;
  bool _poppedAfterSuccess = false;
  bool _submissionReset = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_submissionReset) {
      _submissionReset = true;
      context.read<VisitsCubit>().resetSubmissionStatus();
    }
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log Visit')),
      body: BlocConsumer<VisitsCubit, VisitsState>(
        listener: (context, state) {
          if (state.submissionStatus == VisitSubmissionStatus.success &&
              !_poppedAfterSuccess) {
            _poppedAfterSuccess = true;
            Navigator.of(context).pop();
          }
        },
        builder: (context, state) {
          final isSubmitting =
              state.submissionStatus == VisitSubmissionStatus.submitting;
          final isOffline = !state.isOnline;

          return SafeArea(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isOffline) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4DB),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE8C76A)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.cloud_off,
                            size: 20,
                            color: Color(0xFF8A6508),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Offline mode is enabled. This visit will save locally and remain available for retry.',
                              style: TextStyle(color: Color(0xFF664D14)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE3E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 20,
                          color: Color(0xFF68758A),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Visit time: ${formatVisitTime(DateTime.now())}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _shopNameController,
                    textInputAction: TextInputAction.next,
                    enabled: !isSubmitting,
                    decoration: const InputDecoration(
                      labelText: 'Shop name',
                      hintText: 'Enter the shop name',
                    ),
                  ),
                  if (state.validationMessage == 'Shop name is required.') ...[
                    const SizedBox(height: 8),
                    Text(
                      state.validationMessage!,
                      style: const TextStyle(color: Color(0xFFC83C42)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  DropdownButtonFormField<VisitOutcome>(
                    value: _outcome,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Visit outcome',
                    ),
                    items:
                        VisitOutcome.values
                            .map(
                              (outcome) => DropdownMenuItem<VisitOutcome>(
                                value: outcome,
                                child: Text(visitOutcomeLabel(outcome)),
                              ),
                            )
                            .toList(),
                    onChanged:
                        isSubmitting
                            ? null
                            : (value) => setState(() => _outcome = value),
                  ),
                  if (state.validationMessage == 'Choose a visit outcome.') ...[
                    const SizedBox(height: 8),
                    Text(
                      state.validationMessage!,
                      style: const TextStyle(color: Color(0xFFC83C42)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _noteController,
                    enabled: !isSubmitting,
                    minLines: 3,
                    maxLines: 5,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      state.errorMessage!,
                      style: const TextStyle(color: Color(0xFFC83C42)),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed:
                          isSubmitting
                              ? null
                              : () {
                                context.read<VisitsCubit>().submitVisit(
                                  shopName: _shopNameController.text,
                                  outcome: _outcome,
                                  note: _noteController.text,
                                );
                              },
                      child:
                          isSubmitting
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Text('Save Visit'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
