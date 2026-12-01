import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

/// Menyimpan byte citra ke folder `scans` di dokumen aplikasi.
Future<String> persistImageBytes(Uint8List bytes, String fileName) async {
  final appDir = await getApplicationDocumentsDirectory();
  final imagesDir = Directory('${appDir.path}/scans');
  if (!await imagesDir.exists()) {
    await imagesDir.create(recursive: true);
  }
  final target = File('${imagesDir.path}/$fileName');
  await target.writeAsBytes(bytes, flush: true);
  return target.path;
}

Future<Uint8List?> readImageBytes(String reference) async {
  try {
    final file = File(reference);
    if (!await file.exists()) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

bool imageExists(String? reference) {
  if (reference == null || reference.isEmpty) return false;
  try {
    return File(reference).existsSync();
  } catch (_) {
    return false;
  }
}

ImageProvider? storedImageProvider(String? reference) {
  if (!imageExists(reference)) return null;
  return FileImage(File(reference!));
}

Future<void> deleteImage(String? reference) async {
  if (reference == null || reference.isEmpty) return;
  try {
    final file = File(reference);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {
    // Abaikan kegagalan pembersihan berkas.
  }
}
