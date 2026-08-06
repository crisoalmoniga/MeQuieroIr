import 'package:flutter/material.dart';

import 'screens/salimos_home.dart';
import 'theme/colors.dart';

class SalimosApp extends StatelessWidget {
  const SalimosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Me quiero ir',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.violet,
          brightness: Brightness.dark,
          surface: AppColors.surface,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: AppColors.magenta,
          selectionColor: AppColors.magenta,
        ),
      ),
      home: const SalimosHome(),
    );
  }
}
