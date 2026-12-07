import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../services/auth_service.dart';
import '../services/classifier_service.dart';
import '../theme/app_theme.dart';
import '../widgets/padiscan_logo.dart';
import 'auth_screen.dart';
import 'main_navigation_shell.dart';

/// Menentukan layar akun atau aplikasi utama, sekaligus memicu sinkronisasi
/// riwayat setiap kali sesi berubah.
class AuthGate extends ConsumerWidget {
  const AuthGate({
    super.key,
    required this.cameras,
    required this.classifierService,
  });

  final List<CameraDescription> cameras;
  final ClassifierService classifierService;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider);

    if (user.isLoading && !user.hasValue) {
      return const _Splash();
    }

    if (user.value == null) {
      return const AuthScreen();
    }

    // Watched only after login: provider menarik riwayat cloud dan mengunggah
    // hasil lokal yang belum tersinkron. Kegagalan tampil di layar riwayat.
    ref.watch(syncProvider);

    return MainNavigationShell(
      cameras: cameras,
      classifierService: classifierService,
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PadiScanLogo(size: 56),
            SizedBox(height: AppTheme.space16),
            Text('PadiScan', style: AppTheme.display),
            SizedBox(height: AppTheme.space16),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
