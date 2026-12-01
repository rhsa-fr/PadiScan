import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Implementasi klasifikasi untuk Flutter Web.
///
/// Model `tflite_flutter` bergantung pada `dart:ffi`, sehingga tidak dapat
/// dijalankan di browser. Pada mode web, kelas penyakit diestimasi dari fitur
/// morfologi hasil pipeline visi komputer (rasio lesi & skor keparahan) agar
/// seluruh alur demo tetap dapat dijelajahi. Hasil selalu ditandai
/// `is_simulated: true` supaya UI memberi tahu pengguna bahwa ini bukan
/// inferensi CNN MobileNetV2.
class ClassifierService {
  static const List<String> classNames = [
    'Hawar Daun Bakteri (Kresek)',
    'Bercak Cokelat Daun',
    'Padi Sehat (Bebas Penyakit)',
    'Blas Daun (Penyakit Blas)',
    'Hawar Daun Bergaris (Scald)',
    'Busuk Pelepah Daun',
  ];

  static const List<String> rawClassNames = [
    'Bacterial Leaf Blight',
    'Brown Spot',
    'Healthy',
    'Leaf Blast',
    'Leaf Scald',
    'Sheath Blight',
  ];

  static const int inputSize = 224;

  bool _isReady = false;

  bool get isReady => _isReady;

  Future<void> loadModel() async {
    _isReady = true;
    debugPrint(
      'ClassifierService (web): mode demo aktif — TFLite tidak tersedia di browser.',
    );
  }

  /// Estimasi kelas dari fitur CV. Bukan inferensi model.
  Future<Map<String, dynamic>> predict(
    dynamic imageInput, {
    double cvLesionRatio = 0.0,
    int cvSeverityScore = 0,
  }) async {
    if (!_isReady) {
      await loadModel();
    }

    // Pastikan input tetap tervalidasi sebagai citra yang bisa dibaca.
    if (imageInput is img.Image && imageInput.width == 0) {
      throw Exception('Gagal mendekode gambar untuk klasifikasi.');
    }

    final probabilities = _estimateProbabilities(
      lesionRatio: cvLesionRatio,
      severityScore: cvSeverityScore,
    );

    int maxIdx = 0;
    double maxConf = probabilities[0];
    for (int i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > maxConf) {
        maxConf = probabilities[i];
        maxIdx = i;
      }
    }

    return {
      'predicted_class': classNames[maxIdx],
      'raw_class': rawClassNames[maxIdx],
      'confidence': maxConf,
      'probabilities': probabilities,
      'is_simulated': true,
    };
  }

  void dispose() {
    _isReady = false;
  }

  /// Pemetaan deterministik rasio lesi -> distribusi probabilitas kelas.
  /// Sengaja transparan dan hanya dipakai pada build web.
  List<double> _estimateProbabilities({
    required double lesionRatio,
    required int severityScore,
  }) {
    double healthy;
    double brownSpot;
    double bacterialBlight;
    double leafBlast;
    double leafScald;
    double sheathBlight;

    switch (severityScore.clamp(0, 4)) {
      case 0:
        healthy = 0.86;
        brownSpot = 0.06;
        leafBlast = 0.04;
        bacterialBlight = 0.02;
        leafScald = 0.01;
        sheathBlight = 0.01;
        break;
      case 1:
        brownSpot = 0.52;
        healthy = 0.20;
        leafBlast = 0.16;
        bacterialBlight = 0.06;
        leafScald = 0.04;
        sheathBlight = 0.02;
        break;
      case 2:
        leafBlast = 0.42;
        brownSpot = 0.31;
        bacterialBlight = 0.15;
        healthy = 0.06;
        leafScald = 0.04;
        sheathBlight = 0.02;
        break;
      case 3:
        bacterialBlight = 0.40;
        leafBlast = 0.33;
        brownSpot = 0.18;
        leafScald = 0.05;
        healthy = 0.02;
        sheathBlight = 0.02;
        break;
      default:
        bacterialBlight = 0.46;
        leafBlast = 0.32;
        brownSpot = 0.14;
        leafScald = 0.05;
        sheathBlight = 0.02;
        healthy = 0.01;
    }

    // Lesi yang sangat luas memperkuat indikasi hawar bakteri (kresek).
    final extra = (lesionRatio - 0.30).clamp(0.0, 0.40);
    bacterialBlight += extra * 0.25;
    healthy = (healthy - extra * 0.10).clamp(0.01, 1.0);

    final values = [
      bacterialBlight,
      brownSpot,
      healthy,
      leafBlast,
      leafScald,
      sheathBlight,
    ];
    final total = values.fold<double>(0.0, (sum, value) => sum + value);
    return values.map((value) => value / total).toList(growable: false);
  }
}
