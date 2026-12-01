import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/diagnosis_result.dart';
import '../services/image_store.dart' show imageExists;
import '../theme/app_theme.dart';
import '../widgets/stored_image.dart';
import '../widgets/ui_kit.dart';
import 'recommendation_screen.dart';

class DiagnosisScreen extends StatefulWidget {
  const DiagnosisScreen({super.key, required this.result});

  final DiagnosisResult result;

  @override
  State<DiagnosisScreen> createState() => _DiagnosisScreenState();
}

class _DiagnosisScreenState extends State<DiagnosisScreen> {
  int _selectedStage = 0;

  static const List<Map<String, String>> _stages = [
    {
      'short': 'Asli',
      'title': 'Foto asli',
      'desc': 'Citra RGB masukan kamera tanpa manipulasi.',
      'formula': 'Input 224×224×3',
    },
    {
      'short': 'ExG',
      'title': 'Indeks klorofil',
      'desc': 'Excess Green menonjolkan jaringan daun dan meredam latar.',
      'formula': 'ExG = (2G − R − B) / (R + G + B)',
    },
    {
      'short': 'Mask',
      'title': 'Masker daun',
      'desc': 'Segmentasi Otsu dan penutupan morfologi untuk memisahkan daun.',
      'formula': 'Otsu + close r=6',
    },
    {
      'short': 'Lesi',
      'title': 'Peta lesi',
      'desc': 'Bercak nekrosis dan klorosis dipetakan pada area daun.',
      'formula': 'CIELab a* > 4.0',
    },
  ];

  /// Null bila tahap yang diminta tidak tersimpan. Foto asli tidak boleh
  /// tampil di bawah label tahap olahan.
  String? _stageImage(DiagnosisResult res, int stage) {
    if (stage == 0) return res.imagePath;
    if (stage == 1 && imageExists(res.exgImagePath)) {
      return res.exgImagePath;
    }
    if (stage == 2 && imageExists(res.leafMaskImagePath)) {
      return res.leafMaskImagePath;
    }
    if (stage == 3 && imageExists(res.overlayImagePath)) {
      return res.overlayImagePath;
    }
    return null;
  }

  bool _stageAvailable(DiagnosisResult res, int stage) =>
      stage == 0
          ? imageExists(res.imagePath)
          : _stageImage(res, stage) != null;

  Color _diseaseColor(DiagnosisResult res) {
    if (res.isHealthy) return AppTheme.primary;
    return severityColor(res.severityScore);
  }

  String _latinName(String disease) {
    final d = disease.toLowerCase();
    if (d.contains('blas') || d.contains('blast')) {
      return 'Pyricularia oryzae';
    }
    if (d.contains('bercak') || d.contains('brown')) {
      return 'Bipolaris oryzae';
    }
    if (d.contains('kresek') ||
        d.contains('hawar daun bakteri') ||
        (d.contains('blight') && d.contains('bacterial'))) {
      return 'Xanthomonas oryzae pv. oryzae';
    }
    if (d.contains('sehat') || d.contains('healthy')) {
      return 'Oryza sativa — tanpa gejala';
    }
    if (d.contains('bergaris') || d.contains('scald')) {
      return 'Microdochium oryzae';
    }
    if (d.contains('pelepah') || d.contains('sheath')) {
      return 'Rhizoctonia solani';
    }
    return 'Patogen daun padi';
  }

