enum RiskLevel {
  rendah,
  sedang,
  tinggi;

  static RiskLevel parse(String? value) {
    switch (value?.toLowerCase()) {
      case 'tinggi':
        return RiskLevel.tinggi;
      case 'sedang':
        return RiskLevel.sedang;
      default:
        return RiskLevel.rendah;
    }
  }

  String get label => switch (this) {
        RiskLevel.rendah => 'Risiko rendah',
        RiskLevel.sedang => 'Risiko sedang',
        RiskLevel.tinggi => 'Risiko tinggi',
      };
}

enum TreatmentKind {
  kimia,
  biologi,
  kultur,
  air;

  static TreatmentKind parse(String? value) {
    switch (value?.toLowerCase()) {
      case 'kimia':
        return TreatmentKind.kimia;
      case 'biologi':
        return TreatmentKind.biologi;
      case 'air':
        return TreatmentKind.air;
      default:
        return TreatmentKind.kultur;
    }
  }

  String get label => switch (this) {
        TreatmentKind.kimia => 'Pengendalian kimia',
        TreatmentKind.biologi => 'Pengendalian biologis',
        TreatmentKind.kultur => 'Kultur teknis',
        TreatmentKind.air => 'Tata kelola air',
      };
}

class TreatmentStep {
  final TreatmentKind kind;
  final String title;
  final String detail;
  final String? caution;

  const TreatmentStep({
    required this.kind,
    required this.title,
    required this.detail,
    this.caution,
  });

  Map<String, dynamic> toJson() => {
        'type': kind.name,
        'title': title,
        'detail': detail,
        if (caution != null) 'caution': caution,
      };

  factory TreatmentStep.fromJson(Map<String, dynamic> json) => TreatmentStep(
        kind: TreatmentKind.parse(json['type'] as String?),
        title: json['title'] as String? ?? 'Langkah penanganan',
        detail: json['detail'] as String? ?? '',
        caution: json['caution'] as String?,
      );
}

/// Rencana penanganan yang ditampilkan ke pengguna.
///
/// [source] bernilai `llm` bila disusun model bahasa, atau `offline` bila
/// memakai panduan dasar bawaan aplikasi.
class Recommendation {
  final String headline;
  final String summary;
  final RiskLevel riskLevel;
  final String actionWindow;
  final List<String> immediateActions;
  final List<TreatmentStep> treatment;
  final List<String> prevention;
  final String whenToEscalate;
  final String disclaimer;
  final String source;
  final String? model;
  final DateTime generatedAt;

  const Recommendation({
    required this.headline,
    required this.summary,
    required this.riskLevel,
    required this.actionWindow,
    required this.immediateActions,
    required this.treatment,
    required this.prevention,
    required this.whenToEscalate,
    required this.disclaimer,
    required this.source,
    this.model,
    required this.generatedAt,
  });

  bool get isFromLlm => source == 'llm';

  Map<String, dynamic> toJson() => {
        'headline': headline,
        'summary': summary,
        'riskLevel': riskLevel.name,
        'actionWindow': actionWindow,
        'immediateActions': immediateActions,
        'treatment': treatment.map((item) => item.toJson()).toList(),
        'prevention': prevention,
        'whenToEscalate': whenToEscalate,
        'disclaimer': disclaimer,
        'source': source,
        if (model != null) 'model': model,
        'generatedAt': generatedAt.toIso8601String(),
      };

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
        headline: json['headline'] as String? ?? 'Rencana penanganan',
        summary: json['summary'] as String? ?? '',
        riskLevel: RiskLevel.parse(json['riskLevel'] as String?),
        actionWindow: json['actionWindow'] as String? ?? 'Pantau 24–72 jam',
        immediateActions: (json['immediateActions'] as List<dynamic>? ?? [])
            .map((item) => item.toString())
            .toList(),
        treatment: (json['treatment'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(TreatmentStep.fromJson)
            .toList(),
        prevention: (json['prevention'] as List<dynamic>? ?? [])
            .map((item) => item.toString())
            .toList(),
        whenToEscalate: json['whenToEscalate'] as String? ?? '',
        disclaimer: json['disclaimer'] as String? ?? '',
        source: json['source'] as String? ?? 'offline',
        model: json['model'] as String?,
        generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}
