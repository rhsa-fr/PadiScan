/// Penyimpanan citra hasil pemindaian lintas platform.
///
/// - Android/iOS/desktop: berkas nyata di direktori dokumen aplikasi.
/// - Web: data URL base64 (browser tidak memiliki filesystem aplikasi).
library;

export 'image_store_io.dart' if (dart.library.js_interop) 'image_store_web.dart';
