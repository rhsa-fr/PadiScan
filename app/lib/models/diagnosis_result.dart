import 'recommendation.dart';

class DiagnosisResult {
  final String id;
  final String imagePath;
  final String? overlayImagePath;
  final String? exgImagePath;
  final String? leafMaskImagePath;
  final String predictedClass;
  final double confidence;
  final int severityScore; // 0: Sehat, 1: Ringan, 2: Sedang, 3: Berat, 4: Sangat Berat
  final double lesionRatio; // Persentase 0.0 - 1.0
  final bool qualityPassed;
  final bool isLeaf;
  final double blurScore;
  final double brightness;
  final double leafAreaRatio;
  final String? rejectReason;
  final DateTime timestamp;
  final String plotName;

  /// True bila prediksi berasal dari mode demo web (bukan inferensi TFLite).
  final bool isSimulated;

  /// Rencana penanganan yang tersimpan agar tidak perlu memanggil LLM lagi.
  final Recommendation? recommendation;

  DiagnosisResult({
    required this.id,
    required this.imagePath,
    this.overlayImagePath,
    this.exgImagePath,
    this.leafMaskImagePath,
    required this.predictedClass,
    required this.confidence,
    required this.severityScore,
    required this.lesionRatio,
    required this.qualityPassed,
    this.isLeaf = true,
    required this.blurScore,
    required this.brightness,
    required this.leafAreaRatio,
    this.rejectReason,
    required this.timestamp,
    this.plotName = 'Petak Sawah Utama',
    this.isSimulated = false,
    this.recommendation,
  });

  bool get isHealthy {
    final d = predictedClass.toLowerCase();
    return d.contains('sehat') || d.contains('healthy');
  }

  String get severityLabel {
    switch (severityScore) {
      case 0:
        return 'Tingkat 0 (Sehat)';
      case 1:
        return 'Tingkat 1 (Ringan)';
      case 2:
        return 'Tingkat 2 (Sedang)';
      case 3:
        return 'Tingkat 3 (Berat)';
      case 4:
        return 'Tingkat 4 (Sangat Berat)';
      default:
        return 'Tingkat $severityScore';
    }
  }

  String get shortSeverityLabel {
    switch (severityScore) {
      case 0:
        return 'Sehat';
      case 1:
        return 'Ringan';
      case 2:
        return 'Sedang';
      case 3:
        return 'Berat';
      case 4:
        return 'Sangat berat';
      default:
        return 'Tidak diketahui';
    }
  }

  DiagnosisResult copyWith({
    String? id,
    String? imagePath,
    String? overlayImagePath,
    String? exgImagePath,
    String? leafMaskImagePath,
    String? predictedClass,
    double? confidence,
    int? severityScore,
    double? lesionRatio,
    bool? qualityPassed,
    bool? isLeaf,
    double? blurScore,
    double? brightness,
    double? leafAreaRatio,
    String? rejectReason,
    DateTime? timestamp,
    String? plotName,
    bool? isSimulated,
    Recommendation? recommendation,
  }) {
    return DiagnosisResult(
      id: id ?? this.id,
      imagePath: imagePath ?? this.imagePath,
      overlayImagePath: overlayImagePath ?? this.overlayImagePath,
      exgImagePath: exgImagePath ?? this.exgImagePath,
      leafMaskImagePath: leafMaskImagePath ?? this.leafMaskImagePath,
      predictedClass: predictedClass ?? this.predictedClass,
      confidence: confidence ?? this.confidence,
      severityScore: severityScore ?? this.severityScore,
      lesionRatio: lesionRatio ?? this.lesionRatio,
      qualityPassed: qualityPassed ?? this.qualityPassed,
      isLeaf: isLeaf ?? this.isLeaf,
      blurScore: blurScore ?? this.blurScore,
      brightness: brightness ?? this.brightness,
      leafAreaRatio: leafAreaRatio ?? this.leafAreaRatio,
      rejectReason: rejectReason ?? this.rejectReason,
      timestamp: timestamp ?? this.timestamp,
      plotName: plotName ?? this.plotName,
      isSimulated: isSimulated ?? this.isSimulated,
      recommendation: recommendation ?? this.recommendation,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'imagePath': imagePath,
        'overlayImagePath': overlayImagePath,
        'exgImagePath': exgImagePath,
        'leafMaskImagePath': leafMaskImagePath,
        'predictedClass': predictedClass,
        'confidence': confidence,
        'severityScore': severityScore,
        'lesionRatio': lesionRatio,
        'qualityPassed': qualityPassed,
        'isLeaf': isLeaf,
        'blurScore': blurScore,
        'brightness': brightness,
        'leafAreaRatio': leafAreaRatio,
        'rejectReason': rejectReason,
        'timestamp': timestamp.toIso8601String(),
        'plotName': plotName,
        'isSimulated': isSimulated,
        'recommendation': recommendation?.toJson(),
      };

  factory DiagnosisResult.fromJson(Map<String, dynamic> json) =>
      DiagnosisResult(
        id: json['id'] as String,
        imagePath: json['imagePath'] as String,
        overlayImagePath: json['overlayImagePath'] as String?,
        exgImagePath: json['exgImagePath'] as String?,
        leafMaskImagePath: json['leafMaskImagePath'] as String?,
        predictedClass: json['predictedClass'] as String,
        confidence: (json['confidence'] as num).toDouble(),
        severityScore: json['severityScore'] as int,
        lesionRatio: (json['lesionRatio'] as num).toDouble(),
        qualityPassed: json['qualityPassed'] as bool,
        isLeaf: json['isLeaf'] as bool? ?? true,
        blurScore: (json['blurScore'] as num).toDouble(),
        brightness: (json['brightness'] as num).toDouble(),
        leafAreaRatio: (json['leafAreaRatio'] as num).toDouble(),
        rejectReason: json['rejectReason'] as String?,
        timestamp: DateTime.parse(json['timestamp'] as String),
        plotName: json['plotName'] as String? ?? 'Petak Sawah Utama',
        isSimulated: json['isSimulated'] as bool? ?? false,
        recommendation: json['recommendation'] is Map<String, dynamic>
            ? Recommendation.fromJson(
                json['recommendation'] as Map<String, dynamic>)
            : null,
      );
}
