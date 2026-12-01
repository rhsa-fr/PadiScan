import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/diagnosis_result.dart';
import '../models/recommendation.dart';
import '../services/history_service.dart';
import '../services/recommendation_service.dart';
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

  @override
  void initState() {
    super.initState();
    final cached = widget.result.recommendation;
    if (cached != null && cached.isFromLlm) {
      _recommendation = cached;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final recommendation = await RecommendationService.fetch(widget.result);
      if (!mounted) return;
      setState(() {
        _recommendation = recommendation;
        _error = null;
        _isLoading = false;
      });
      final saved = await HistoryService.saveResult(
        widget.result.copyWith(recommendation: recommendation),
      );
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
      _isLoading = false;
    });
    final saved = await HistoryService.saveResult(
      widget.result.copyWith(recommendation: offline),
    );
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
      ..writeln()
      ..writeln('Jendela tindakan: ${rec.actionWindow}')
      ..writeln()
      ..writeln('LAKUKAN HARI INI');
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
    buffer
      ..writeln()
      ..writeln('KAPAN KE PPL: ${rec.whenToEscalate}')
      ..writeln()
      ..writeln(rec.disclaimer);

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
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: _copyPlan,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(),
      ),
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
            icon: Icons.cloud_off_outlined,
            title: 'Rencana AI belum tersusun',
            message: _error ??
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
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_error != null) ...[
          NoteStrip(tone: NoteTone.danger, text: _error!),
          const SizedBox(height: 12),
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
        if (!rec.isFromLlm) ...[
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
                _NumberedAction(
                  index: i + 1,
                  text: rec.immediateActions[i],
                ),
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
        for (final step in rec.treatment) ...[
          _TreatmentTile(step: step),
          const SizedBox(height: 10),
        ],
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
                        child: Icon(Icons.circle,
                            size: 5, color: AppTheme.primaryContainer),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(rec.prevention[i], style: AppTheme.body),
                      ),
                    ],
                  ),
                  if (i < rec.prevention.length - 1)
                    const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        NoteStrip(
          tone: NoteTone.danger,
          icon: Icons.support_agent_rounded,
          text: 'Kapan harus ke PPL: ${rec.whenToEscalate}',
        ),
        const SizedBox(height: 14),
        Text(
          rec.disclaimer,
          style: AppTheme.caption.copyWith(fontSize: 10.5, height: 1.5),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.auto_awesome, size: 17),
                label: const Text('Susun ulang'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _copyPlan,
                icon: const Icon(Icons.copy_all_outlined, size: 17),
                label: const Text('Salin'),
              ),
            ),
          ],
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
    final color = isLlm ? AppTheme.primary : AppTheme.ochre;
    final background = isLlm ? AppTheme.primaryFixed : AppTheme.ochreSoft;

    return Row(
      children: [
        Pill(
          label: isLlm ? 'DISUSUN AI' : 'PANDUAN OFFLINE',
          foreground: color,
          background: background,
          icon: isLlm ? Icons.auto_awesome : Icons.menu_book_outlined,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _relativeTime(recommendation.generatedAt),
            style: AppTheme.caption,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (isLlm && recommendation.model != null)
          Flexible(
            child: Text(
              recommendation.model!,
              style: AppTheme.caption.copyWith(fontSize: 10),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ),
      ],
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
    final color = riskColor(recommendation.riskLevel);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        color: AppTheme.night,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ContourPattern(
                color: AppTheme.primaryLight,
                opacity: 0.14,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TINGKAT RISIKO',
                          style: AppTheme.label.copyWith(
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              recommendation.riskLevel.label,
                              style: const TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 38,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'JENDELA TINDAKAN',
                          style: AppTheme.label.copyWith(
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          recommendation.actionWindow,
                          style: const TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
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
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primaryFixed,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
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
            Icons.science_outlined,
            AppTheme.water,
            AppTheme.waterSoft,
          ),
        TreatmentKind.biologi => (
            Icons.spa_outlined,
            AppTheme.primary,
            AppTheme.primaryFixed,
          ),
        TreatmentKind.kultur => (
            Icons.agriculture_outlined,
            AppTheme.ochre,
            AppTheme.ochreSoft,
          ),
        TreatmentKind.air => (
            Icons.water_drop_outlined,
            AppTheme.water,
            AppTheme.waterSoft,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, fg, bg) = _visual;

    return FieldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: fg),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.kind.label.toUpperCase(),
                      style: AppTheme.label.copyWith(color: fg),
                    ),
                    const SizedBox(height: 2),
                    Text(step.title, style: AppTheme.h2.copyWith(fontSize: 14.5)),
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
              icon: Icons.auto_awesome,
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SkeletonBox(height: 26, width: 280, radius: 8),
        const SizedBox(height: 10),
        const SkeletonBox(height: 26, width: 200, radius: 8),
        const SizedBox(height: 18),
        const SkeletonBox(height: 12),
        const SizedBox(height: 8),
        const SkeletonBox(height: 12),
        const SizedBox(height: 8),
        const SkeletonBox(height: 12, width: 260),
        const SizedBox(height: 20),
        Container(
          height: 74,
          decoration: BoxDecoration(
            color: AppTheme.night,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        const SizedBox(height: 24),
        const SkeletonBox(height: 16, width: 160),
        const SizedBox(height: 12),
        for (var i = 0; i < 4; i++) ...[
          const SkeletonBox(height: 12),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 12),
        Text(
          'AI sedang membaca hasil diagnosis dan menyusun langkah yang sesuai.',
          textAlign: TextAlign.center,
          style: AppTheme.caption,
        ),
      ],
    );
  }
}
