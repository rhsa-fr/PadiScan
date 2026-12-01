import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class EducationScreen extends StatefulWidget {
  const EducationScreen({super.key});

  @override
  State<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends State<EducationScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _category = 'Semua';
  String _query = '';

  static const List<String> _categories = [
    'Semua',
    'Penyakit',
    'Nutrisi',
    'Pengairan',
  ];

  static const List<Map<String, Object>> _diseases = [
    {
      'name': 'Blas daun',
      'latin': 'Pyricularia oryzae',
      'tag': 'Jamur',
      'risk': 'Tinggi saat musim hujan dan nitrogen berlebih',
      'desc':
          'Bercak berbentuk belah ketupat dengan pusat kelabu dan tepi cokelat. '
          'Serangan dapat naik ke leher malai dan memutus pengisian bulir.',
      'tags': ['Penyakit', 'Nutrisi'],
    },
    {
      'name': 'Bercak cokelat',
      'latin': 'Bipolaris oryzae',
      'tag': 'Jamur / hara',
      'risk': 'Sedang, sering muncul pada tanah masam',
      'desc':
          'Bercak bulat sampai oval berwarna cokelat merata. Sering berkaitan '
          'dengan kekurangan kalium, silika, atau drainase yang buruk.',
      'tags': ['Penyakit', 'Nutrisi'],
    },
    {
      'name': 'Hawar daun bakteri',
      'latin': 'Xanthomonas oryzae pv. oryzae',
      'tag': 'Bakteri',
      'risk': 'Sangat menular lewat air irigasi',
      'desc':
          'Lesi memanjang dari tepi daun, kuning keputihan lalu mengering. '
          'Pada anakan muda dapat menyebabkan layu mendadak (kresek).',
      'tags': ['Penyakit', 'Pengairan'],
    },
    {
      'name': 'Hawar daun',
      'latin': 'Microdochium oryzae',
      'tag': 'Jamur',
      'risk': 'Sedang, dipicu kelembapan tinggi',
      'desc':
          'Lesi besar dengan pola cincin konsentris di ujung daun, terutama '
          'pada kanopi yang rapat dan sulit kering.',
      'tags': ['Penyakit', 'Pengairan'],
    },
    {
      'name': 'Hawar pelepah',
      'latin': 'Rhizoctonia solani',
      'tag': 'Jamur',
      'risk': 'Sedang–tinggi pada jarak tanam rapat',
      'desc':
          'Bercak tidak beraturan pada pelepah bawah, dekat permukaan air. '
          'Membuat pangkal tanaman lemah dan mudah rebah.',
      'tags': ['Penyakit', 'Pengairan'],
    },
  ];

  static const List<Map<String, String>> _articles = [
    {
      'title': 'Kapan waktu terbaik menyemprot daun padi?',
      'summary':
          'Semprot pada pagi hari setelah embun kering atau sore menjelang '
          'gelap, saat angin tenang. Hindari tengah hari karena penguapan '
          'cepat dan risiko terbakar daun lebih tinggi.',
      'tag': 'Penyakit',
      'read': '3 menit',
    },
    {
      'title': 'Mengapa urea berlebih membuat daun lebih mudah sakit',
      'summary':
          'Nitrogen berlebih menghasilkan daun yang lunak dan lebar. Kanopi '
          'rapat menahan kelembapan lebih lama, sehingga spora jamur dan '
          'bakteri lebih mudah berkembang. Seimbangkan dengan kalium.',
      'tag': 'Nutrisi',
      'read': '4 menit',
    },
    {
      'title': 'Pengairan berselang untuk menekan penyakit',
      'summary':
          'Mengeringkan petak 2–3 hari lalu menggenangi kembali secara '
          'bergilir menurunkan kelembapan kanopi. Cara ini membantu menekan '
          'hawar bakteri dan jamur yang menyukai kondisi lembap.',
      'tag': 'Pengairan',
      'read': '5 menit',
    },
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(Map<String, Object> item, String nameKey, String descKey) {
    if (_category != 'Semua') {
      final tags = (item['tags'] as List<String>?) ?? const <String>[];
      final tag = item['tag'] as String? ?? '';
      if (!tags.contains(_category) && tag != _category) return false;
    }
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    final name = (item[nameKey] as String? ?? '').toLowerCase();
    final desc = (item[descKey] as String? ?? '').toLowerCase();
    final latin = (item['latin'] as String? ?? '').toLowerCase();
    return name.contains(q) || desc.contains(q) || latin.contains(q);
  }

  List<Map<String, Object>> get _visibleDiseases =>
      _diseases.where((item) => _matches(item, 'name', 'desc')).toList();

  List<Map<String, String>> get _visibleArticles =>
      _articles.where((item) {
        if (_category != 'Semua' && item['tag'] != _category) return false;
        if (_query.isEmpty) return true;
        final q = _query.toLowerCase();
        return item['title']!.toLowerCase().contains(q) ||
            item['summary']!.toLowerCase().contains(q);
      }).toList();

  void _openArticle(Map<String, String> article) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(article['title']!, style: AppTheme.h1),
            const SizedBox(height: 6),
            Text(
              '${article['tag']} • ${article['read']} baca',
              style: AppTheme.caption,
            ),
            const SizedBox(height: 14),
            Text(article['summary']!, style: AppTheme.body),
            const SizedBox(height: 18),
            const NoteStrip(
              tone: NoteTone.info,
              icon: Icons.lightbulb_outline_rounded,
              text:
                  'Sesuaikan dosis dan waktu aplikasi dengan label produk serta '
                  'arahan PPL di wilayah Anda.',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diseases = _visibleDiseases;
    final articles = _visibleArticles;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Pusat Edukasi'),
            Text(
              'Panduan lapangan singkat untuk sawah Anda',
              style: AppTheme.caption,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
        children: [
          FieldCard(
            padding: EdgeInsets.zero,
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              textInputAction: TextInputAction.search,
              style: AppTheme.body.copyWith(color: AppTheme.onSurface),
              cursorColor: AppTheme.primary,
              decoration: InputDecoration(
                hintText: 'Cari penyakit, gejala, atau kata kunci',
                hintStyle: AppTheme.body.copyWith(fontSize: 14),
                filled: false,
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppTheme.onSurfaceVariant,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        color: AppTheme.onSurfaceVariant,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  borderSide: const BorderSide(
                    color: AppTheme.primary,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final category in _categories) ...[
                  _CategoryChip(
                    label: category,
                    selected: _category == category,
                    onTap: () => setState(() => _category = category),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (_query.isEmpty && _category == 'Semua') ...[
            _FeatureCard(
              article: _articles.first,
              onTap: () => _openArticle(_articles.first),
            ),
            const SizedBox(height: 24),
            const SectionTitle(
              title: 'Cara memindai yang baik',
              meta: 'Tiga hal yang menentukan kualitas hasil',
            ),
            const SizedBox(height: 10),
            FieldCard(
              child: Column(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    _ScanTip(
                      icon: const [
                        Icons.crop_free_rounded,
                        Icons.wb_sunny_rounded,
                        Icons.center_focus_strong_rounded,
                      ][i],
                      title: const [
                        'Satu daun, satu bingkai',
                        'Cahaya cukup, tanpa bayangan',
                        'Fokus pada lesi',
                      ][i],
                      text: const [
                        'Isi bingkai dengan satu helai daun. Latar sawah yang '
                            'luas membuat segmentasi lebih sulit.',
                        'Hindari memotret saat matahari tepat di belakang daun '
                            'atau saat bayangan tangan menutupi permukaan.',
                        'Dekatkan kamera sampai tekstur bercak terlihat, lalu '
                            'tahan diam sebelum menekan tombol.',
                      ][i],
                    ),
                    if (i < 2) const Hairline(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],

          SectionTitle(
            title: 'Katalog penyakit',
            meta: _query.isEmpty
                ? '${diseases.length} entri'
                : '${diseases.length} cocok dengan pencarian',
          ),
          const SizedBox(height: 10),
          if (diseases.isEmpty)
            const _NoResult()
          else
            FieldCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < diseases.length; i++) ...[
                    _DiseaseTile(disease: diseases[i]),
                    if (i < diseases.length - 1) const Hairline(indent: 14),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 24),
          SectionTitle(
            title: 'Panduan singkat',
            meta: '${articles.length} panduan',
          ),
          const SizedBox(height: 10),
          if (articles.isEmpty) const _NoResult(),
          if (articles.isNotEmpty)
            for (var i = 0; i < articles.length; i++) ...[
              MenuTile(
                icon: Icons.menu_book_rounded,
                title: articles[i]['title']!,
                subtitle: '${articles[i]['tag']} • ${articles[i]['read']} baca',
                onTap: () => _openArticle(articles[i]),
              ),
              if (i < articles.length - 1) const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.primaryFixed
                    : AppTheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              ),
              child: Text(
                label,
                style: AppTheme.label.copyWith(
                  fontSize: 12.5,
                  letterSpacing: 0,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? AppTheme.primary
                      : AppTheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.article, required this.onTap});

  final Map<String, String> article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onFeatured = Theme.of(context).colorScheme.onPrimaryContainer;

    return FieldCard(
      padding: EdgeInsets.zero,
      color: AppTheme.primaryContainer,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ContourPattern(
                    color: AppTheme.primaryLight,
                    opacity: 0.18,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article['title']!,
                        style: AppTheme.h1.copyWith(
                          color: onFeatured,
                          fontSize: 21,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        article['summary']!,
                        style: AppTheme.body.copyWith(
                          color: onFeatured.withValues(alpha: 0.8),
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            '${article['read']} baca',
                            style: AppTheme.caption.copyWith(
                              color: onFeatured.withValues(alpha: 0.78),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: onFeatured.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.arrow_outward_rounded,
                              size: 17,
                              color: onFeatured,
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _ScanTip extends StatelessWidget {
  const _ScanTip({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, background: AppTheme.primaryFixed),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.bodyStrong),
                const SizedBox(height: 3),
                Text(text, style: AppTheme.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ikon dan warna per jenis patogen pada katalog, supaya penandanya terbaca
/// sebelum teksnya.
(IconData, Color, Color) _tagVisual(String tag) {
  if (tag.startsWith('Bakteri')) {
    return (Icons.coronavirus_rounded, AppTheme.water, AppTheme.waterSoft);
  }
  if (tag.startsWith('Jamur')) {
    return (Icons.grain_rounded, AppTheme.ochre, AppTheme.ochreSoft);
  }
  return (Icons.eco_rounded, AppTheme.primary, AppTheme.primaryFixed);
}

class _DiseaseTile extends StatelessWidget {
  const _DiseaseTile({required this.disease});

  final Map<String, Object> disease;

  @override
  Widget build(BuildContext context) {
    final tag = disease['tag'] as String;
    final (icon, accent, tint) = _tagVisual(tag);

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: AppTheme.primary,
        collapsedIconColor: AppTheme.onSurfaceVariant,
        leading: IconBadge(icon: icon, color: accent, background: tint),
        title: Row(
          children: [
            Expanded(
              child: Text(
                disease['name'] as String,
                style: AppTheme.bodyStrong,
              ),
            ),
            const SizedBox(width: 8),
            Pill(label: tag, foreground: accent, background: tint, dense: true),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            disease['latin'] as String,
            style: AppTheme.caption.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
        children: [
          Text(disease['desc'] as String, style: AppTheme.body),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: AppTheme.ochre,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Risiko: ${disease['risk']}',
                  style: AppTheme.caption.copyWith(
                    color: AppTheme.ochre,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoResult extends StatelessWidget {
  const _NoResult();

  @override
  Widget build(BuildContext context) {
    return const NoteStrip(
      tone: NoteTone.info,
      icon: Icons.search_off_rounded,
      text: 'Belum ada entri yang cocok. Coba kata kunci lain atau ubah kategori.',
    );
  }
}
