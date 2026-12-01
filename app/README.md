# PadiScan — aplikasi Flutter

Diagnosis penyakit daun padi dari foto, dengan segmentasi lesi klasik dan
rekomendasi penanganan yang disusun LLM melalui Supabase Edge Function.

## Menjalankan

### Android

```powershell
flutter pub get
flutter run -d <device-id>
```

Model TFLite berjalan di perangkat. Aplikasi tetap bisa dipakai tanpa internet;
rencana penanganan AI memerlukan koneksi.

### Web

```powershell
flutter build web --release --pwa-strategy=none
python -m http.server 8092 --directory build\web
```

Buka `http://localhost:8092`. Di browser, `tflite_flutter` tidak dapat berjalan
karena memakai FFI. Web memakai `classifier_web.dart` yang memperkirakan kelas
dari fitur CV dan **memberi label simulasi** pada hasil. Diagnosis model penuh
tetap di Android.

Jangan memakai `flutter run -d chrome` untuk demo: debug service Flutter web
kadang menutup koneksi. Gunakan build release + server statis di atas.

## Rencana penanganan AI

Alur: `RecommendationService` → Supabase Edge Function `recommend` → provider
LLM (format OpenAI-compatible) → JSON tervalidasi → layar rekomendasi.

- API key provider hanya ada di Supabase Secrets, tidak pernah di aplikasi.
- Bila function belum dikonfigurasi atau jaringan gagal, layar menawarkan
  **panduan offline** yang diberi label jelas, bukan hasil AI.
- Rencana yang berhasil disimpan di `DiagnosisResult.recommendation` sehingga
  tidak memanggil LLM berulang kali.

Setup lengkap: [`../docs/09_rekomendasi_ai.md`](../docs/09_rekomendasi_ai.md).

## Struktur penting

```
lib/
  config/app_config.dart          URL + publishable key Supabase
  models/diagnosis_result.dart    hasil scan + cache rencana AI
  models/recommendation.dart      skema rencana penanganan
  services/
    classifier_service.dart       pemilih native/web
    classifier_tflite.dart        MobileNetV2 TFLite (Android)
    classifier_web.dart           estimasi CV untuk browser
    cv_pipeline_service.dart      quality gate, ExG, mask, peta lesi
    recommendation_service.dart   panggilan Edge Function + fallback
    offline_recommendations.dart  panduan dasar tanpa jaringan
  screens/                        pemindai, hasil, rekomendasi, riwayat, edukasi
  theme/app_theme.dart            token warna, tipe, dan komponen
  widgets/ui_kit.dart             komponen bersama (kartu, meter, catatan)
supabase/functions/recommend/     Edge Function LLM
tool/ai_stub_server.py            server tiruan untuk uji UI tanpa API key
tool/capture_ui.js                tangkapan layar CDP untuk pemeriksaan visual
```

## Pemeriksaan

```powershell
flutter analyze
flutter test
```

Untuk menguji tampilan rekomendasi tanpa API key:

```powershell
python tool/ai_stub_server.py
flutter build web --release --pwa-strategy=none `
  --dart-define=SUPABASE_URL=http://localhost:8099
```

Build itu **hanya untuk pengujian**. Build yang dipakai demo harus memakai URL
Supabase asli (default di `app_config.dart`).
