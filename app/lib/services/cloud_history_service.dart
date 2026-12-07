import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../models/diagnosis_result.dart';
import 'auth_service.dart' show supabaseClient;
import 'image_store.dart' as image_store;

/// Satu baris `public.diagnoses` beserta lokasi gambar di Storage.
class CloudDiagnosis {
  const CloudDiagnosis({
    required this.id,
    required this.payload,
    this.imagePath,
    this.overlayPath,
    this.exgPath,
    this.leafMaskPath,
  });

  final String id;
  final Map<String, dynamic> payload;
  final String? imagePath;
  final String? overlayPath;
  final String? exgPath;
  final String? leafMaskPath;

  factory CloudDiagnosis.fromRow(Map<String, dynamic> row) {
    final payload = Map<String, dynamic>.from(
      row['payload'] as Map? ?? const <String, dynamic>{},
    );
    payload['id'] = row['id'];
    return CloudDiagnosis(
      id: row['id'] as String,
      payload: payload,
      imagePath: row['image_path'] as String?,
      overlayPath: row['overlay_path'] as String?,
      exgPath: row['exg_path'] as String?,
      leafMaskPath: row['leaf_mask_path'] as String?,
    );
  }
}

/// CRUD riwayat diagnosis di Supabase. Semua akses dijaga RLS: pengguna
/// hanya melihat baris dan folder Storage miliknya sendiri.
class CloudHistoryService {
  const CloudHistoryService._();

  static const String table = 'diagnoses';
  static const String bucket = AppConfig.bucket;

  static Future<List<CloudDiagnosis>> fetch(String userId) async {
    final rows = await supabaseClient
        .from(table)
        .select('id,payload,image_path,overlay_path,exg_path,leaf_mask_path')
        .eq('user_id', userId)
        .order('created_at');
    return (rows as List)
        .map((row) => CloudDiagnosis.fromRow(row as Map<String, dynamic>))
        .toList();
  }

  /// Upload gambar lalu upsert baris. Idempoten: memanggil ulang aman.
  static Future<void> push(String userId, DiagnosisResult result) async {
    final payload = result.toJson()
      ..['imagePath'] = null
      ..['overlayImagePath'] = null
      ..['exgImagePath'] = null
      ..['leafMaskImagePath'] = null;

    final paths = <String, String?>{};
    paths['image'] = await _upload(
      userId,
      result.id,
      'image',
      result.imagePath,
    );
    paths['overlay'] = await _upload(
      userId,
      result.id,
      'overlay',
      result.overlayImagePath,
    );
    paths['exg'] = await _upload(userId, result.id, 'exg', result.exgImagePath);
    paths['leaf'] = await _upload(
      userId,
      result.id,
      'leaf',
      result.leafMaskImagePath,
    );

    await supabaseClient.from(table).upsert({
      'user_id': userId,
      'id': result.id,
      'payload': payload,
      'image_path': paths['image'],
      'overlay_path': paths['overlay'],
      'exg_path': paths['exg'],
      'leaf_mask_path': paths['leaf'],
      'created_at': result.timestamp.toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,id');
  }

  /// Unduh gambar milik satu baris ke penyimpanan lokal. Gambar yang gagal
  /// diunduh dilewati agar satu berkas rusak tidak memblokir riwayat.
  static Future<Map<String, String>> downloadImages(
    CloudDiagnosis entry,
  ) async {
    final local = <String, String>{};
    for (final slot in ['image', 'overlay', 'exg', 'leaf']) {
      final path = _storagePath(entry, slot);
      if (path == null) continue;
      try {
        final bytes = await supabaseClient.storage.from(bucket).download(path);
        final reference = await image_store.persistImageBytes(
          Uint8List.fromList(bytes),
          'cloud_${entry.id}_$slot.jpg',
        );
        local[slot] = reference;
      } catch (error) {
        debugPrint('Unduh gambar $path gagal: $error');
      }
    }
    return local;
  }

  static DiagnosisResult toResult(
    CloudDiagnosis entry,
    Map<String, String> localImages,
  ) {
    final payload = Map<String, dynamic>.from(entry.payload);
    payload['imagePath'] = localImages['image'] ?? '';
    payload['overlayImagePath'] = localImages['overlay'];
    payload['exgImagePath'] = localImages['exg'];
    payload['leafMaskImagePath'] = localImages['leaf'];
    return DiagnosisResult.fromJson(payload);
  }

  static Future<void> delete(String userId, String id) async {
    await supabaseClient
        .from(table)
        .delete()
        .eq('user_id', userId)
        .eq('id', id);
    await _removeStorage(userId, [id]);
  }

  /// Hapus semua riwayat akun, termasuk gambarnya di Storage.
  static Future<void> clear(String userId) async {
    final entries = await fetch(userId);
    await supabaseClient.from(table).delete().eq('user_id', userId);
    await _removeStorage(userId, entries.map((entry) => entry.id).toList());
  }

  static Future<String?> _upload(
    String userId,
    String id,
    String slot,
    String? reference,
  ) async {
    if (reference == null || reference.isEmpty) return null;
    final bytes = await image_store.readImageBytes(reference);
    if (bytes == null || bytes.isEmpty) return null;
    final path = '$userId/$id-$slot.jpg';
    await supabaseClient.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return path;
  }

  static Future<void> _removeStorage(String userId, List<String> ids) async {
    final paths = <String>[
      for (final id in ids)
        for (final slot in ['image', 'overlay', 'exg', 'leaf'])
          '$userId/$id-$slot.jpg',
    ];
    if (paths.isEmpty) return;
    try {
      await supabaseClient.storage.from(bucket).remove(paths);
    } catch (error) {
      debugPrint('Hapus gambar cloud gagal: $error');
    }
  }

  static String? _storagePath(CloudDiagnosis entry, String slot) {
    switch (slot) {
      case 'image':
        return entry.imagePath;
      case 'overlay':
        return entry.overlayPath;
      case 'exg':
        return entry.exgPath;
      case 'leaf':
        return entry.leafMaskPath;
      default:
        return null;
    }
  }
}
