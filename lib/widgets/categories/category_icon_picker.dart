part of 'category_dialogs.dart';

mixin _CategoryIconPicker on _CategoryDialogsBase {
  @override
  Widget buildCategoryIconPreview(String? iconPath, {double size = 36}) {
    if (iconPath != null && iconPath.trim().isNotEmpty) {
      final clean = iconPath.trim();
      if (service.isAssetPath(clean)) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(
            service.normalizePath(clean),
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(Icons.folder, size: size * 0.7),
          ),
        );
      } else if (!kIsWeb && File(clean).existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            File(clean),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(Icons.folder, size: size * 0.7),
          ),
        );
      }
    }
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFE3F2FD),
      child: Icon(Icons.folder_outlined, size: size * 0.55, color: const Color(0xFF1565C0)),
    );
  }

  @override
  Future<String?> _pickAssetIcon(BuildContext context, String? currentPath) async {
    final allAssets = await AssetImageCatalog.load(includeGif: true);
    if (!context.mounted) return null;
    if (allAssets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nessuna icona trovata in assets/images/.')),
      );
      return null;
    }

    String query = '';
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allAssets
              : allAssets.where((path) => path.toLowerCase().contains(q)).toList();
          final mq = MediaQuery.of(ctx);
          final gridHeight = math.max(160.0, math.min(320.0, (mq.size.height - mq.viewInsets.bottom) * 0.45));

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, mq.viewInsets.bottom + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scegli icona categoria (${filtered.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cerca icona...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: gridHeight,
                    child: GridView.builder(
                      itemCount: filtered.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemBuilder: (_, i) {
                        final asset = filtered[i];
                        final selected = currentPath != null &&
                            service.normalizePath(currentPath) == service.normalizePath(asset);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.pop(ctx, asset),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? const Color(0xFF1565C0) : Colors.grey.shade300,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Expanded(child: Image.asset(asset, fit: BoxFit.contain)),
                                const SizedBox(height: 4),
                                Text(
                                  asset.split('/').last,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Future<String?> _pickGalleryIcon() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked == null) return null;
    if (kIsWeb) return picked.path;

    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'categorie_imgs'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = p.extension(picked.path).isNotEmpty ? p.extension(picked.path) : '.png';
    final dest = p.join(dir.path, 'cat_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(picked.path).copy(dest);
    return dest;
  }
}
