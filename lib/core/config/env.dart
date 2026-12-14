/// Configuração do Supabase.
///
/// Usa por padrão a URL e a Publishable Key (pública) do projeto POMQUEST,
/// permitindo rodar com um simples `flutter run` sem precisar criar `env.json`.
/// Pode ser sobrescrita via `--dart-define` ou `--dart-define-from-file=env.json`.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://pqmdirdeiachrlyayipg.supabase.co',
  );

  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_m-audhZ9AijjB6gGwnzyTQ_j1OtwPrt',
  );

  static const authRedirectMobile = 'com.pomquest.pomquest://login-callback';

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
