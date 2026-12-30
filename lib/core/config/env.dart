/// Compile-time environment values, injected with
/// `--dart-define-from-file=env/local.ios.json` (or `env/local.android.json`).
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Throws a [StateError] if any required value is missing.
  static void validate() {
    final missing = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Missing environment value(s): ${missing.join(', ')}. '
        'Run with --dart-define-from-file=env/local.ios.json '
        '(or env/local.android.json); see env/example.json.',
      );
    }
  }
}
