import 'package:flutter/material.dart';

import 'features/health_check/health_check_screen.dart';

void main() {
  runApp(const OutilsPretApp());
}

class OutilsPretApp extends StatelessWidget {
  const OutilsPretApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OutilsPrêt',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HealthCheckScreen(),
    );
  }
}
