import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:app/models/diagnosis_result.dart';
import 'package:app/models/recommendation.dart';
import 'package:app/services/offline_recommendations.dart';
import 'package:app/services/recommendation_service.dart';

DiagnosisResult _hasilUji() => DiagnosisResult(
  id: 'uji-1',
  imagePath: 'daun.jpg',
  predictedClass: 'Blas Daun',
  confidence: 0.91,
  severityScore: 2,
  lesionRatio: 0.18,
  qualityPassed: true,
  blurScore: 12,
  brightness: 0.5,
  leafAreaRatio: 0.4,
  timestamp: DateTime.utc(2026, 1, 1),
);

void main() {
  test('Recommendation.fromJson menolak payload kosong', () {
    expect(
      () => Recommendation.fromJson(const <String, dynamic>{}),
      throwsFormatException,
    );
  });

  test('Recommendation.fromJson menerima payload minimal tanpa jendela waktu',
      () {
    final rec = Recommendation.fromJson(const <String, dynamic>{
      'headline': 'Blas daun terdeteksi',
      'summary': 'Bercak belah ketupat pada daun perlu ditangani minggu ini.',
      'riskLevel': 'sedang',
      'immediateActions': [
        'Hentikan pupuk urea untuk sementara.',
        'Tandai titik serangan pada petak.',
      ],
      'treatment': [
        {
          'type': 'kultur',
          'title': 'Kurangi nitrogen',
          'detail': 'Hentikan urea sampai bercak berhenti meluas.',
        },
      ],
    });

    expect(rec.headline, 'Blas daun terdeteksi');
    expect(rec.immediateActions, hasLength(2));
    expect(rec.treatment, hasLength(1));
    expect(rec.actionWindow, isNull);
    expect(rec.whenToEscalate, isNull);
  });

  test('RiskLevel.parse jatuh ke sedang untuk nilai tak dikenal', () {
    expect(RiskLevel.parse('Tinggi (berat)'), RiskLevel.sedang);
  });

  test('panduan offline tidak pernah tampil sebagai hasil AI', () {
    final rec = OfflineRecommendations.forResult(_hasilUji());
    expect(rec.source, 'offline');
    expect(rec.isFromLlm, isFalse);
  });

  group('RecommendationService.fetch', () {
    test('gangguan jaringan menghasilkan panduan offline, bukan galat', () async {
      final rec = await RecommendationService.fetch(
        _hasilUji(),
        client: MockClient(
          (_) async => throw http.ClientException('DNS mati'),
        ),
      );

      expect(rec.source, 'offline');
      expect(rec.isFromLlm, isFalse);
      expect(rec.immediateActions.length, greaterThanOrEqualTo(2));
    });

    test('respons 5xx menghasilkan panduan offline', () async {
      final rec = await RecommendationService.fetch(
        _hasilUji(),
        client: MockClient((_) async => http.Response('upstream mati', 503)),
      );

      expect(rec.source, 'offline');
    });

    test('respons 4xx tetap galat', () async {
      await expectLater(
        RecommendationService.fetch(
          _hasilUji(),
          client: MockClient((_) async => http.Response('ditolak', 400)),
        ),
        throwsA(isA<RecommendationException>()),
      );
    });

    test('timeout tetap galat dengan pesan tersendiri', () async {
      await expectLater(
        RecommendationService.fetch(
          _hasilUji(),
          client: MockClient((_) async => throw TimeoutException('lambat')),
        ),
        throwsA(
          isA<RecommendationException>().having(
            (e) => e.message,
            'message',
            contains('terlalu lama'),
          ),
        ),
      );
    });
  });
}
