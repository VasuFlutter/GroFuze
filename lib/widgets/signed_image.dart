import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// A widget that displays images from Supabase Storage using direct public URLs
/// Since the bucket is public, we can use URLs directly without signing
/// Uses CachedNetworkImage for better performance and caching
class SignedImage extends StatelessWidget {
  final String? imageUrl;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;
  final double? width;
  final double? height;
  final Color? color;
  final BlendMode? colorBlendMode;
  final ImageRepeat repeat;
  final AlignmentGeometry alignment;
  final Map<String, String>? headers;

  const SignedImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.width,
    this.height,
    this.color,
    this.colorBlendMode,
    this.repeat = ImageRepeat.noRepeat,
    this.alignment = Alignment.center,
    this.headers,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return errorWidget ??
          Container(
            color: Colors.grey[200],
            child: const Icon(Icons.image, size: 48),
          );
    }

    Widget imageWidget = CachedNetworkImage(
      imageUrl: imageUrl!,
      fit: fit,
      width: width,
      height: height,
      color: color,
      colorBlendMode: colorBlendMode,
      httpHeaders: headers,
      placeholder: (context, url) => placeholder ??
          Container(
            color: Colors.grey[200],
            child: const Icon(Icons.image, size: 48, color: Colors.grey),
          ),
      errorWidget: (context, url, error) => errorWidget ??
          Container(
            color: Colors.grey[200],
            child: const Icon(Icons.image, size: 48),
          ),
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 100),
    );

    // Wrap in Align if alignment is not center
    if (alignment != Alignment.center) {
      imageWidget = Align(
        alignment: alignment,
        child: imageWidget,
      );
    }

    // Handle repeat if needed (CachedNetworkImage doesn't support repeat directly)
    if (repeat != ImageRepeat.noRepeat) {
      // For repeat, we'd need to use a different approach, but it's rarely used
      // For now, just return the aligned widget
      return imageWidget;
    }

    return imageWidget;
  }
}
