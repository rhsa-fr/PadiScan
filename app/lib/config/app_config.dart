/// Konfigurasi runtime aplikasi.
///
/// Nilai default aman untuk dipublikasikan (URL proyek dan publishable key).
/// Bisa ditimpa saat build tanpa mengubah kode:
///
/// ```
/// flutter build web --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
/// ```
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://sqkypjmhisqnqzfjxksq.supabase.co',
  );

  /// Publishable key memang dirancang untuk dikirim dari klien.
  /// Jangan pernah menaruh service role key atau API key LLM di sini.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_pECHZtf6uBswhJDUfOLPZw_KyErTjOj',
  );

  static const String recommendFunction = 'recommend';

  static Uri get recommendEndpoint =>
      Uri.parse('$supabaseUrl/functions/v1/$recommendFunction');
}
