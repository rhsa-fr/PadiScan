import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/diagnosis_result.dart';
import '../services/history_service.dart';
import '../services/image_store.dart' show imageExists;
import '../services/recommendation_service.dart';
import '../services/sync_service.dart';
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
  late DiagnosisResult _result;

  @override
  void initState() {
    super.initState();
    _result = widget.result;
  }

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
      stage == 0 ? imageExists(res.imagePath) : _stageImage(res, stage) != null;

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
    final res = _result;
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Ringkasan hasil disalin')));
  }

  Future<void> _editPlotName() async {
    final controller = TextEditingController(text: _result.plotName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nama petak'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Contoh: Petak Blok A'),
          onSubmitted: (value) => Navigator.pop(ctx, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();

    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == _result.plotName) return;
    final updated = _result.copyWith(plotName: trimmed);
    final saved = await HistoryService.updateResult(updated);
    if (!mounted) return;
    setState(() => _result = updated);
    if (saved) {
      unawaited(SyncService.pushOne(updated));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? 'Nama petak diperbarui.' : 'Nama petak tidak dapat disimpan.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    final stage = _stages[_selectedStage];
    final stageImage = _stageImage(res, _selectedStage);
    final diseaseColor = _diseaseColor(res);
    final confidenceColor = res.isSimulated ? AppTheme.secondary : diseaseColor;
    // Model CNN dan pengukuran lesi bisa saling bertentangan; jangan tampilkan
    // satu angka seolah keduanya sepakat.
    final cvMismatch =
        res.isLeaf && (res.isHealthy != (res.severityScore == 0));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Laporan Pemindaian', style: AppTheme.h1),
            Text(
              '#${res.id.substring(0, res.id.length > 8 ? 8 : res.id.length)} • ${res.plotName}',
              style: AppTheme.caption.copyWith(
                color: AppTheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTheme.space8),
            child: IconButton(
              tooltip: 'Ubah nama petak',
              onPressed: _editPlotName,
              icon: const Icon(Icons.edit_location_alt_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.surfaceContainer,
                foregroundColor: AppTheme.onSurfaceVariant,
                shape: const CircleBorder(),
                fixedSize: const Size(40, 40),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppTheme.space12),
            child: IconButton(
              tooltip: 'Salin ringkasan',
              onPressed: _share,
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.primaryFixed,
                foregroundColor: AppTheme.primary,
                shape: const CircleBorder(),
                fixedSize: const Size(40, 40),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            FieldCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                child: SizedBox(
                  height: 268,
                  width: double.infinity,
                  child: ColoredBox(
                    color: AppTheme.night,
                    child: stageImage == null
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(AppTheme.space20),
                              child: NoteStrip(
                                tone: NoteTone.danger,
                                icon: Icons.image_not_supported_rounded,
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
                                left: AppTheme.space12,
                                top: AppTheme.space12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.night.withValues(
                                      alpha: 0.72,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusPill,
                                    ),
                                  ),
                                  child: Text(
                                    '${_selectedStage + 1}/${_stages.length} · ${stage['title']}',
                                    style: AppTheme.label.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.card,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _StageTabs(
              selected: _selectedStage,
              enabled: [
                for (var i = 0; i < _stages.length; i++)
                  _stageAvailable(res, i),
              ],
              onSelected: (index) => setState(() => _selectedStage = index),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(stage['desc']!, style: AppTheme.caption)),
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
                icon: Icons.memory_rounded,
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
                text:
                    'Kualitas citra rendah: '
                    '${res.rejectReason ?? "fokus atau pencahayaan belum optimal."}',
              ),
            ],
            if (cvMismatch) ...[
              const SizedBox(height: 12),
              const NoteStrip(
                tone: NoteTone.warning,
                icon: Icons.rule_rounded,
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
                    style: AppTheme.body.copyWith(
                      color: AppTheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(res.confidence * 100).toStringAsFixed(0)}%',
                    style: AppTheme.bodyStrong.copyWith(
                      color: confidenceColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.space8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: res.confidence),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 8,
                    backgroundColor: AppTheme.surfaceContainerHigh,
                    color: confidenceColor,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            const SectionTitle(
              title: 'Kondisi daun',
              meta: 'Diukur dari piksel lesi pada foto ini',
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
                          label: res.severityScore == 0 ? 'Sehat' : 'Bergejala',
                          foreground: severityColor(res.severityScore),
                          background: severityColor(
                            res.severityScore,
                          ).withValues(alpha: 0.10),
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
                    value: '${(res.leafAreaRatio * 100).toStringAsFixed(1)}%',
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
                    valueColor: res.isLeaf ? AppTheme.primary : AppTheme.clay,
                    icon: Icons.eco_rounded,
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
                // Daun sehat tidak butuh LLM: panduan offlinenya sudah pasti
                // (pemantauan dan pencegahan), dan memanggil model hanya
                // membuka peluang saran pestisida untuk tanaman yang sehat.
                if (res.isHealthy) {
                  final plan = RecommendationService.offline(res);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RecommendationScreen(
                        result: res.copyWith(recommendation: plan),
                      ),
                    ),
                  );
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
                cvMismatch ? Icons.refresh_rounded : Icons.auto_awesome_rounded,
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
                style: AppTheme.caption,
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
    return Row(
      children: [
        for (
          var index = 0;
          index < _DiagnosisScreenState._stages.length;
          index++
        ) ...[
          if (index > 0) const SizedBox(width: AppTheme.space8),
          Expanded(
            child: Semantics(
              button: true,
              selected: index == selected && enabled[index],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: GestureDetector(
                  onTap: enabled[index] ? () => onSelected(index) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.space8,
                    ),
                    decoration: BoxDecoration(
                      // Tahap nonaktif dinaikkan satu tingkat gelap agar
                      // terbedakan dari tahap aktif yang belum dipilih.
                      color: !enabled[index]
                          ? AppTheme.surfaceContainerHigh
                          : index == selected
                          ? AppTheme.primaryFixed
                          : AppTheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      _DiagnosisScreenState._stages[index]['short']!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: index == selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: !enabled[index]
                            ? AppTheme.onSurfaceVariant.withValues(alpha: 0.38)
                            : index == selected
                            ? AppTheme.primary
                            : AppTheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
