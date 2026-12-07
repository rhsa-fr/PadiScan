import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/auth_service.dart';
import 'services/sync_service.dart';

/// Dijalankan otomatis saat sesi berubah: tarik riwayat cloud, lalu unggah
/// riwayat lokal yang belum tersinkron. Layar riwayat memakai provider ini
/// untuk indikator status dan tombol muat ulang.
final syncProvider = FutureProvider<SyncReport>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return const SyncReport();
  return SyncService.syncAll();
});
