import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/diagnosis_result.dart';
import '../models/recommendation.dart';
import '../services/history_service.dart';
import '../services/recommendation_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class RecommendationScreen extends StatefulWidget {
  const RecommendationScreen({super.key, required this.result});

  final DiagnosisResult result;

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  Recommendation? _recommendation;
  bool _isLoading = false;
  String? _error;

  /// True bila pengguna meminta rencana AI, tetapi yang tersaji panduan offline
  /// karena server AI tidak terjangkau.
  bool _aiFallback = false;

  @override
  void initState() {
    super.initState();
    // Rencana tersimpan (termasuk panduan offline) langsung dipakai: hasil
    // pemindaian lama tidak boleh berubah isi hanya karena dibuka ulang offline.
    final cached = widget.result.recommendation;
    if (cached != null) {
      _recommendation = cached;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _aiFallback = false;
    });

    try {
      final recommendation = await RecommendationService.fetch(widget.result);
      if (!mounted) return;
      setState(() {
        _recommendation = recommendation;
        _error = null;
        // Permintaan AI yang dijawab panduan offline berarti server tidak
        // terjangkau, jadi pengguna harus tahu rencananya bukan hasil AI.
        _aiFallback = !recommendation.isFromLlm;
        _isLoading = false;
      });
      final updated = widget.result.copyWith(recommendation: recommendation);
      final saved = await HistoryService.saveResult(updated);
      if (saved) unawaited(SyncService.pushOne(updated));
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hasil tidak dapat disimpan ke riwayat perangkat.'),
          ),
        );
      }
    } on RecommendationException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Terjadi kesalahan tak terduga saat menyusun rencana.';
        _isLoading = false;
      });
    }
  }

  Future<void> _useOffline() async {
    final offline = RecommendationService.offline(widget.result);
    setState(() {
      _recommendation = offline;
      _error = null;
      _aiFallback = false;
      _isLoading = false;
    });
    final updated = widget.result.copyWith(recommendation: offline);
    final saved = await HistoryService.saveResult(updated);
    if (saved) unawaited(SyncService.pushOne(updated));
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hasil tidak dapat disimpan ke riwayat perangkat.'),
        ),
      );
    }
  }

  Future<void> _copyPlan() async {
    final rec = _recommendation;
    if (rec == null) return;

    final buffer = StringBuffer()
      ..writeln('PADI SCAN — RENCANA PENANGANAN')
      ..writeln(widget.result.predictedClass)
      ..writeln('Keparahan: ${widget.result.severityLabel}')
      ..writeln()
      ..writeln(rec.headline)
      ..writeln(rec.summary)
      ..writeln();
    if (rec.actionWindow != null) {
      buffer
        ..writeln('Jendela tindakan: ${rec.actionWindow}')
        ..writeln();
    }
    buffer.writeln('LAKUKAN HARI INI');
    for (var i = 0; i < rec.immediateActions.length; i++) {
      buffer.writeln('${i + 1}. ${rec.immediateActions[i]}');
    }
    buffer
      ..writeln()
      ..writeln('PENANGANAN');
    for (final step in rec.treatment) {
      buffer.writeln('• ${step.title}: ${step.detail}');
      if (step.caution != null) buffer.writeln('  Catatan: ${step.caution}');
    }
    buffer
      ..writeln()
      ..writeln('PENCEGAHAN');
    for (final item in rec.prevention) {
      buffer.writeln('• $item');
    }
    buffer.writeln();
    if (rec.whenToEscalate != null) {
      buffer
        ..writeln('KAPAN KE PPL: ${rec.whenToEscalate}')
        ..writeln();
    }
    buffer.writeln(rec.disclaimer);

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rencana disalin ke clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Rencana Penanganan'),
            Text(
              widget.result.predictedClass,
              style: AppTheme.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
        actions: [
          if (_recommendation != null)
            IconButton(
              tooltip: 'Salin rencana',
              icon: const Icon(Icons.copy_all_rounded),
              onPressed: _copyPlan,
            ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const _LoadingPlan();

    final rec = _recommendation;
    if (rec == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          EmptyPanel(
            icon: Icons.cloud_off_rounded,
            title: 'Rencana AI belum tersusun',
            message:
                _error ??
                'Rencana belum bisa disusun. Periksa koneksi, atau pakai '
                    'panduan offline di bawah.',
            action: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Coba lagi'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _useOffline,
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('Pakai panduan offline'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const NoteStrip(
            tone: NoteTone.info,
            icon: Icons.lock_outline_rounded,
            text:
                'Aplikasi memanggil server PadiScan, bukan provider AI secara '
                'langsung. API key tidak pernah disimpan di perangkat.',
          ),
        ],
      );
    }

    final isAiFallback = _aiFallback && !rec.isFromLlm;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_error != null) ...[
          NoteStrip(tone: NoteTone.danger, text: _error!),
          const SizedBox(height: 12),
        ],
        if (isAiFallback) ...[
          const NoteStrip(
            tone: NoteTone.warning,
            icon: Icons.wifi_off_rounded,
            text:
                'AI tidak terjangkau. Rencana di bawah ini panduan offline, '
                'bukan hasil analisis AI.',
          ),
          const SizedBox(height: 12),
        ],
        if (widget.result.isSimulated) ...[
          const NoteStrip(
            tone: NoteTone.info,
            icon: Icons.memory_rounded,
            text: 'Mode simulasi: kelas penyakit belum diverifikasi CNN.',
          ),
          const SizedBox(height: 10),
        ],
        _SourceLine(recommendation: rec),
        const SizedBox(height: 12),
        Text(
          rec.headline,
          style: AppTheme.h1.copyWith(fontSize: 20),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        Text(rec.summary, style: AppTheme.body),
        const SizedBox(height: 16),
        _ProtocolBand(recommendation: rec),
        // Saat fallback, strip di atas sudah menjelaskan sebabnya; strip
        // panduan offline tetap dipakai untuk jalur offline yang dipilih user.
        if (!rec.isFromLlm && !isAiFallback) ...[
          const SizedBox(height: 12),
          const NoteStrip(
            tone: NoteTone.warning,
            icon: Icons.wifi_off_rounded,
            text:
                'Panduan offline: isinya aturan dasar bawaan aplikasi, bukan '
                'hasil model bahasa. Sambungkan internet lalu susun ulang untuk '
                'mendapat rencana yang disesuaikan dengan foto ini.',
          ),
        ],
        const SizedBox(height: 22),
        const SectionTitle(
          title: 'Lakukan hari ini',
          meta: 'Urutkan dari langkah paling mendesak',
        ),
        const SizedBox(height: 10),
        FieldCard(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Column(
            children: [
              for (var i = 0; i < rec.immediateActions.length; i++) ...[
                _NumberedAction(index: i + 1, text: rec.immediateActions[i]),
                if (i < rec.immediateActions.length - 1) const Hairline(),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        SectionTitle(
          title: 'Penanganan',
          meta: '${rec.treatment.length} langkah sesuai kondisi petak',
        ),
        const SizedBox(height: 10),
        FieldCard(
          child: Column(
            children: [
              for (var i = 0; i < rec.treatment.length; i++) ...[
                _TreatmentTile(step: rec.treatment[i]),
                if (i < rec.treatment.length - 1) const Hairline(),
              ],
            ],
          ),
        ),
        if (rec.prevention.isNotEmpty) ...[
          const SizedBox(height: 12),
          const SectionTitle(
            title: 'Cegah berulang',
            meta: 'Untuk musim ini dan musim berikutnya',
          ),
          const SizedBox(height: 10),
          FieldCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < rec.prevention.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(
                          Icons.circle_rounded,
                          size: 5,
                          color: AppTheme.primaryContainer,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(rec.prevention[i], style: AppTheme.body),
                      ),
                    ],
                  ),
                  if (i < rec.prevention.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
        if (rec.whenToEscalate != null) ...[
          const SizedBox(height: 22),
          NoteStrip(
            tone: NoteTone.danger,
            icon: Icons.support_agent_rounded,
            text: 'Kapan harus ke PPL: ${rec.whenToEscalate}',
          ),
        ],
        const SizedBox(height: 14),
        Text(
          rec.disclaimer,
          style: AppTheme.caption.copyWith(fontSize: 10.5, height: 1.5),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _copyPlan,
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Salin'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(isAiFallback ? 'Coba lagi' : 'Susun ulang'),
          ),
        ),
      ],
    );
  }
}

class _SourceLine extends StatelessWidget {
  const _SourceLine({required this.recommendation});

  final Recommendation recommendation;

  @override
  Widget build(BuildContext context) {
    final isLlm = recommendation.isFromLlm;
    final model = recommendation.model ?? '';
    final parts = [
      isLlm ? 'Disusun AI' : 'Panduan offline',
      _relativeTime(recommendation.generatedAt),
      if (model.isNotEmpty) model,
    ];

    return NoteStrip(
      tone: isLlm ? NoteTone.success : NoteTone.warning,
      icon: isLlm ? Icons.auto_awesome_rounded : Icons.menu_book_rounded,
      text: parts.join(' • '),
    );
  }
}

String _relativeTime(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return '${diff.inDays} hari lalu';
}

class _ProtocolBand extends StatelessWidget {
  const _ProtocolBand({required this.recommendation});

  final Recommendation recommendation;

  @override
  Widget build(BuildContext context) {
    final risk = riskColor(recommendation.riskLevel);
    // Jendela tindakan hanya tampil bila model memang menyebutkannya.
    final window = recommendation.actionWindow;

    return FieldCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Stack(
          children: [
            Positioned.fill(
              child: ContourPattern(color: AppTheme.primary, opacity: 0.06),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TINGKAT RISIKO',
                          style: AppTheme.label.copyWith(
                            color: AppTheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Pill(
                            label: recommendation.riskLevel.label,
                            foreground: risk,
                            background: risk.withValues(alpha: 0.14),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (window != null) ...[
                    Container(width: 1, height: 44, color: AppTheme.line),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'JENDELA TINDAKAN',
                            style: AppTheme.label.copyWith(
                              color: AppTheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            window,
                            style: AppTheme.bodyStrong.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberedAction extends StatelessWidget {
  const _NumberedAction({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Geometri mengikuti IconBadge (44 px, radius 16); angkanya perlu
          // Text, sedangkan IconBadge hanya menerima IconData.
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primaryFixed,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '$index',
              style: AppTheme.numeric.copyWith(
                fontSize: 15,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 11),
              child: Text(text, style: AppTheme.body),
            ),
          ),
        ],
      ),
    );
  }
}

class _TreatmentTile extends StatelessWidget {
  const _TreatmentTile({required this.step});

  final TreatmentStep step;

  (IconData, Color, Color) get _visual => switch (step.kind) {
    TreatmentKind.kimia => (
      Icons.science_rounded,
      AppTheme.water,
      AppTheme.waterSoft,
    ),
    TreatmentKind.biologi => (
      Icons.spa_rounded,
      AppTheme.primary,
      AppTheme.primaryFixed,
    ),
    TreatmentKind.kultur => (
      Icons.agriculture_rounded,
      AppTheme.ochre,
      AppTheme.ochreSoft,
    ),
    TreatmentKind.air => (
      Icons.water_drop_rounded,
      AppTheme.water,
      AppTheme.waterSoft,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, fg, bg) = _visual;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon: icon, color: fg, background: bg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.kind.label.toUpperCase(),
                      style: AppTheme.label.copyWith(color: fg),
                    ),
                    const SizedBox(height: 3),
                    Text(step.title, style: AppTheme.bodyStrong),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(step.detail, style: AppTheme.body),
          if (step.caution != null) ...[
            const SizedBox(height: 10),
            NoteStrip(
              tone: NoteTone.warning,
              icon: Icons.warning_amber_rounded,
              text: step.caution!,
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingPlan extends StatelessWidget {
  const _LoadingPlan();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Row(
          children: const [
            Pill(
              label: 'MENYUSUN RENCANA',
              foreground: AppTheme.primary,
              background: AppTheme.primaryFixed,
              icon: Icons.auto_awesome_rounded,
            ),
          ],
        ),
        const SizedBox(height: 14),
        const FieldCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 24, width: 250, radius: 8),
              SizedBox(height: 10),
              SkeletonBox(height: 24, width: 180, radius: 8),
              SizedBox(height: 18),
              SkeletonBox(height: 11),
              SizedBox(height: 8),
              SkeletonBox(height: 11),
              SizedBox(height: 8),
              SkeletonBox(height: 11, width: 210),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const FieldCard(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 10, width: 86, radius: 4),
                    SizedBox(height: 12),
                    SkeletonBox(height: 18, width: 64, radius: 9),
                  ],
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 10, width: 104, radius: 4),
                    SizedBox(height: 12),
                    SkeletonBox(height: 18, width: 82, radius: 9),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const FieldCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 16, width: 150, radius: 6),
              SizedBox(height: 16),
              SkeletonBox(height: 11),
              SizedBox(height: 10),
              SkeletonBox(height: 11),
              SizedBox(height: 10),
              SkeletonBox(height: 11, width: 190),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'AI sedang membaca hasil diagnosis dan menyusun langkah yang sesuai.',
          textAlign: TextAlign.center,
          style: AppTheme.caption,
        ),
      ],
    );
  }
}
