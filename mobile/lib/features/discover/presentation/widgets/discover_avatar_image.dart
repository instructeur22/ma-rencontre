import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/akwaba_theme.dart';

class DiscoverAvatarImage extends StatelessWidget {
  const DiscoverAvatarImage({
    super.key,
    required this.resolvedUrl,
    required this.name,
    this.width,
    this.height,
    this.blurred = false,
    this.blurSigma = 20,
    this.fit = BoxFit.cover,
  });

  final String? resolvedUrl;
  final String name;
  final double? width;
  final double? height;
  final bool blurred;
  final double blurSigma;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final initial =
        name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : 'A';

    Widget fallback = Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF42271D),
            Color(0xFF8C361B),
            Color(0xFFC84B24),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 42,
          fontWeight: FontWeight.w800,
          color: AkwabaColors.canvas,
        ),
      ),
    );

    Widget content = (resolvedUrl != null && resolvedUrl!.isNotEmpty)
        ? CachedNetworkImage(
            imageUrl: resolvedUrl!,
            width: width,
            height: height,
            fit: fit,
            placeholder: (_, _) => fallback,
            errorWidget: (_, _, _) => fallback,
          )
        : fallback;

    if (blurred) {
      content = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: content,
      );
    }

    return content;
  }
}
