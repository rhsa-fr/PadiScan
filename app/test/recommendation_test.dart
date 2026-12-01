import 'package:flutter_test/flutter_test.dart';

import 'package:app/models/recommendation.dart';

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
}
