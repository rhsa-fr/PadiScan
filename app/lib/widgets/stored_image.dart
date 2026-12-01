import 'package:flutter/material.dart';
import '../services/image_store.dart';
import '../theme/app_theme.dart';

/// Menampilkan citra hasil pemindaian yang tersimpan sebagai berkas (native)
/// atau data URL base64 (web).
class StoredImage extends StatelessWidget {
  final String? reference;
  final BoxFit fit;
  final int? cacheWidth;
  final Color backgroundColor;
  final IconData placeholderIcon;
  final Color placeholderColor;

  const StoredImage({
    super.key,
    required this.reference,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.backgroundColor = AppTheme.night,
    this.placeholderIcon = Icons.broken_image_rounded,
    this.placeholderColor = Colors.white38,
  });

  @override
  Widget build(BuildContext context) {
    final baseProvider = storedImageProvider(reference);
    if (baseProvider == null) {
      return _placeholder();
    }
    final provider = cacheWidth != null && cacheWidth! > 0
        ? ResizeImage(baseProvider, width: cacheWidth, allowUpscaling: false)
        : baseProvider;

    return Image(
      image: provider,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: backgroundColor,
      child: Center(
        child: Icon(placeholderIcon, color: placeholderColor),
      ),
    );
  }
}
