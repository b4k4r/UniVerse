/// Build-time configuration, injected with
/// `flutter run --dart-define-from-file=env/<name>.json` (see docs/SETUP.md).
/// Only public client values belong here — never the service_role key.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Where Supabase auth emails (confirm sign-up, reset password) send the
  /// student back to. Registered as an Android deep link in AndroidManifest.xml
  /// and allow-listed under Auth → URL Configuration → Redirect URLs.
  static const authRedirect = 'com.universeapp.student://auth-callback';

  static bool get configured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
