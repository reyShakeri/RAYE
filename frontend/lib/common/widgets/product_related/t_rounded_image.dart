import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/sizes.dart';

class TRoundedImage extends StatelessWidget {
  const TRoundedImage({
    super.key,
    this.border,
    this.padding,
    this.onPressed,
    this.fit,
    this.width,
    this.height,
    this.applyImageRadius = true,
    required this.imageUrl,
    this.backgroundColor = TColors.light,
    this.borderRadius = TSizes.md,
    this.cacheWidth = 480,
    this.cacheHeight = 480,
  });

  final double? width;
  final double? height;
  final BoxFit? fit;
  final String imageUrl;
  final bool applyImageRadius;
  final BoxBorder? border;
  final Color backgroundColor;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onPressed;
  final double borderRadius;
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          border: border,
          color: backgroundColor,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: ClipRRect(
          borderRadius: applyImageRadius
              ? BorderRadius.circular(borderRadius)
              : BorderRadius.zero,
          child: Image.asset(
            imageUrl,
            fit: fit,
            cacheWidth: cacheWidth,
            cacheHeight: cacheHeight,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) => ColoredBox(
              color: backgroundColor,
              child: const Center(
                child: Icon(
                  Icons.image_not_supported_outlined,
                  color: Colors.grey,
                  size: 32,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
