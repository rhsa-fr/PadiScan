import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/diagnosis_result.dart';
import 'image_store.dart' as image_store;

class HistoryService {
  static const String _key = 'padiscan_history_items';
  static final ValueNotifier<int> historyNotifier = ValueNotifier<int>(0);

  /// Web menyimpan citra sebagai data URL di localStorage, sehingga riwayat
  /// dibatasi lebih ketat agar kuota penyimpanan browser tidak terlampaui.
  static int get _maxItems => kIsWeb ? 8 : 100;

  static Future<List<DiagnosisResult>> getHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_key) ?? [];
      return rawList
          .map((item) => DiagnosisResult.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    } catch (e) {
      debugPrint('HistoryService getHistory error: $e');
      return [];
    }
  }

  /// Mengembalikan true hanya bila riwayat benar-benar tersimpan.
  static Future<bool> saveResult(DiagnosisResult result) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final history = await getHistory();

      // Batasi jumlah riwayat tersimpan (lebih ketat pada web).
      history.removeWhere((item) => item.id == result.id);
      history.insert(0, result);
      if (history.length > _maxItems) {
        history.removeLast();
      }

      final rawList = history.map((item) => jsonEncode(item.toJson())).toList();
      final persisted = await prefs.setStringList(_key, rawList);
      if (!persisted) {
        debugPrint('HistoryService saveResult: penyimpanan menolak data');
        return false;
      }
      historyNotifier.value++;
      return true;
    } catch (e) {
      debugPrint('HistoryService saveResult error: $e');
      return false;
    }
  }

  static Future<void> deleteResult(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final history = await getHistory();
      DiagnosisResult? removed;
      for (final item in history) {
        if (item.id == id) {
          removed = item;
          break;
        }
      }
      history.removeWhere((item) => item.id == id);
      final rawList = history.map((item) => jsonEncode(item.toJson())).toList();
      await prefs.setStringList(_key, rawList);

      if (removed != null) {
        await _deleteImages(removed);
      }

      historyNotifier.value++;
    } catch (e) {
      debugPrint('HistoryService deleteResult error: $e');
    }
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getHistory();
    await prefs.remove(_key);

    for (final item in history) {
      await _deleteImages(item);
    }

    historyNotifier.value++;
  }

  /// Menyimpan byte citra (asli maupun tahapan CV) ke penyimpanan platform.
  /// Mengembalikan path berkas (native) atau data URL (web).
  static Future<String> persistImage(Uint8List bytes, String fileName) {
    return image_store.persistImageBytes(bytes, fileName);
  }

  static Future<void> _deleteImages(DiagnosisResult result) async {
    await image_store.deleteImage(result.imagePath);
    await image_store.deleteImage(result.overlayImagePath);
    await image_store.deleteImage(result.exgImagePath);
    await image_store.deleteImage(result.leafMaskImagePath);
  }
}
