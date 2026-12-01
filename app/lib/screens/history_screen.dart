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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                children: [
                  _Summary(
                    total: _history.length,
                    infected: infected,
                    healthy: healthy,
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
                          : Icons.filter_alt_off_rounded,
                      title: _history.isEmpty
                          ? 'Belum ada pemindaian'
                          : 'Tidak ada data di filter ini',
                      message: _history.isEmpty
                          ? 'Pindai satu helai daun padi. Hasil diagnosis, '
                              'tingkat keparahan, dan rencana penanganan akan '
                              'tersimpan di perangkat ini selama penyimpanan '
                              'masih tersedia.'
                          : 'Coba pilih filter lain atau pindai daun baru.',
                      action: _history.isEmpty
                          ? FilledButton.icon(
                              onPressed: widget.onNavigateToScanner,
                              icon: const Icon(Icons.camera_alt_rounded,
                                  size: 18),
                              label: const Text('Buka pemindai'),
                            )
                          : null,
                    )
                  else
                    Column(
                      children: [
                        for (final (i, item) in _filtered.indexed) ...[
                          if (i > 0) const SizedBox(height: AppTheme.space12),
                          _HistoryRow(
                            result: item,
                            onDeleted: () =>
                                HistoryService.deleteResult(item.id),
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'Data disimpan lokal di perangkat. Menghapus riwayat tidak '
                    'menghapus hasil yang sudah disalin atau dibagikan.',
                    style: AppTheme.caption,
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
  });

  final int total;
  final int infected;
  final int healthy;

  @override
  Widget build(BuildContext context) {
    Widget legend(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: AppTheme.caption),
          ],
        );

    return FieldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: StatBlock(value: '$total', label: 'Total sampel')),
              Expanded(
                child: StatBlock(
                  value: '$infected',
                  label: 'Perlu tindakan',
                  color: infected > 0 ? AppTheme.ochre : AppTheme.onSurface,
                ),
              ),
              Expanded(
                child: StatBlock(
                  value: '$healthy',
                  label: 'Sehat',
                  color: healthy > 0 ? AppTheme.primary : AppTheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space16),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: SizedBox(
              height: 10,
              child: total == 0
                  ? const ColoredBox(color: AppTheme.surfaceContainerHigh)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (healthy > 0)
                          Expanded(
                            flex: healthy,
                            child: const ColoredBox(
                              color: AppTheme.primaryContainer,
                            ),
                          ),
                        if (infected > 0)
                          Expanded(
                            flex: infected,
                            child: const ColoredBox(color: AppTheme.ochre),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppTheme.space12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              legend(AppTheme.primaryContainer, 'Sehat $healthy'),
              legend(AppTheme.ochre, 'Bergejala $infected'),
            ],
          ),
        ],
      ),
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
    final foreground = selected ? AppTheme.primary : AppTheme.onSurface;
    final countColor =
        selected ? AppTheme.primaryContainer : AppTheme.secondary;

    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: selected
                  ? AppTheme.primaryFixed
                  : AppTheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: countColor,
                  ),
                ),
              ],
            ),
          ),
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
        decoration: BoxDecoration(
          color: AppTheme.clay,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppTheme.space20),
        child: const Icon(Icons.delete_outline_rounded, color: AppTheme.card),
      ),
      confirmDismiss: (_) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus pemindaian ini?'),
            content: const Text(
              'Catatan pemindaian dan gambar tahapannya akan dihapus '
              'permanen dari perangkat ini.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AppTheme.clay),
                child: const Text('Hapus'),
              ),
            ],
          ),
        );
        return confirmed == true;
      },
      onDismissed: (_) async {
        // Dijalankan setelah animasi buang selesai agar data tidak terhapus
        // saat item masih berada di pohon widget.
        await onDeleted();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          boxShadow: const [AppTheme.shadowCard],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DiagnosisScreen(result: result),
                ),
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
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
                    const SizedBox(width: AppTheme.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.predictedClass,
                            style: AppTheme.bodyStrong,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('d MMM yyyy • HH:mm')
                                .format(result.timestamp),
                            style: AppTheme.caption,
                          ),
                          const SizedBox(height: AppTheme.space8),
                          Row(
                            children: [
                              SizedBox(
                                width: 54,
                                child: SeverityMeter(
                                  lesionRatio: result.lesionRatio,
                                  score: result.severityScore,
                                  height: 4,
                                  animate: false,
                                  showLabel: false,
                                ),
                              ),
                              const SizedBox(width: AppTheme.space8),
                              Text(
                                result.severityScore == 0
                                    ? 'Sehat'
                                    : 'Bergejala',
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
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                          maxWidth: 44,
                          maxHeight: 44,
                        ),
                        tooltip: 'Buka rencana penanganan',
                        icon: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 20,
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
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppTheme.surfaceContainer,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppTheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
