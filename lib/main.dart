import 'dart:async';
import 'package:flutter/material.dart';
import 'data.dart';
import 'pages.dart';
import 'style.dart';
import 'sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Planner.load();
  await Store.load();
  runApp(const PlannerApp());
  // Not awaited: the diary must open even with no connection.
  Sync.instance.start().ignore();
}

class PlannerApp extends StatelessWidget {
  const PlannerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Dashavataram 2027',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme:
              ColorScheme.fromSeed(seedColor: maroon, surface: cream),
          scaffoldBackgroundColor: cream,
        ),
        // Keeps the planner page-shaped on wide browser windows.
        builder: (context, child) => ColoredBox(
          color: const Color(0xFF2B0809),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: child,
            ),
          ),
        ),
        home: const HomePage(),
      );
}
