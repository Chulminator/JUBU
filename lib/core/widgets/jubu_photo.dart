import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../features/recipe/models/recipe_photos.dart';
import '../constants/app_colors.dart';

/// Recipe photo that paints a plate immediately, then fills a small cached copy.
///
/// The original upload stays on Storage. The phone only decodes enough pixels
/// for the slot on screen, and keeps that file for the next launch.
class JubuPhoto extends StatelessWidget {
  const JubuPhoto({
    super.key,
    required this.url,
    this.fillerKey,
    this.fit = BoxFit.cover,
  });

  final String url;

  /// Picks which bundled food photo to show when [url] is empty or will not load.
  final String? fillerKey;
  final BoxFit fit;

  static const Widget waiting = ColoredBox(color: AppColors.surfaceMuted);

  static const Widget missing = ColoredBox(
    color: AppColors.surfaceMuted,
    child: Center(
      child: Icon(Icons.restaurant, color: AppColors.textSecondary),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double logical = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 360;
        final int cacheWidth =
            (logical * MediaQuery.devicePixelRatioOf(context))
                .clamp(64, 1080)
                .round();
        return _buildImage(cacheWidth);
      },
    );
  }

  Widget _filler(int cacheWidth) {
    return Image.asset(
      RecipePhotos.assetFor(fillerKey ?? url),
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: cacheWidth,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return missing;
      },
    );
  }

  Widget _buildImage(int cacheWidth) {
    final String path = url.trim();
    if (path.isEmpty) {
      return _filler(cacheWidth);
    }
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: cacheWidth,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return _filler(cacheWidth);
        },
      );
    }
    if (!path.startsWith('http')) {
      final File file = File(path);
      if (!file.existsSync()) {
        return _filler(cacheWidth);
      }
      return Image.file(
        file,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: cacheWidth,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return _filler(cacheWidth);
        },
      );
    }
    return CachedNetworkImage(
      imageUrl: path,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 120),
      placeholderFadeInDuration: Duration.zero,
      placeholder: (BuildContext context, String url) => waiting,
      errorWidget: (BuildContext context, String url, Object error) =>
          _filler(cacheWidth),
    );
  }
}

/// Small profile photo. Decodes a thumbnail, not the original upload.
ImageProvider<Object>? jubuAvatarProvider(String photoUrl) {
  final String url = photoUrl.trim();
  if (url.isEmpty) {
    return null;
  }
  if (url.startsWith('http')) {
    return CachedNetworkImageProvider(url, maxWidth: 160, maxHeight: 160);
  }
  final File file = File(url);
  if (!file.existsSync()) {
    return null;
  }
  return FileImage(file);
}