  Future<void> _share() async {
    final res = widget.result;
    final text = [
      'PADI SCAN — HASIL PEMINDAIAN',
      res.isLeaf
          ? '${res.predictedClass} (${_latinName(res.predictedClass)})'
          : 'Tidak teridentifikasi',
      if (res.isLeaf)
        '${res.isSimulated ? 'Perkiraan fitur CV' : 'Keyakinan model'}: '
        '${(res.confidence * 100).toStringAsFixed(0)}%',
      if (res.isLeaf)
        'Keparahan: ${res.severityScore == 0 ? 'Sehat' : 'Bergejala'}',
      'Luas lesi: ${(res.lesionRatio * 100).toStringAsFixed(2)}% dari luas daun',
      'Waktu: ${res.timestamp}',
      if (res.isSimulated)
        'Catatan: prediksi mode web demo, bukan inferensi CNN.',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ringkasan hasil disalin')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;
    final stage = _stages[_selectedStage];
    final stageImage = _stageImage(res, _selectedStage);
    final diseaseColor = _diseaseColor(res);
    final confidenceColor =
        res.isSimulated ? AppTheme.secondary : diseaseColor;
    // Model CNN dan pengukuran lesi bisa saling bertentangan; jangan tampilkan
    // satu angka seolah keduanya sepakat.
    final cvMismatch = res.isLeaf && (res.isHealthy != (res.severityScore == 0));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Laporan Pemindaian'),
            Text(
              '#${res.id.substring(0, res.id.length > 8 ? 8 : res.id.length)} • Petak belum diatur',
              style: AppTheme.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salin ringkasan',
            icon: const Icon(Icons.ios_share_outlined),
            onPressed: _share,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 268,
              color: AppTheme.night,
              child: stageImage == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: NoteStrip(
                          tone: NoteTone.danger,
                          icon: Icons.image_not_supported_outlined,
                          text:
                              'Tahap ini tidak tersedia untuk pemindaian ini',
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        StoredImage(
                          reference: stageImage,
                          fit: BoxFit.contain,
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppTheme.night.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_selectedStage + 1}/${_stages.length} · ${stage['title']}',
                              style: const TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          _StageTabs(
            selected: _selectedStage,
            enabled: [
              for (var i = 0; i < _stages.length; i++) _stageAvailable(res, i),
            ],
            onSelected: (index) => setState(() => _selectedStage = index),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(stage['desc']!, style: AppTheme.caption),
              ),
              const SizedBox(width: 10),
              Text(
                stage['formula']!,
                style: AppTheme.label.copyWith(
                  color: AppTheme.primary,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),

          if (res.isSimulated) ...[
            const SizedBox(height: 14),
            const NoteStrip(
              tone: NoteTone.info,
              icon: Icons.memory_outlined,
              text:
                  'Mode web demo: browser tidak dapat menjalankan TFLite, jadi '
                  'kelas diperkirakan dari fitur CV. Akurasi model hanya berlaku '
                  'di aplikasi Android.',
            ),
          ],
          if (!res.isLeaf) ...[
            const SizedBox(height: 12),
            const NoteStrip(
              tone: NoteTone.danger,
              icon: Icons.warning_amber_rounded,
              text:
                  'Objek pada foto tidak terverifikasi sebagai daun padi. '
                  'Anggap hasil ini sementara dan pindai ulang.',
            ),
          ],
          if (!res.qualityPassed) ...[
            const SizedBox(height: 12),
            NoteStrip(
              tone: NoteTone.warning,
              icon: Icons.blur_on_rounded,
              text: 'Kualitas citra rendah: '
                  '${res.rejectReason ?? "fokus atau pencahayaan belum optimal."}',
            ),
          ],
          if (cvMismatch) ...[
            const SizedBox(height: 12),
            const NoteStrip(
              tone: NoteTone.warning,
              icon: Icons.rule_outlined,
              text:
                  'Model dan pengukuran lesi tidak sepakat. Ulangi pemindaian '
                  'dengan cahaya lebih rata.',
            ),
          ],

          const SizedBox(height: 22),
          Text(
            res.isLeaf
                ? '${cvMismatch ? 'Model menilai: ' : ''}${res.predictedClass}'
                : 'Tidak teridentifikasi',
            style: res.isLeaf
                ? (cvMismatch
                    ? AppTheme.h1.copyWith(color: diseaseColor)
                    : AppTheme.display.copyWith(color: diseaseColor))
                : AppTheme.h1.copyWith(color: AppTheme.onSurface),
          ),
          if (cvMismatch) ...[
            const SizedBox(height: 2),
            // Lesi terukur lebih dipercaya daripada kelas model saat keduanya
            // bertentangan, jadi angka ini tampil sebagai metrik utama.
            Text(
              'Luas lesi ${(res.lesionRatio * 100).toStringAsFixed(2)}% daun',
              style: AppTheme.numeric.copyWith(
                color: severityColor(res.severityScore),
              ),
            ),
          ],
          if (res.isLeaf) ...[
            const SizedBox(height: 3),
            Text(
              _latinName(res.predictedClass),
              style: AppTheme.caption.copyWith(
                fontStyle: FontStyle.italic,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  res.isSimulated ? 'Perkiraan fitur CV' : 'Keyakinan model',
                  style: AppTheme.caption,
                ),
                const Spacer(),
                Text(
                  '${(res.confidence * 100).toStringAsFixed(0)}%',
                  style: AppTheme.bodyStrong.copyWith(color: confidenceColor),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: res.confidence),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 5,
                  backgroundColor: AppTheme.line,
                  color: confidenceColor,
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
          const SectionTitle(
            title: 'Kondisi daun',
            meta: 'Diukur dari segmentasi lesi, bukan perkiraan',
          ),
          const SizedBox(height: 10),
          FieldCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Status', style: AppTheme.bodyStrong),
                    if (!cvMismatch) ...[
                      const Spacer(),
                      Pill(
                        label:
                            res.severityScore == 0 ? 'Sehat' : 'Bergejala',
                        foreground: severityColor(res.severityScore),
                        background: severityColor(res.severityScore)
                            .withValues(alpha: 0.10),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                SeverityMeter(
                  lesionRatio: res.lesionRatio,
                  score: res.severityScore,
                  // Angka lesi sudah tampil sebagai metrik utama di atas.
                  showLabel: !cvMismatch,
                ),
                const SizedBox(height: 4),
                const Hairline(),
                InfoRow(
                  label: 'Area daun dalam bingkai',
                  value:
                      '${(res.leafAreaRatio * 100).toStringAsFixed(1)}%',
                  icon: Icons.crop_free_rounded,
                ),
                const Hairline(),
                InfoRow(
                  label: 'Quality gate',
                  value: res.qualityPassed ? 'Lolos' : 'Perlu ulang',
                  valueColor: res.qualityPassed
                      ? AppTheme.primary
                      : AppTheme.ochre,
                  icon: Icons.straighten_rounded,
                ),
                const Hairline(),
                InfoRow(
                  label: 'Kecocokan daun',
                  value: res.isLeaf ? 'Terverifikasi' : 'Tidak yakin',
                  valueColor:
                      res.isLeaf ? AppTheme.primary : AppTheme.clay,
                  icon: Icons.eco_outlined,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () {
              if (cvMismatch) {
                Navigator.pop(context);
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RecommendationScreen(result: res),
                ),
              );
            },
            icon: Icon(
              cvMismatch ? Icons.refresh_rounded : Icons.auto_awesome,
              size: 18,
            ),
            label: Text(
              cvMismatch
                  ? 'Pindai ulang'
                  : res.isHealthy
                      ? 'Lihat panduan perawatan'
                      : 'Susun rencana penanganan',
            ),
          ),
          if (!cvMismatch) ...[
            const SizedBox(height: 8),
            Text(
              res.recommendation != null
                  ? 'Rencana terakhir tersimpan. Buka untuk melihat atau menyusun ulang.'
                  : 'AI menyusun langkah dari foto, tingkat keparahan, dan luas lesi. '
                      'Butuh koneksi internet.',
              textAlign: TextAlign.center,
              style: AppTheme.caption.copyWith(fontSize: 10.5),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kembali ke pemindai'),
          ),
          ],
        ),
      ),
    );
  }
}

class _StageTabs extends StatelessWidget {
  const _StageTabs({
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final int selected;
  final List<bool> enabled;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: List.generate(_DiagnosisScreenState._stages.length, (index) {
          final available = enabled[index];
          final active = index == selected && available;
          return Expanded(
            child: Semantics(
              button: true,
              selected: active,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: GestureDetector(
                  onTap: available ? () => onSelected(index) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: active ? AppTheme.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: active ? AppTheme.line : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      _DiagnosisScreenState._stages[index]['short']!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: available
                            ? (active
                                ? AppTheme.onSurface
                                : AppTheme.secondary)
                            : AppTheme.secondary.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
