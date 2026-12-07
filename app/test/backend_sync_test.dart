import 'package:app/models/diagnosis_result.dart';
import 'package:app/services/cloud_history_service.dart';
import 'package:app/services/history_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DiagnosisResult sample({
  String id = '1700000000000',
  String plot = 'Petak A',
  int minute = 0,
}) {
  return DiagnosisResult(
    id: id,
    imagePath: '/local/scan.jpg',
    overlayImagePath: '/local/overlay.jpg',
    predictedClass: 'Blas Daun',
    confidence: 0.94,
    severityScore: 2,
    lesionRatio: 0.124,
    qualityPassed: true,
    blurScore: 120.5,
    brightness: 0.52,
    leafAreaRatio: 0.38,
    timestamp: DateTime.utc(2026, 12, 7, 10).add(Duration(minutes: minute)),
    plotName: plot,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('baris cloud dipetakan ke DiagnosisResult dengan path lokal', () {
    final local = sample();
    final row = <String, dynamic>{
      'id': local.id,
      'payload': local.toJson()
        ..['imagePath'] = null
        ..['overlayImagePath'] = null,
      'image_path': 'user/scan-image.jpg',
      'overlay_path': 'user/scan-overlay.jpg',
      'exg_path': null,
      'leaf_mask_path': null,
    };

    final entry = CloudDiagnosis.fromRow(row);
    final result = CloudHistoryService.toResult(entry, {
      'image': '/cache/image.jpg',
      'overlay': '/cache/overlay.jpg',
    });

    expect(result.id, local.id);
    expect(result.predictedClass, 'Blas Daun');
    expect(result.severityScore, 2);
    expect(result.imagePath, '/cache/image.jpg');
    expect(result.overlayImagePath, '/cache/overlay.jpg');
    expect(result.exgImagePath, isNull);
  });

  test(
    'merge cloud tidak menduplikasi id dan update menyimpan nama petak',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = sample(id: 'a', plot: 'Petak A', minute: 0);
      final second = sample(id: 'b', plot: 'Petak B', minute: 5);

      expect(await HistoryService.mergeCloud(first), isTrue);
      expect(await HistoryService.mergeCloud(second), isTrue);
      expect(await HistoryService.mergeCloud(first), isTrue);

      var history = await HistoryService.getHistory();
      expect(history.map((item) => item.id), ['b', 'a']);

      expect(
        await HistoryService.updateResult(
          first.copyWith(plotName: 'Petak Utara'),
        ),
        isTrue,
      );
      history = await HistoryService.getHistory();
      expect(
        history.firstWhere((item) => item.id == 'a').plotName,
        'Petak Utara',
      );
    },
  );
}
