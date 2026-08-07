import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.isConfigured) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );
  runApp(const SalimosApp());
}

/// Se muestra si la app corre sin SUPABASE_URL/SUPABASE_ANON_KEY, en vez de
/// fallar en silencio dentro de Supabase.initialize. Ver README para cómo
/// pasar las credenciales con --dart-define-from-file.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Color(0xFF120F1C),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Faltan las credenciales de Supabase.\n\n'
              'Corré la app con:\n'
              'flutter run --dart-define-from-file=env.json\n\n'
              '(ver README.md)',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFF1EEFA), fontSize: 14),
            ),
          ),
        ),
      ),
    );
  }
}
