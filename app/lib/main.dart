import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'screens/auth_gate.dart';
import 'services/classifier_service.dart';
import 'theme/app_theme.dart';

List<CameraDescription> availableCamerasList = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Sesi tersimpan dipulihkan di sini; pemanggilan API tetap butuh internet.
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );

  final classifierService = ClassifierService();

  if (!kIsWeb) {
    // 1. Inisialisasi daftar kamera perangkat
    try {
      availableCamerasList = await availableCameras();
    } catch (e) {
      debugPrint(
        'Tidak dapat mendeteksi kamera lokal (menggunakan fallback galeri): $e',
      );
    }

    // 2. Inisialisasi servis model TFLite
    try {
      await classifierService.loadModel();
    } catch (e) {
      debugPrint('Gagal memuat model TFLite: $e');
    }
  } else {
    // Di web, jangan menunggu izin kamera sebelum frame pertama digambar.
    // `availableCameras()` memicu prompt getUserMedia; permintaan kamera
    // dilakukan dari ScannerScreen setelah UI tampil.
    unawaited(
      classifierService.loadModel().catchError((Object e) {
        debugPrint('Gagal memuat model di web: $e');
      }),
    );
  }

  runApp(
    ProviderScope(
      child: PadiScanApp(
        cameras: availableCamerasList,
        classifierService: classifierService,
      ),
    ),
  );
}

class PadiScanApp extends StatelessWidget {
  final List<CameraDescription> cameras;
  final ClassifierService classifierService;

  const PadiScanApp({
    super.key,
    required this.cameras,
    required this.classifierService,
  });

  @override
  Widget build(BuildContext context) {
    final home = AuthGate(
      cameras: cameras,
      classifierService: classifierService,
    );

    return MaterialApp(
      title: 'PadiScan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: kIsWeb ? _WebPhoneFrame(child: home) : home,
    );
  }
}

/// Membatasi lebar tampilan di browser agar proporsi antarmuka mobile tetap
/// terjaga saat dibuka di layar desktop. Di layar sempit (<600 px) frame
/// dilewati agar konten tidak menyusut oleh padding dan radius.
class _WebPhoneFrame extends StatelessWidget {
  final Widget child;

  const _WebPhoneFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return child;
        }
        return ColoredBox(
          color: AppTheme.night,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 460,
                  maxHeight: 900,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white10),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 40,
                        offset: Offset(0, 18),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
