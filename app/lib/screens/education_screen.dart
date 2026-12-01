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
              'Panduan lapangan singkat untuk sawah Indramayu',
              style: AppTheme.caption,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value.trim()),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari penyakit, gejala, atau kata kunci',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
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
                      index: i + 1,
                      title: const [
                        'Satu daun, satu bingkai',
                        'Cahaya cukup, tanpa bayangan',
                        'Fokus pada lesi'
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
                    if (i < diseases.length - 1)
                      const Hairline(indent: 16),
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
          if (articles.isEmpty)
            const _NoResult()
          else
            FieldCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < articles.length; i++) ...[
                    _ArticleRow(
                      article: articles[i],
                      onTap: () => _openArticle(articles[i]),
                    ),
                    if (i < articles.length - 1)
                      const Hairline(indent: 16),
                  ],
                ],
              ),
            ),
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
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppTheme.primary : AppTheme.card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? AppTheme.primary : AppTheme.line,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.onSurface,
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            color: AppTheme.night,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ContourPattern(
                    color: AppTheme.primaryLight,
                    opacity: 0.16,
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
                          color: Colors.white,
                          fontSize: 21,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        article['summary']!,
                        style: AppTheme.body.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            '${article['read']} baca',
                            style: AppTheme.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_outward_rounded,
                              size: 17,
                              color: Colors.white,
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
  const _ScanTip({
    required this.index,
    required this.title,
    required this.text,
  });

  final int index;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primaryFixed,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.bodyStrong),
                const SizedBox(height: 2),
                Text(text, style: AppTheme.caption.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiseaseTile extends StatelessWidget {
  const _DiseaseTile({required this.disease});

  final Map<String, Object> disease;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Row(
          children: [
            Expanded(
              child: Text(
                disease['name'] as String,
                style: AppTheme.bodyStrong.copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(width: 8),
            Pill(
              label: disease['tag'] as String,
              foreground: AppTheme.primary,
              background: AppTheme.primaryFixed,
              dense: true,
            ),
          ],
        ),
        subtitle: Text(
          disease['latin'] as String,
          style: AppTheme.caption.copyWith(fontStyle: FontStyle.italic),
        ),
        children: [
          Text(disease['desc'] as String, style: AppTheme.body),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 15, color: AppTheme.ochre),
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

class _ArticleRow extends StatelessWidget {
  const _ArticleRow({required this.article, required this.onTap});

  final Map<String, String> article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article['title']!,
                    style: AppTheme.bodyStrong.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${article['tag']} • ${article['read']} baca',
                    style: AppTheme.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 17,
              color: AppTheme.secondary,
            ),
          ],
        ),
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
