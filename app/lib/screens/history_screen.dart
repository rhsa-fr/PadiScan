import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/diagnosis_result.dart';
import '../providers.dart';
import '../services/auth_service.dart';
import '../services/history_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/stored_image.dart';
import '../widgets/ui_kit.dart';
import 'diagnosis_screen.dart';
import 'recommendation_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.onNavigateToScanner});

  final VoidCallback? onNavigateToScanner;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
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

  /// Mengelompokkan hasil yang sudah terurut (terbaru dulu) per hari.
  List<({String label, List<DiagnosisResult> items})> _groupByDay(
    List<DiagnosisResult> items,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final buckets = <DateTime, List<DiagnosisResult>>{};
    for (final item in items) {
      final stamp = item.timestamp;
      final day = DateTime(stamp.year, stamp.month, stamp.day);
      buckets.putIfAbsent(day, () => []).add(item);
    }
    return [
      for (final entry in buckets.entries)
        (label: _dayLabel(entry.key, today), items: entry.value),
    ];
  }

  String _dayLabel(DateTime day, DateTime today) {
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return DateFormat('d MMM yyyy').format(day);
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text(
          'Semua catatan pemindaian dan gambar yang tersimpan di perangkat '
          'ini akan dihapus permanen, termasuk cadangan di cloud.',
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
      await SyncService.clearAll();
      ref.invalidate(syncProvider);
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Riwayat lokal tetap ada di perangkat ini. Cadangan cloud tidak '
          'diubah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final infected = _history.where((item) => !item.isHealthy).length;
    final healthy = _history.length - infected;
    final filtered = _filtered;
    final groups = _groupByDay(filtered);
    final sync = ref.watch(syncProvider);
    final syncFailed = sync.hasError || (sync.hasValue && !sync.value!.ok);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Riwayat', style: AppTheme.h1),
            Text(
              'Catatan pemindaian di perangkat ini',
              style: AppTheme.caption,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: sync.isLoading
                ? 'Menyinkronkan riwayat...'
                : syncFailed
                ? 'Sinkronisasi gagal. Ketuk untuk coba lagi.'
                : 'Sinkronkan sekarang',
            onPressed: sync.isLoading
                ? null
                : () => ref.invalidate(syncProvider),
            icon: Icon(
              sync.isLoading
                  ? Icons.cloud_sync_rounded
                  : syncFailed
                  ? Icons.cloud_off_rounded
                  : Icons.cloud_done_rounded,
              size: 20,
              color: syncFailed ? AppTheme.clay : AppTheme.primary,
            ),
          ),
          IconButton(
            tooltip: 'Keluar dari akun',
            onPressed: _confirmSignOut,
            icon: const Icon(
              Icons.logout_rounded,
              size: 20,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
          if (_history.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: AppTheme.space12),
              child: Center(
                child: Tooltip(
                  message: 'Hapus semua riwayat',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _confirmClear,
                      borderRadius: BorderRadius.circular(14),
                      child: const IconBadge(
                        icon: Icons.delete_sweep_rounded,
                        color: AppTheme.clay,
                        background: AppTheme.claySoft,
                        size: 40,
                        iconSize: 20,
                        radius: 14,
                      ),
                    ),
                  ),
                ),
              ),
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
                  const SizedBox(height: AppTheme.space12),
                  Row(
                    children: [
                      const IconBadge(
                        icon: Icons.filter_list_rounded,
                        color: AppTheme.onSurfaceVariant,
                        background: AppTheme.surfaceContainer,
                        size: 26,
                        iconSize: 15,
                        radius: 9,
                      ),
                      const SizedBox(width: AppTheme.space8),
                      Text(
                        'Filter',
                        style: AppTheme.label.copyWith(
                          color: AppTheme.onSurfaceVariant,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${filtered.length} dari ${_history.length} sampel',
                        style: AppTheme.caption.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: AppTheme.space8,
                    runSpacing: AppTheme.space8,
                    children: [
                      for (final filter in _filters)
                        _FilterChip(
                          label: filter,
                          count: _history
                              .where((item) => _matches(item, filter))
                              .length,
                          selected: _activeFilter == filter,
                          onTap: () => setState(() => _activeFilter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.space12),
                  if (filtered.isEmpty)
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
                      action:
                          _history.isEmpty && widget.onNavigateToScanner != null
                          ? FilledButton.icon(
                              onPressed: widget.onNavigateToScanner,
                              icon: const Icon(
                                Icons.camera_alt_rounded,
                                size: 18,
                              ),
                              label: const Text('Mulai pindai'),
                            )
                          : null,
                    )
                  else
                    for (final (groupIndex, group) in groups.indexed) ...[
                      if (groupIndex > 0)
                        const SizedBox(height: AppTheme.space16),
                      _DayHeader(label: group.label, count: group.items.length),
                      for (final (rowIndex, item) in group.items.indexed) ...[
                        if (rowIndex > 0) const SizedBox(height: 10),
                        _HistoryRow(
                          result: item,
                          onDeleted: () async {
                            await HistoryService.deleteResult(item.id);
                            await SyncService.deleteOne(item.id);
                          },
                        ),
                      ],
                    ],
                  const SizedBox(height: AppTheme.space16),
                  const NoteStrip(
                    tone: NoteTone.info,
                    icon: Icons.cloud_done_rounded,
                    text:
                        'Riwayat disimpan di perangkat dan dicadangkan ke '
                        'akun Anda. Menghapus riwayat juga menghapus cadangan '
                        'cloud-nya.',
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
    final ratio = total == 0 ? 0.0 : infected / total;
    final infectedPct = (ratio * 100).round();
    final healthyPct = total == 0 ? 0 : 100 - infectedPct;

    return FieldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.qr_code_scanner_rounded,
                    value: '$total',
                    label: 'Total sampel',
                    color: AppTheme.onSurfaceVariant,
                    background: AppTheme.surfaceContainer,
                    valueColor: AppTheme.onSurface,
                  ),
                ),
                const _StatDivider(),
                Expanded(
                  child: _StatTile(
                    icon: Icons.warning_amber_rounded,
                    value: '$infected',
                    label: 'Perlu tindakan',
                    color: AppTheme.ochre,
                    background: AppTheme.ochreSoft,
                    valueColor: infected > 0
                        ? AppTheme.ochre
                        : AppTheme.onSurface,
                  ),
                ),
                const _StatDivider(),
                Expanded(
                  child: _StatTile(
                    icon: Icons.eco_rounded,
                    value: '$healthy',
                    label: 'Sehat',
                    color: AppTheme.primaryContainer,
                    background: AppTheme.primaryFixed,
                    valueColor: healthy > 0
                        ? AppTheme.primary
                        : AppTheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppTheme.surfaceContainerHigh,
              color: AppTheme.ochre,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '$infectedPct% bergejala',
                style: AppTheme.label.copyWith(
                  color: infected > 0 ? AppTheme.ochre : AppTheme.secondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
              const Spacer(),
              Text(
                '$healthyPct% sehat',
                style: AppTheme.label.copyWith(
                  color: healthy > 0 ? AppTheme.primary : AppTheme.secondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.background,
    required this.valueColor,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final Color background;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(
          icon: icon,
          color: color,
          background: background,
          size: 30,
          iconSize: 16,
          radius: 10,
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: AppTheme.numeric.copyWith(fontSize: 23, color: valueColor),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.caption.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.space8,
        vertical: 6,
      ),
      color: AppTheme.line,
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: AppTheme.space8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            ),
            child: Text(
              label,
              style: AppTheme.label.copyWith(
                color: AppTheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space8),
          Text(
            '$count pemindaian',
            style: AppTheme.caption.copyWith(fontSize: 11.5),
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
    final countColor = selected
        ? AppTheme.primaryContainer
        : AppTheme.secondary;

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

/// Nama latin per kelas. Disalin dari `diagnosis_screen` karena fungsinya
/// privat di layar itu dan tidak bisa dipakai ulang dari sini.
String _latinNameFor(String disease) {
  final d = disease.toLowerCase();
  if (d.contains('blas') || d.contains('blast')) return 'Pyricularia oryzae';
  if (d.contains('bercak') || d.contains('brown')) return 'Bipolaris oryzae';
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

String _relativeTime(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return '${diff.inDays} hari lalu';
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.result, required this.onDeleted});

  final DiagnosisResult result;
  final Future<void> Function() onDeleted;

  @override
  Widget build(BuildContext context) {
    final healthy = result.isHealthy;
    final severity = severityColor(result.severityScore);
    final pillForeground = healthy ? AppTheme.primary : severity;
    final pillBackground = healthy
        ? AppTheme.primaryFixed
        : severity.withValues(alpha: 0.12);

    return Dismissible(
      key: Key(result.id),
      direction: DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(
          color: AppTheme.clay,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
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
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: const [AppTheme.shadowCard],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DiagnosisScreen(result: result),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: ColoredBox(
                        color: AppTheme.night,
                        child: StoredImage(
                          reference: result.imagePath,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          result.predictedClass,
                          style: AppTheme.bodyStrong,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _latinNameFor(result.predictedClass),
                          style: AppTheme.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppTheme.space8),
                        Row(
                          children: [
                            Pill(
                              label: result.shortSeverityLabel,
                              foreground: pillForeground,
                              background: pillBackground,
                              dense: true,
                            ),
                            const SizedBox(width: AppTheme.space8),
                            Expanded(
                              child: Text(
                                _relativeTime(result.timestamp),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.caption.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTheme.space4),
                  if (!healthy)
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
    );
  }
}
