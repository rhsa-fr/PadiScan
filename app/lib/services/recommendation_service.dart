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

  /// Meminta rencana penanganan dari layanan AI, yang meneruskan
  /// permintaan ke provider LLM. API key provider tidak pernah ada di app.
  ///
  /// Server AI bisa hilang sementara (DNS mati, 5xx), sedangkan panduan dasar
  /// selalu ada di perangkat: kegagalan seperti itu menghasilkan panduan
  /// offline, bukan galat yang menghalangi pengguna.
  ///
  /// [client] hanya diisi oleh pengujian.
  static Future<Recommendation> fetch(
    DiagnosisResult result, {
    http.Client? client,
  }) async {
    late final http.Response response;
    try {
      response = await _post(
        client,
        AppConfig.recommendEndpoint,
        headers: {'Content-Type': 'application/json'},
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
      ).timeout(_timeout);
    } on TimeoutException {
      // Model lambat bukan gangguan jaringan, jadi pesannya dibedakan.
      throw const RecommendationException('AI terlalu lama menjawab. Coba lagi.');
    } on Exception {
      // SocketException, ClientException, DNS atau handshake gagal: panduan
      // offline lebih berguna daripada panel galat.
      return offline(result);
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

    if (response.statusCode >= 500) {
      // 502/503 dan sekitarnya: server AI sedang bermasalah, bukan
      // permintaannya. Pakai panduan offline alih-alih menampilkan galat.
      return offline(result);
    }

    throw RecommendationException(
      'Layanan AI menolak permintaan (${response.statusCode}). Coba lagi.',
      retryable: false,
    );
  }

  /// POST lewat [client] saat diuji, atau klien sekali pakai seperti biasa.
  static Future<http.Response> _post(
    http.Client? client,
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) => client == null
      ? http.post(url, headers: headers, body: body)
      : client.post(url, headers: headers, body: body);

  /// Panduan dasar yang tidak memerlukan jaringan.
  static Recommendation offline(DiagnosisResult result) =>
      OfflineRecommendations.forResult(result);
}
