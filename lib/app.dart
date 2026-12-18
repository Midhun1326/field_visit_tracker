import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'data/database/app_database.dart';
import 'data/services/fake_sync_service.dart';
import 'features/visits/cubit/visits_cubit.dart';
import 'screens/todays_visits_screen.dart';

class FieldVisitApp extends StatefulWidget {
  const FieldVisitApp({
    super.key,
    required this.cubit,
    required this.database,
    required this.fakeSyncService,
  });

  final VisitsCubit cubit;
  final AppDatabase database;
  final FakeSyncService fakeSyncService;

  @override
  State<FieldVisitApp> createState() => _FieldVisitAppState();
}

class _FieldVisitAppState extends State<FieldVisitApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.cubit.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.cubit.recheckConnectivity();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.cubit.close());
    unawaited(widget.database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<VisitsCubit>.value(
      value: widget.cubit,
      child: MaterialApp(
        title: 'Field Visit Tracker',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF183C66),
            brightness: Brightness.light,
          ).copyWith(primary: const Color(0xFF183C66), surface: Colors.white),
          scaffoldBackgroundColor: const Color(0xFFF6F8FC),
          cardTheme: const CardThemeData(
            color: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
              side: BorderSide(color: Color(0xFFE3E8F0)),
            ),
          ),
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Color(0xFF183C66),
            surfaceTintColor: Colors.white,
            elevation: 0,
          ),
        ),
        home: TodaysVisitsScreen(fakeSyncService: widget.fakeSyncService),
      ),
    );
  }
}
