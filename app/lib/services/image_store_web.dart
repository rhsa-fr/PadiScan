import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// Cache byte per data URL agar `MemoryImage` tidak didekode ulang setiap
/// rebuild dan tetap memiliki identitas stabil.
final Map<String, Uint8List> _byteCache = <String, Uint8List>{};
const int _maxCacheEntries = 48;

/// Pada web, citra disimpan sebagai data URL base64 di dalam riwayat
/// (`SharedPreferences`/localStorage) karena browser tidak memiliki
/// filesystem aplikasi.
Future<String> persistImageBytes(Uint8List bytes, String fileName) async {
  final mime = fileName.toLowerCase().endsWith('.png')
      ? 'image/png'
      : 'image/jpeg';
  return 'data:$mime;base64,${base64Encode(bytes)}';
}

Future<Uint8List?> readImageBytes(String reference) async {
  return _decodeDataUrl(reference);
}

bool imageExists(String? reference) {
  return _decodeDataUrl(reference) != null;
}

ImageProvider? storedImageProvider(String? reference) {
  final bytes = _decodeDataUrl(reference);
  if (bytes == null) return null;
  return MemoryImage(bytes);
}

Future<void> deleteImage(String? reference) async {
  if (reference != null) {
    _byteCache.remove(reference);
  }
}

Uint8List? _decodeDataUrl(String? reference) {
  if (reference == null || !reference.startsWith('data:')) return null;

  final cached = _byteCache[reference];
  if (cached != null) return cached;

  final marker = reference.indexOf('base64,');
  if (marker < 0) return null;

  try {
    final bytes = base64Decode(reference.substring(marker + 7));
    if (_byteCache.length >= _maxCacheEntries) {
      _byteCache.remove(_byteCache.keys.first);
    }
    _byteCache[reference] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}
