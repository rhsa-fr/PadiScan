/// Konfigurasi runtime aplikasi.
///
/// Endpoint bisa ditimpa saat build tanpa mengubah kode:
///
/// ```
/// flutter build web --dart-define=RECOMMEND_URL=...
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
}
