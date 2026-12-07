import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/diagnosis_result.dart';
import '../services/classifier_service.dart';
import '../services/cv_pipeline_service.dart';
import '../services/history_service.dart';
import '../services/image_store.dart' show imageExists;
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scanner_reticle.dart';
import '../widgets/animated_shutter_button.dart';
import '../widgets/padiscan_logo.dart';
import '../widgets/ui_kit.dart';
import 'diagnosis_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    this.cameras,
    required this.classifierService,
    this.isActive = true,
  });

  final List<CameraDescription>? cameras;
  final ClassifierService classifierService;

  /// False saat tab lain menutupi layar ini; pratinjau kamera dijeda.
  final bool isActive;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isInitializingCamera = false;
  bool _isProcessing = false;
  bool _isFlashOn = false;
  bool _flashSupported = true;
  bool _appInForeground = true;
  String? _cameraError;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  String _cameraPermissionMessage() => kIsWeb
      ? 'Izin kamera ditolak. Buka ikon kunci di address bar, izinkan kamera, '
            'lalu muat ulang halaman.'
      : 'Izin kamera ditolak. Buka Pengaturan > Aplikasi > PadiScan > Izin > '
            'Kamera, lalu kembali ke sini.';

  Future<void> _initCamera() async {
    if (_isInitializingCamera) return;
    _isInitializingCamera = true;

    var cameras = widget.cameras;

    // Di web daftar kamera dimuat setelah UI tampil agar prompt izin
    // getUserMedia tidak menahan frame pertama aplikasi.
    if (cameras == null || cameras.isEmpty) {
      try {
        // Jangan menggantung selamanya bila prompt izin tidak pernah dijawab.
        cameras = await availableCameras().timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('Deteksi kamera gagal (fallback galeri): $e');
        _isInitializingCamera = false;
        if (mounted) {
          setState(() => _cameraError = _cameraPermissionMessage());
        }
        return;
      }
    }

    if (cameras.isEmpty) {
      _isInitializingCamera = false;
      if (mounted) setState(() {});
      return;
    }

    final camera = cameras.first;
    final controller = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      await controller.initialize().timeout(const Duration(seconds: 15));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isCameraInitialized = true;
        _cameraError = null;
        // Init yang berhasil membuktikan perangkat mendukung torch.
        _flashSupported = true;
      });
      if (!widget.isActive) _syncPreviewState();
    } catch (e) {
      debugPrint('Camera init error: $e');
      // Kontroller yang gagal init tetap memegang kamera pada sebagian
      // perangkat, sehingga tombol coba lagi ditolak "camera in use".
      try {
        await controller.dispose();
      } catch (disposeError) {
        debugPrint('Camera dispose error: $disposeError');
      }
      _cameraError = _cameraPermissionMessage();
    } finally {
      _isInitializingCamera = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant ScannerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncPreviewState();
    }
  }

  /// Mencegah pratinjau terus menangkap frame saat tab lain aktif atau
  /// aplikasi tidak berada di depan.
  Future<void> _syncPreviewState() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (!mounted) return;
    try {
      if (widget.isActive && _appInForeground) {
        await controller.resumePreview();
      } else {
        await controller.pausePreview();
      }
    } catch (e) {
      debugPrint('Preview pause/resume gagal: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pratinjau dijeda juga saat `inactive`, misalnya app switcher atau
    // panggilan masuk, agar kamera tidak ditahan di latar.
    final foreground = state == AppLifecycleState.resumed;
    if (_appInForeground == foreground) return;
    _appInForeground = foreground;
    _syncPreviewState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    try {
      final newFlash = !_isFlashOn;
      await _cameraController!.setFlashMode(
        newFlash ? FlashMode.torch : FlashMode.off,
      );
      setState(() => _isFlashOn = newFlash);
    } catch (e) {
      debugPrint('Flash error: $e');
      if (mounted) setState(() => _flashSupported = false);
    }
  }

  Future<void> _pickFromGallery() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      await _runDiagnosisPipeline(file);
    }
  }

  Future<void> _capturePhoto() async {
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      try {
        final XFile file = await _cameraController!.takePicture();
        await _runDiagnosisPipeline(file);
      } catch (e) {
        debugPrint('Capture error: $e');
      }
    } else {
      await _pickFromGallery();
    }
  }

  /// Mengecilkan citra khusus web agar data URL yang disimpan ke localStorage
  /// tetap ringan.
  img.Image _resizeForWeb(img.Image image, int maxDimension) {
    final longest = math.max(image.width, image.height);
    if (longest <= maxDimension) return image;
    return img.copyResize(
      image,
      width: image.width >= image.height ? maxDimension : null,
      height: image.height > image.width ? maxDimension : null,
      interpolation: img.Interpolation.linear,
    );
  }

  Future<String?> _persistStageImage(
    img.Image? image,
    String fileName, {
    int webMaxDimension = 480,
    int webQuality = 55,
  }) async {
    if (image == null) return null;
    final output = kIsWeb ? _resizeForWeb(image, webMaxDimension) : image;
    final bytes = Uint8List.fromList(
      img.encodeJpg(output, quality: kIsWeb ? webQuality : 92),
    );
    final reference = await HistoryService.persistImage(bytes, fileName);
    return imageExists(reference) ? reference : null;
  }

  Future<void> _runDiagnosisPipeline(XFile source) async {
    setState(() => _isProcessing = true);

    try {
      final bytes = await source.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw Exception('Gagal membaca data citra.');
      }

      final String scanId = DateTime.now().millisecondsSinceEpoch.toString();

      final cvResult = CVPipelineService.process(decoded);

      if (!cvResult.isLeaf) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        await _showRejectedSheet();
        return;
      }

      // Foto asli baru disimpan setelah lolos gerbang daun agar penolakan
      // tidak meninggalkan berkas yatim di disk.
      final Uint8List originalBytes = kIsWeb
          ? Uint8List.fromList(
              img.encodeJpg(_resizeForWeb(decoded, 640), quality: 65),
            )
          : bytes;
      final String savedImagePath = await HistoryService.persistImage(
        originalBytes,
        'scan_$scanId.jpg',
      );

      final String? overlayPath = await _persistStageImage(
        cvResult.overlayImage,
        'overlay_$scanId.jpg',
        webMaxDimension: 560,
        webQuality: 62,
      );
      final String? exgPath = await _persistStageImage(
        cvResult.exgImage,
        'exg_$scanId.jpg',
      );
      final String? leafMaskPath = await _persistStageImage(
        cvResult.leafMaskImage,
        'leaf_$scanId.jpg',
      );

      final cnnResult = await widget.classifierService.predict(
        decoded,
        cvLesionRatio: cvResult.lesionRatio,
        cvSeverityScore: cvResult.severityScore,
      );

      final result = DiagnosisResult(
        id: scanId,
        imagePath: savedImagePath,
        overlayImagePath: overlayPath,
        exgImagePath: exgPath,
        leafMaskImagePath: leafMaskPath,
        predictedClass: cnnResult['predicted_class'] as String,
        confidence: cnnResult['confidence'] as double,
        severityScore: cvResult.severityScore,
        lesionRatio: cvResult.lesionRatio,
        qualityPassed: cvResult.qualityPassed,
        isLeaf: cvResult.isLeaf,
        blurScore: cvResult.blurScore,
        brightness: cvResult.brightness,
        leafAreaRatio: cvResult.leafAreaRatio,
        rejectReason: cvResult.rejectReason,
        timestamp: DateTime.now(),
        plotName: 'Petak belum diatur',
        isSimulated: cnnResult['is_simulated'] == true,
      );

      final saved = await HistoryService.saveResult(result);
      if (saved) {
        // Unggah ke cloud di latar belakang; kegagalan diulang saat sinkron
        // berikutnya tanpa menahan pengguna membuka laporan.
        unawaited(SyncService.pushOne(result));
      }

      if (!mounted) return;
      setState(() => _isProcessing = false);
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hasil tidak dapat disimpan ke riwayat perangkat.'),
          ),
        );
      }
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DiagnosisScreen(result: result)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      debugPrint('Pipeline diagnosis gagal: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Foto gagal diproses. Coba ambil ulang atau pilih dari galeri.',
          ),
        ),
      );
    }
  }

  Future<void> _showRejectedSheet() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(ctx).padding.bottom + 26,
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
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const IconBadge(
              icon: Icons.eco_rounded,
              color: AppTheme.clay,
              background: AppTheme.claySoft,
              size: 52,
              iconSize: 26,
              radius: AppTheme.radiusMd,
            ),
            const SizedBox(height: 14),
            Text(
              'Objek belum terbaca sebagai daun',
              style: AppTheme.h1.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 6),
            Text(
              'Segmentasi klorofil tidak menemukan area daun yang cukup. '
              'Dekatkan kamera ke satu helai daun dan pastikan latar tidak '
              'mendominasi bingkai.',
              style: AppTheme.body,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, 'camera'),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Ambil ulang'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, 'gallery'),
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Pilih foto dari galeri'),
              ),
            ),
          ],
        ),
      ),
    );

    if (action == 'gallery' && mounted) {
      await _pickFromGallery();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.night,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildPreview(),
          const _PreviewScrims(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: _isCameraInitialized
                      ? _buildReadyState()
                      : _buildFallbackBody(),
                ),
                // Aksi cadangan ikut menggulir di dalam badan layar; tidak
                // lagi ditambatkan ke dasar layar agar tidak menyisakan
                // jurang gelap di antara kartu dan tombol.
                if (_isCameraInitialized) _buildControls(),
              ],
            ),
          ),
          if (_isProcessing) const _ProcessingOverlay(),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_isCameraInitialized && _cameraController != null) {
      return CameraPreview(_cameraController!);
    }
    // Tanpa gambar kamera, bidang gelap diberi kontur tipis agar tidak
    // terbaca sebagai area kosong yang belum selesai.
    return Container(
      color: AppTheme.night,
      child: const ContourPattern(color: Colors.white, opacity: 0.05),
    );
  }

  Widget _buildReadyState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Reticle 250 px tidak muat di frame web pendek; sisakan ruang untuk
        // teks petunjuk dan jaga ukuran minimum yang masih bisa dibidik.
        final reticleSize = math.max(
          140.0,
          math.min(250.0, constraints.maxHeight - 90),
        );
        return Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space16,
              AppTheme.space16,
              AppTheme.space16,
              20,
            ),
            decoration: BoxDecoration(
              color: AppTheme.night.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScannerReticle(size: reticleSize),
                const SizedBox(height: 16),
                const Text(
                  'Isi bingkai dengan satu helai daun',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Jarak 15–20 cm · hindari bayangan tangan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Isi layar saat kamera belum aktif. Petunjuk tetap di atas, lalu tiga
  /// kartu kertas berisi hal yang benar-benar dilakukan aplikasi, supaya
  /// bidang gelap tidak lagi terbaca sebagai layar kosong. Semuanya digulir
  /// agar layar pendek tidak memotong kartu terbawah.
  Widget _buildFallbackBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Bidang kamera pengganti hanya perlu terasa seperti pratinjau, bukan
        // menampung sisa tinggi layar; kunci 180–200 px agar kartu informasi
        // menyusul tanpa jurang kosong di atas tombol.
        final placeholderHeight = (constraints.maxHeight * 0.24)
            .clamp(180.0, 200.0)
            .toDouble();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildCameraFallback(placeholderHeight),
              const SizedBox(height: AppTheme.space12),
              _buildScanSteps(),
              const SizedBox(height: AppTheme.space12),
              _buildAssessedCard(),
              const SizedBox(height: AppTheme.space12),
              _buildCapabilityCard(),
              const SizedBox(height: AppTheme.space16),
              _buildFallbackAction(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraFallback(double placeholderHeight) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        children: [
          // Bingkai tipis menandai bidang ini sebagai slot pratinjau kamera,
          // bukan area kosong yang belum selesai.
          Container(
            width: double.infinity,
            height: placeholderHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconBadge(
                  icon: Icons.no_photography_rounded,
                  color: Colors.white.withValues(alpha: 0.72),
                  background: Colors.white.withValues(alpha: 0.06),
                  size: 64,
                  iconSize: 30,
                  radius: AppTheme.radiusLg,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Kamera belum aktif',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          if (_cameraError == null)
            Text(
              kIsWeb
                  ? 'Izinkan akses kamera di browser, atau unggah foto daun '
                        'dari galeri untuk mencoba alur diagnosis.'
                  : 'Izinkan akses kamera, atau pilih foto daun dari galeri '
                        'untuk mencoba alur diagnosis.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                height: 1.55,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          if (_cameraError != null) ...[
            NoteStrip(
              tone: NoteTone.warning,
              icon: Icons.no_photography_rounded,
              text: _cameraError!,
            ),
          ],
        ],
      ),
    );
  }

  /// Tiga syarat foto yang layak dipindai, sejajar dengan petunjuk di panel
  /// kamera aktif agar bahasa panduannya tetap satu.
  Widget _buildScanSteps() {
    return FieldCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(title: 'Sebelum memindai'),
          const SizedBox(height: AppTheme.space12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final step in const [
                (Icons.eco_rounded, 'Satu daun'),
                (Icons.wb_sunny_rounded, 'Cahaya cukup'),
                (Icons.center_focus_strong_rounded, 'Fokus lesi'),
              ])
                Expanded(
                  child: Column(
                    children: [
                      IconBadge(
                        icon: step.$1,
                        color: AppTheme.primary,
                        background: AppTheme.primaryFixed,
                        size: 34,
                        iconSize: 18,
                        radius: AppTheme.radiusSm,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        step.$2,
                        textAlign: TextAlign.center,
                        style: AppTheme.caption.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tiga keluaran tiap pindaian, ditulis apa adanya tanpa angka contoh.
  /// Penjelasan pendek turun jadi keterangan di bawah label, bukan nilai
  /// sejajar kanan yang terbaca seperti angka terukur.
  Widget _buildAssessedCard() {
    return const FieldCard(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title: 'Yang dinilai aplikasi'),
          SizedBox(height: AppTheme.space8),
          _AssessedRow(
            icon: Icons.local_florist_rounded,
            label: 'Kelas penyakit',
            caption: '6 kemungkinan + keyakinan',
          ),
          Hairline(),
          _AssessedRow(
            icon: Icons.water_drop_rounded,
            label: 'Luas lesi',
            caption: 'persentase jaringan bergejala',
          ),
          Hairline(),
          _AssessedRow(
            icon: Icons.center_focus_strong_rounded,
            label: 'Kualitas foto',
            caption: 'ketajaman dan cahaya',
          ),
        ],
      ),
    );
  }

  /// Kemampuan yang memang berjalan di perangkat, bukan janji pemasaran.
  Widget _buildCapabilityCard() {
    return const FieldCard(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title: 'Kemampuan'),
          SizedBox(height: AppTheme.space12),
          Wrap(
            spacing: AppTheme.space8,
            runSpacing: AppTheme.space8,
            children: [
              Pill(
                label: 'Offline',
                icon: Icons.wifi_off_rounded,
                foreground: AppTheme.primary,
                background: AppTheme.primaryFixed,
              ),
              Pill(
                label: '6 kelas',
                icon: Icons.local_florist_rounded,
                foreground: AppTheme.onSurfaceVariant,
                background: AppTheme.surfaceContainer,
              ),
              Pill(
                label: 'TFLite 4,3 MB',
                icon: Icons.memory_rounded,
                foreground: AppTheme.onSurfaceVariant,
                background: AppTheme.surfaceContainer,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Dua aksi cadangan saat kamera belum aktif: galeri dulu sebagai jalan
  /// keluar, lalu menyalakan kamera sebagai aksi utama. Keduanya kapsul
  /// selebar isinya sendiri; bila ruang tidak cukup keduanya turun ke baris
  /// kedua utuh, bukan menyusutkan teks.
  Widget _buildFallbackAction() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: AppTheme.space12,
            runSpacing: AppTheme.space12,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
                  textStyle: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  ),
                ),
                onPressed: _pickFromGallery,
                icon: const Icon(Icons.photo_library_rounded, size: 20),
                label: const Text('Pilih foto dari galeri'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primaryContainer,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.10),
                  disabledForegroundColor: Colors.white.withValues(alpha: 0.54),
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  textStyle: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  ),
                ),
                onPressed: _isInitializingCamera ? null : _initCamera,
                icon: const Icon(Icons.camera_alt_rounded, size: 20),
                label: Text(
                  _isInitializingCamera
                      ? 'Mengaktifkan…'
                      : _cameraError != null
                      ? 'Coba aktifkan lagi'
                      : 'Aktifkan kamera',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: const PadiScanLogo(size: 26),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PadiScan',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Pemindai daun padi',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              Pill(
                label: _isCameraInitialized
                    ? 'Kamera aktif'
                    : _isInitializingCamera
                    ? 'Menyalakan kamera…'
                    : 'Kamera nonaktif',
                icon: _isCameraInitialized
                    ? Icons.videocam_rounded
                    : _isInitializingCamera
                    ? Icons.autorenew_rounded
                    : Icons.videocam_off_rounded,
                foreground: Colors.white,
                background: _isCameraInitialized
                    ? AppTheme.primaryLight.withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.12),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.place_rounded, size: 13, color: AppTheme.lime),
              const SizedBox(width: 5),
              Text(
                'Petak belum diatur',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppTheme.night.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: const [
              _GuideItem(icon: Icons.eco_rounded, label: 'Satu daun'),
              _GuideItem(
                icon: Icons.center_focus_strong_rounded,
                label: 'Fokus',
              ),
              _GuideItem(icon: Icons.wb_sunny_rounded, label: 'Cahaya cukup'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundAction(
                icon: Icons.photo_library_rounded,
                tooltip: 'Ambil dari galeri',
                onTap: _pickFromGallery,
              ),
              AnimatedShutterButton(
                isProcessing: _isProcessing,
                onTap: _capturePhoto,
              ),
              _RoundAction(
                icon: _isFlashOn
                    ? Icons.flash_on_rounded
                    : Icons.flash_off_rounded,
                tooltip: 'Lampu kilat',
                active: _isFlashOn,
                onTap: _flashSupported ? _toggleFlash : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewScrims extends StatelessWidget {
  const _PreviewScrims();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        children: [
          Container(
            height: 190,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.72),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          const Spacer(),
          Container(
            height: 250,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.82),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris "Yang dinilai aplikasi": label sebagai baris utama, penjelasan
/// singkat 12,5 px yang diredupkan di bawahnya.
class _AssessedRow extends StatelessWidget {
  const _AssessedRow({
    required this.icon,
    required this.label,
    required this.caption,
  });

  final IconData icon;
  final String label;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: AppTheme.onSurfaceVariant),
          ),
          const SizedBox(width: AppTheme.space8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  style: AppTheme.caption.copyWith(
                    fontSize: 12.5,
                    height: 1.35,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Petunjuk singkat cara memindai, dibungkus badge ikon agar bahasanya sama
/// dengan baris menu di tab lain.
class _GuideItem extends StatelessWidget {
  const _GuideItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconBadge(
          icon: icon,
          color: AppTheme.lime,
          size: 22,
          iconSize: 13,
          radius: 8,
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? AppTheme.lime.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              icon,
              size: 23,
              color: onTap == null
                  ? Colors.white.withValues(alpha: 0.35)
                  : active
                  ? AppTheme.lime
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProcessingOverlay extends StatelessWidget {
  const _ProcessingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.78),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          decoration: BoxDecoration(
            color: AppTheme.nightSoft,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppTheme.lime,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Menganalisis daun',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Memeriksa ketajaman foto → memetakan daun → mengenali penyakit',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  minHeight: 4,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  color: AppTheme.lime,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
