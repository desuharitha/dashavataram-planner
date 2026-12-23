import 'package:flutter/material.dart';
import 'data.dart';
import 'pages.dart';
import 'style.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Planner.load();
  await Store.load();
  runApp(const PlannerApp());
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
        home: const HomePage(),
      );
}
