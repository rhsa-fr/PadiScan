/// Pemilih implementasi klasifikasi sesuai platform.
///
/// - Android/iOS/desktop: `classifier_tflite.dart` (model TFLite asli via FFI).
/// - Web: `classifier_web.dart` (fallback demo, karena `tflite_flutter`
///   membutuhkan `dart:ffi` yang tidak tersedia di browser).
library;

export 'classifier_tflite.dart'
    if (dart.library.js_interop) 'classifier_web.dart';
