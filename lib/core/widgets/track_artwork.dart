import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class TrackArtwork extends StatelessWidget {
  final String? imageUrl;
  final String? localPath;
  final double size;
  final double borderRadius;

  const TrackArtwork({
    super.key,
    this.imageUrl,
    this.localPath,
    this.size = 52,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF27272F), Color(0xFF121216)],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Icon(
        Icons.music_note_rounded,
        size: size * 0.44,
        color: Colors.white38,
      ),
    );

    if (localPath != null &&
        localPath!.isNotEmpty &&
        File(localPath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.file(
          File(localPath!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        ),
      );
    }

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CachedNetworkImage(
          imageUrl: imageUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, __) => placeholder,
          errorWidget: (_, __, ___) => placeholder,
        ),
      );
    }

    return placeholder;
  }
}
