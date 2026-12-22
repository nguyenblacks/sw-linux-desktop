import 'package:flutter/material.dart';

import 'panel_preview.dart';

class WaypanelApp extends StatelessWidget {
  const WaypanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Waypanel',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF80CBC4),
          brightness: Brightness.dark,
        ).copyWith(
          secondary: const Color(0xFF80CBC4),
          tertiary: const Color(0xFF90CAF9),
        ),
        useMaterial3: true,
      ),
      home: const PanelPreview(),
    );
  }
}
