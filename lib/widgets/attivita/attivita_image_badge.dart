import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/assets/asset_image_catalog.dart';

class AttivitaImageBadge extends StatelessWidget {
  final String? imagePath;
  final VoidCallback onTap;
  const AttivitaImageBadge({super.key, required this.imagePath, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasImg = imagePath != null && imagePath!.isNotEmpty;
    final isAsset = hasImg && AssetImageCatalog.isAssetPath(imagePath);

    Widget inner;
    if (!hasImg) {
      inner = const Icon(Icons.alarm, color: Colors.white, size: 32);
    } else if (isAsset) {
      inner = Padding(
        padding: const EdgeInsets.all(10),
        child: Image.asset(
          AssetImageCatalog.normalizePath(imagePath!),
          fit: BoxFit.contain,
          cacheWidth: 160,
          errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
        ),
      );
    } else if (kIsWeb) {
      inner = Image.network(
        imagePath!,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
      );
    } else {
      final file = File(imagePath!);
      inner = file.existsSync()
          ? Image.file(
              file,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              cacheWidth: 256,
              errorBuilder: (_, __, ___) => const Icon(Icons.alarm, color: Colors.white, size: 32),
            )
          : const Icon(Icons.alarm, color: Colors.white, size: 32);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasImg && !isAsset ? Colors.grey.shade100 : const Color(0xFF1565C0),
                ),
                child: ClipOval(child: inner),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  child: const Icon(Icons.edit, size: 13, color: Colors.black87),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          child: const Text(
            'Cambia immagine',
            style: TextStyle(
              color: Color(0xFF1565C0),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

}
