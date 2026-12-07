/// Konfigurasi runtime aplikasi.
///
/// Nilai bisa ditimpa saat build tanpa mengubah kode:
///
/// ```
/// flutter build web --dart-define=RECOMMEND_URL=...
/// flutter build apk --dart-define=SUPABASE_URL=... \
///   --dart-define=SUPABASE_ANON_KEY=sb_publishable_...
/// ```
class AppConfig {
  const AppConfig._();

  /// Layanan rekomendasi AI (Vercel). Tanpa auth header, jadi tidak ada
  /// kunci apa pun di aplikasi. Bisa diarahkan ke server lokal saat
  /// pengembangan lewat `--dart-define=RECOMMEND_URL=...`.
  static const String recommendUrl = String.fromEnvironment(
    'RECOMMEND_URL',
    defaultValue: 'https://padiscan-ai.vercel.app/api/recommend',
  );

  static Uri get recommendEndpoint => Uri.parse(recommendUrl);

  /// Backend Supabase. Publishable key memang aman untuk publik; service
  /// role key tidak boleh pernah masuk aplikasi.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jfqxhwjrhqotomytrkjg.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_xtv04Wf1jYQ3GSjB3quLPw_uentdM43',
  );

  /// Web Client ID dari Google Cloud. Dipakai sebagai `serverClientId` agar
  /// ID token Android beraudiens ke client yang dikenal Supabase.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '266539610236-71462v7inbsqoio1ku588iec3nmgpekj.apps.googleusercontent.com',
  );

  static const String bucket = 'diagnoses';
}
