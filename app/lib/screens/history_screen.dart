import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/diagnosis_result.dart';
import '../services/history_service.dart';
import '../theme/app_theme.dart';
import '../widgets/stored_image.dart';
import '../widgets/ui_kit.dart';
import 'diagnosis_screen.dart';
import 'recommendation_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.onNavigateToScanner});

  final VoidCallback? onNavigateToScanner;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<DiagnosisResult> _history = [];
  bool _isLoading = true;
  String _activeFilter = 'Semua';

  static const List<String> _filters = [
    'Semua',
    'Perlu tindakan',
    'Blas',
    'Bercak',
    'Kresek',
    'Sehat',
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    HistoryService.historyNotifier.addListener(_onHistoryChanged);
  }

  @override
  void dispose() {
    HistoryService.historyNotifier.removeListener(_onHistoryChanged);
    super.dispose();
  }

  void _onHistoryChanged() => _loadHistory();

  Future<void> _loadHistory() async {
    final list = await HistoryService.getHistory();
    if (!mounted) return;
    setState(() {
      _history = list;
      _isLoading = false;
    });
  }

  bool _matches(DiagnosisResult item, String filter) {
    final d = item.predictedClass.toLowerCase();
    switch (filter) {
      case 'Perlu tindakan':
        return !item.isHealthy;
      case 'Blas':
        return d.contains('blas') || d.contains('blast');
      case 'Bercak':
        return d.contains('bercak') || d.contains('brown');
      case 'Kresek':
        return d.contains('kresek') ||
            d.contains('hawar daun bakteri') ||
            (d.contains('blight') && d.contains('bacterial'));
      case 'Sehat':
        return item.isHealthy;
      default:
        return true;
    }
  }

  List<DiagnosisResult> get _filtered =>
      _history.where((item) => _matches(item, _activeFilter)).toList();

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text(
          'Semua catatan pemindaian dan gambar yang tersimpan di perangkat '
          'ini akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.clay),
            child: const Text('Hapus semua'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await HistoryService.clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final infected = _history.where((item) => !item.isHealthy).length;
    final healthy = _history.length - infected;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Riwayat'),
            Text(
              'Catatan pemindaian di perangkat ini',
              style: AppTheme.caption,
            ),
          ],
        ),
        actions: [
          if (_history.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Opsi riwayat',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (value) {
                if (value == 'clear') _confirmClear();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'clear',
                  child: Text('Hapus semua riwayat'),
                ),
              ],
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadHistory,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _Summary(
                    total: _history.length,
                    infected: infected,
                    healthy: healthy,
                    history: _history,
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final filter in _filters)
                        _FilterChip(
                          label: filter,
                          count: _history
                              .where((item) => _matches(item, filter))
                              .length,
                          selected: _activeFilter == filter,
                          onTap: () =>
                              setState(() => _activeFilter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_filtered.isEmpty)
                    EmptyPanel(
                      icon: _history.isEmpty
                          ? Icons.qr_code_scanner_rounded
                          : Icons.filter_alt_off_outlined,
                      title: _history.isEmpty
                          ? 'Belum ada pemindaian'
                          : 'Tidak ada data di filter ini',
                      message: _history.isEmpty
                          ? 'Pindai satu helai daun padi. Hasil diagnosis, '
                              'tingkat keparahan, dan rencana penanganan akan '
                              'tersimpan otomatis di sini.'
                          : 'Coba pilih filter lain atau pindai daun baru.',
                      action: _history.isEmpty
                          ? FilledButton.icon(
                              onPressed: widget.onNavigateToScanner,
                              icon: const Icon(Icons.camera_alt_outlined,
                                  size: 18),
                              label: const Text('Buka pemindai'),
                            )
                          : null,
                    )
                  else
                    FieldCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < _filtered.length; i++) ...[
                            _HistoryRow(
                              result: _filtered[i],
                              onDeleted: () async {
                                await HistoryService.deleteResult(
                                  _filtered[i].id,
                                );
                              },
                            ),
                            if (i < _filtered.length - 1)
                              const Hairline(indent: 16),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'Data disimpan lokal di perangkat. Menghapus riwayat tidak '
                    'menghapus hasil yang sudah disalin atau dibagikan.',
                    style: AppTheme.caption.copyWith(fontSize: 10.5),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.total,
    required this.infected,
    required this.healthy,
    required this.history,
  });

  final int total;
  final int infected;
  final int healthy;
  final List<DiagnosisResult> history;

  @override
  Widget build(BuildContext context) {
    final counts = List<int>.generate(5, (score) {
      return history.where((item) => item.severityScore == score).length;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: StatBlock(value: '$total', label: 'Total sampel')),
            Container(width: 1, height: 38, color: AppTheme.line),
            const SizedBox(width: 16),
            Expanded(
              child: StatBlock(
                value: '$infected',
                label: 'Perlu tindakan',
                color: infected > 0 ? AppTheme.ochre : AppTheme.onSurface,
              ),
            ),
            Container(width: 1, height: 38, color: AppTheme.line),
            const SizedBox(width: 16),
            Expanded(
              child: StatBlock(
                value: '$healthy',
                label: 'Sehat',
                color: healthy > 0 ? AppTheme.primary : AppTheme.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: total == 0
                ? const ColoredBox(color: AppTheme.line)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var score = 0; score < 5; score++)
                        if (counts[score] > 0)
                          Expanded(
                            flex: counts[score],
                            child: ColoredBox(
                              color: severityColor(score),
                            ),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (var score = 0; score < 5; score++)
              if (counts[score] > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: severityColor(score),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${const [
                        'Sehat',
                        'Ringan',
                        'Sedang',
                        'Berat',
                        'Sangat berat',
                      ][score]} ${counts[score]}',
                      style: AppTheme.caption.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
          ],
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.line,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? Colors.white : AppTheme.onSurface,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white.withValues(alpha: 0.7)
                    : AppTheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.result, required this.onDeleted});

  final DiagnosisResult result;
  final Future<void> Function() onDeleted;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(result.severityScore);

    return Dismissible(
      key: Key(result.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppTheme.clay,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        await onDeleted();
        return true;
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DiagnosisScreen(result: result),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    width: 62,
                    height: 62,
                    color: AppTheme.night,
                    child: StoredImage(
                      reference: result.imagePath,
                      fit: BoxFit.cover,
                      cacheWidth: 150,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.predictedClass,
                        style: AppTheme.bodyStrong.copyWith(fontSize: 13.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('d MMM yyyy • HH:mm')
                            .format(result.timestamp),
                        style: AppTheme.caption,
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          SizedBox(
                            width: 54,
                            child: SeverityMeter(
                              score: result.severityScore,
                              height: 4,
                              animate: false,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            result.shortSeverityLabel,
                            style: AppTheme.label.copyWith(
                              color: color,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!result.isHealthy)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Buka rencana penanganan',
                    icon: const Icon(
                      Icons.auto_awesome,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              RecommendationScreen(result: result),
                        ),
                      );
                    },
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.secondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
