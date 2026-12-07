import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/diagnosis_result.dart';
import 'auth_service.dart';
import 'cloud_history_service.dart';
import 'history_service.dart';

class SyncReport {
  const SyncReport({
    this.downloaded = 0,
    this.uploaded = 0,
    this.failed = 0,
    this.error,
  });

  final int downloaded;
  final int uploaded;
  final int failed;
  final String? error;

  bool get ok => error == null;
}

/// Menjembatani riwayat lokal (SharedPreferences + berkas) dengan Supabase.
///
/// Urutan: tarik baris cloud yang belum ada di perangkat, lalu unggah hasil
/// lokal yang belum pernah tersinkron. Id yang sama ditimpa di kedua sisi,
/// jadi menjalankan ulang aman.
class SyncService {
  const SyncService._();

  static Future<SyncReport> syncAll() async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return const SyncReport();

    final synced = await _syncedIds(user.id);
    final List<CloudDiagnosis> cloud;
    try {
      cloud = await CloudHistoryService.fetch(user.id);
    } catch (error) {
      debugPrint('Sinkronisasi cloud gagal: $error');
      return const SyncReport(error: 'Riwayat cloud tidak dapat dimuat.');
    }

    final local = await HistoryService.getHistory();
    final localIds = local.map((item) => item.id).toSet();
    final cloudIds = <String>{};
    var downloaded = 0;
    var failed = 0;

    for (final entry in cloud) {
      cloudIds.add(entry.id);
      synced.add(entry.id);
      if (localIds.contains(entry.id)) continue;
      try {
        final images = await CloudHistoryService.downloadImages(entry);
        final result = CloudHistoryService.toResult(entry, images);
        if (await HistoryService.mergeCloud(result)) downloaded++;
      } catch (error) {
        failed++;
        debugPrint('Impor riwayat ${entry.id} gagal: $error');
      }
    }

    var uploaded = 0;
    // Riwayat lokal hanya boleh diunggah ke akun yang mengklaimnya pertama.
    // Mencegah hasil akun lain ikut terunggah saat satu perangkat dipakai
    // bergantian; batas: riwayat lokal tetap terlihat di perangkat.
    final owner = await _localOwner();
    final canUpload = owner == null || owner == user.id;
    if (owner == null) await _setLocalOwner(user.id);

    for (final item
        in canUpload
            ? await HistoryService.getHistory()
            : const <DiagnosisResult>[]) {
      if (synced.contains(item.id) || cloudIds.contains(item.id)) continue;
      try {
        await CloudHistoryService.push(user.id, item);
        synced.add(item.id);
        uploaded++;
      } catch (error) {
        failed++;
        debugPrint('Unggah riwayat ${item.id} gagal: $error');
      }
    }

    await _saveSyncedIds(user.id, synced);
    // Web menyimpan citra di localStorage dan membatasi jumlah riwayat;
    // sinkron ulang akan mengunduh item yang terpotong. Batas ini disengaja.
    return SyncReport(
      downloaded: downloaded,
      uploaded: uploaded,
      failed: failed,
    );
  }

  static Future<bool> pushOne(DiagnosisResult result) async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return false;
    try {
      await CloudHistoryService.push(user.id, result);
      final synced = await _syncedIds(user.id);
      synced.add(result.id);
      await _saveSyncedIds(user.id, synced);
      return true;
    } catch (error) {
      debugPrint('Sinkron hasil ${result.id} gagal: $error');
      return false;
    }
  }

  static Future<void> deleteOne(String id) async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return;
    try {
      await CloudHistoryService.delete(user.id, id);
      final synced = await _syncedIds(user.id);
      synced.remove(id);
      await _saveSyncedIds(user.id, synced);
    } catch (error) {
      debugPrint('Hapus riwayat cloud gagal: $error');
    }
  }

  static Future<void> clearAll() async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return;
    try {
      await CloudHistoryService.clear(user.id);
      await _saveSyncedIds(user.id, <String>{});
    } catch (error) {
      debugPrint('Bersihkan riwayat cloud gagal: $error');
    }
  }

  static String _key(String userId) => 'padiscan_cloud_synced_ids_$userId';

  static const String _ownerKey = 'padiscan_local_owner';

  static Future<String?> _localOwner() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ownerKey);
  }

  static Future<void> _setLocalOwner(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ownerKey, userId);
  }

  static Future<Set<String>> _syncedIds(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key(userId)) ?? const <String>[]).toSet();
  }

  static Future<void> _saveSyncedIds(String userId, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key(userId), ids.toList());
  }
}
