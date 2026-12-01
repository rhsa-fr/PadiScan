import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/diagnosis_result.dart';
import '../models/recommendation.dart';
import 'offline_recommendations.dart';

class RecommendationException implements Exception {
  final String message;
  final bool retryable;

  const RecommendationException(this.message, {this.retryable = true});

  @override
  String toString() => message;
}

class RecommendationService {
  const RecommendationService._();

  static const Duration _timeout = Duration(seconds: 60);

  /// Meminta rencana penanganan dari Edge Function, yang meneruskan
  /// permintaan ke provider LLM. API key provider tidak pernah ada di app.
  static Future<Recommendation> fetch(DiagnosisResult result) async {
    late final http.Response response;
    try {
      response = await http
          .post(
            AppConfig.recommendEndpoint,
            headers: {
              'Content-Type': 'application/json',
              'apikey': AppConfig.supabaseAnonKey,
              'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
            },
            body: jsonEncode({
              'disease': result.predictedClass,
              'confidence': result.confidence,
              'severityScore': result.severityScore,
              'severityLabel': result.severityLabel,
              'lesionRatio': result.lesionRatio,
              'qualityPassed': result.qualityPassed,
              'isLeaf': result.isLeaf,
              'isSimulated': result.isSimulated,
              'plotName': result.plotName,
            }),
          )
          .timeout(_timeout);
    } on TimeoutException {
      // Model lambat bukan gangguan jaringan, jadi pesannya dibedakan.
      throw const RecommendationException('AI terlalu lama menjawab. Coba lagi.');
    } on Exception {
      throw const RecommendationException(
        'Tidak dapat terhubung ke layanan AI. Periksa koneksi internet, '
        'lalu coba lagi.',
      );
    }

    Map<String, dynamic> body = const {};
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      // Respons non-JSON ditangani lewat kode status di bawah.
    }

    if (response.statusCode == 200) {
      final raw = body['recommendation'];
      if (raw is Map<String, dynamic>) {
        try {
          return Recommendation.fromJson({
            ...raw,
            'source': body['source'] ?? 'llm',
            'model': body['model'],
            'generatedAt': body['generatedAt'],
          });
        } on FormatException {
          throw const RecommendationException(
            'Layanan AI mengirim hasil yang tidak lengkap. Coba susun ulang.',
          );
        }
      }
      throw const RecommendationException(
        'Layanan AI mengirim hasil yang tidak lengkap. Coba susun ulang.',
      );
    }

    if (response.statusCode == 503) {
      throw const RecommendationException(
        'Fitur AI belum aktif di server. Hubungi admin untuk melengkapi '
        'konfigurasi layanan AI.',
        retryable: false,
      );
    }

    if (response.statusCode == 502) {
      throw const RecommendationException(
        'AI sedang tidak dapat dihubungi. Coba lagi beberapa saat.',
      );
    }

    throw RecommendationException(
      'Layanan AI menolak permintaan (${response.statusCode}). Coba lagi.',
      retryable: response.statusCode >= 500,
    );
  }

  /// Panduan dasar yang tidak memerlukan jaringan.
  static Recommendation offline(DiagnosisResult result) =>
      OfflineRecommendations.forResult(result);
}
