/// Credenciales de Supabase, inyectadas en tiempo de compilación.
///
/// Uso: `flutter run --dart-define-from-file=env.json` con un archivo
/// (no versionado) que tenga SUPABASE_URL y SUPABASE_ANON_KEY. Ver README.
class Env {
  Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
