/// Compile-time switches for features that exist in the UI but are not
/// ready to ship.
class AppFeatures {
  AppFeatures._();

  /// Google / Microsoft / Apple sign-in. The providers are disabled in
  /// `supabase/config.toml` and the buttons do nothing yet, so the row and
  /// its "Or sign in with" label are hidden.
  static const bool socialLogin = false;
}
